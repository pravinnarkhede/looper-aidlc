# CCD-1406 — Root Cause Analysis: Duplicate Class Assignment

**Feature**: CCD-1406 — CC | Stability | Check if Duplicate Class assigned to Members
**Jira**: [CCD-1406](https://clubcaddie.atlassian.net/browse/CCD-1406) — Task, P3 - Important, label `CCStability`, status "Dev in Progress"
**Analysis Date**: 2026-09-21T13:43:08Z
**Analyst**: AIDLC Inception — Requirements Analysis (pre-requirements investigation)

---

## 1. Summary

Duplicate rows in `GF_CustomerClassType` are produced when the same class is submitted twice
from a POS screen that has not refreshed its in-memory class list. **Neither the client-side nor
the server-side duplicate check consults the database** — both validate only against the list of
classes carried in the request payload. A class that already exists in the database but is absent
from (or stale within) that payload is invisible to every guard, and the server inserts it again.

**Classification**: Bug — missing persistence-level validation + stale client state.
**Severity**: Data integrity (duplicate active memberships → duplicate recurring billing items).

---

## 2. Evidence

### 2.1 Source data

**Log**: `D:\1-logs\duplicate class assignemnt\Untitled-2.txt` (PosApi request log, CC16, 2026-09-14)
**Environment**: `posapi-cc16.club-caddie.com`
**Customer**: 622185 (BROCK BUDDLES, Membership 1022) — Club 103466 (Blackwater Golf Club)
**Acting user**: AdminUserId 73161 — TerminalId 548 — Client IP 70.167.237.34
**Client**: `User-Agent: RestSharp/105.2.3.0` → WPF POS app (`golfler_pos_2`), not the Angular web client.

### 2.2 Duplicate rows reported (DB)

| ID | CustomerId | ClassTypeId | Status | CreatedDate | CreatedBy | RecurringBillingItemID |
|---|---|---|---|---|---|---|
| 56635 | 622185 | 1328 | A | 2024-06-27 13:56:04.253 | 73158 | 25584 |
| **62216** | 622185 | **1332** | A | **2026-09-14 19:16:25.217** | 73161 | 30593 |
| **62217** | 622185 | **1332** | A | **2026-09-14 19:16:39.933** | 73161 | 30594 |

62216 and 62217 are the duplicate pair — same customer, same `ClassTypeId` 1332, both active,
**each with its own `GF_MembershipRecurringBillingItem`** (30593 and 30594). The duplication
therefore propagates into billing, not just the class table.

### 2.3 Request timeline — `POST /CustomerClassType/AddClassTypes`

| # | Timestamp | `CustomerClassTypes` payload | Result |
|---|---|---|---|
| 1 | 19:16:09.045 | `[{ID:56635, ClassTypeId:1328}]` | No new class submitted |
| 2 | 19:16:24.696 | `[{ID:56635, 1328}, {ID:`**null**`, 1332}]` | → **inserts 62216** @ 19:16:25.217 |
| 3 | 19:16:39.473 | `[{ID:56635, 1328}, {ID:`**null**`, 1332}]` — *byte-identical class set* | → **inserts 62217** @ 19:16:39.933 |
| 4 | 19:17:43.971 | `[{56635, 1328, ExpiredDate:2026-09-15}, {ID:`**62216**`}, {ID:`**62217**`}]` | Expires 1328; both duplicates now carry real IDs |

### 2.4 The decisive observations

1. **Request 3 still sent `"ID": null` for ClassTypeId 1332** — even though row 62216 had been
   committed to the database 14 seconds earlier. The client never learned the new ID.
2. **Request 4 carries both 62216 and 62217 with real IDs** — proving the server *does* return
   saved rows with their identities. The client simply never refreshed them mid-session.
3. **14 seconds separate requests 2 and 3.** This is *not* a double-click, not a RestSharp retry,
   and not a network-level duplicate. It is a second deliberate Save on a stale screen.
4. **Date-stamping fingerprint**: in request 2 both entries carry
   `CreatedDate == ModifiedDate == 19:16:23.958`. Class 1328 was genuinely created in **2024**,
   so its `CreatedDate` was overwritten client-side. In request 3, `CreatedDate` remains
   `19:16:23.958` (stale) while `ModifiedDate` advances to `19:16:26.509`. This matches a helper
   that stamps `CreatedDate` only when `CreatedBy == 0` but stamps `ModifiedDate` unconditionally
   — see §4.3.

---

## 3. Defect 1 (Server) — validation reads the request, never the database

**File**: `golfler_asp_2/PosApi/Controllers/CustomerClassTypeController.cs`
**Method**: `AddClassTypes(MembershipRequestModel request)` — line 103

### 3.1 The faulty line

Line **258**:

```csharp
var allExistingFutureOrActiveClasses = request.CustomerClassTypes
    .Where(f => f.ExpiredDate == null || f.ExpiredDate.Value >= currentCourseDate)
    .ToList();
```

The set of "existing" classes used for all subsequent overlap validation is built from
**`request.CustomerClassTypes` — the client-supplied payload** — not from
`db.GF_CustomerClassType`. Any row that exists in the database but is missing from the payload is
invisible to every check that follows.

### 3.2 The overlap loop cannot catch this case

Lines **259–296**:

```csharp
foreach (var x in request.CustomerClassTypes)
{
    var existingFutureOrActiveClasses = allExistingFutureOrActiveClasses
        .Where(f => f.ClassTypeId == x.ClassTypeId).ToList();
    ...
    if (x.ID == null)
    {
        ...
        foreach (var existingFutureOrActiveClass in existingFutureOrActiveClasses)
        {
            if (x.ID != existingFutureOrActiveClass.ID)   // <-- null != null => false
            {
                // overlap check (THIS covers all cases)
                ...
            }
        }
    }
}
```

Two independent failures compound here:

- **(a) DB row invisible.** For request 3, `existingFutureOrActiveClasses` for ClassTypeId 1332
  contains only the single payload entry. Row 62216 is not in the payload, so it is never compared.
- **(b) Self-comparison skipped.** The one entry present is `x` itself, and the guard
  `x.ID != existingFutureOrActiveClass.ID` evaluates `null != null` → `false`, so the loop body
  never executes.

The inline comment *"overlap check (THIS covers all cases)"* is therefore inaccurate — it covers
only cases fully described by the payload.

### 3.3 The CCD-1361 guard does not apply

Lines **244–257**:

```csharp
// Reject duplicate new class assignments submitted in the same request (CCD-1361).
var duplicateNewClassTypeIds = request.CustomerClassTypes
    .Where(f => f.ID == null)
    .GroupBy(f => f.ClassTypeId)
    .Where(g => g.Count() > 1)
    .Select(g => g.Key)
    .ToList();
```

By its own comment this rejects duplicates **within a single request**. The CCD-1406 duplicates
arrived in **two separate HTTP requests**, each containing exactly one `ID == null` entry for
ClassTypeId 1332. `g.Count()` is 1 in both, so the guard passes.

CCD-1361 and CCD-1406 are the same class of defect at different scopes: CCD-1361 patched the
in-payload case; the cross-request case was left open.

### 3.4 Insert proceeds unguarded

Lines **336** and **376**:

```csharp
if (x.ID == null)
{
    ...
    db.GF_CustomerClassType.Add(customerClassType);
    db.SaveChanges();
```

`ID == null` is treated as an unconditional "insert new". There is no
`db.GF_CustomerClassType.Any(a => a.CustomerId == ... && a.ClassTypeId == ... && active)` check,
and no unique constraint at the database level to backstop it.

Note line **325** does query the database (`customersExistingClasses`), but its only use is at
line **604** (`if (customersExistingClasses.Count > 0) isNewCashClassAdded = false;`) — a billing
flag, not a duplicate guard.

---

## 4. Defect 2 (POS client) — server-assigned ID is never written back

### 4.1 The faulty success handler

**File**: `golfler_pos_2/POSApp/POSApp/ViewModels/MembershipClassSaleViewModel.cs`
**Call site**: line 910 → `POSDataAccess.UpdateCustomerClasses(body, async (res) => { ... })`

Line **921**:

```csharp
if (response.Status == 1)
{
    AssignedMemberClasses.Add(newAssignedClass);   // newAssignedClass.ID is STILL null
    POSApp.Common.AlertManager.ShowAlert("Membership saved successfully");
    if (CurrentWindow != null) { CurrentWindow.DialogResult = true; CurrentWindow.Close(); }
}
```

`newAssignedClass` was constructed at line ~868 with `ID = null`. On success the **same object**
is added to `AssignedMemberClasses` without reconciling against `response.Record`, which carries
the saved rows and their new identities. The collection now holds a phantom entry that the next
Save will re-send as new.

### 4.2 The client-side guard is blind for the same reason

Line **676** (`ValidateBeforeSubmit`):

```csharp
var existingFutureOrActiveClasses = AssignedMemberClasses
    .Where(f => f.ClassTypeId == SelectedClass.ClassTypeId
             && (f.ExpiredDate == null || f.ExpiredDate.Value >= CurrentClubDate))
    .ToList();
```

This scans the same stale in-memory collection. It is a mirror of the server check and inherits
the identical blind spot — it can only see what the client already believes.

### 4.3 Why the screen stayed open for a second Save

The dialog close at line **925** is conditional on `CurrentWindow != null`. When `CurrentWindow`
is null the window does not close, `IsBusy` has already been reset to `false` at the top of the
callback, and the Save button is live again — with `AssignedMemberClasses` holding the `ID == null`
phantom. A second Save then reproduces the byte-identical payload seen in request 3.

### 4.4 Contrast — the screen that is immune

**`AddCustomerPopupViewModel.cs`** line **17393**, in its success callback:

```csharp
await LoadCustomerClasses2();
LoadCustomerTags();
GetMembershipProfile();
```

It re-fetches classes from the server, so IDs are refreshed and a second Save sends real IDs.
**This screen is not affected.**

**`CustomerProfilePopupViewModel.cs`** line **1852** does **not** reload — it only fires
`AfterUpdate` and re-enables `IsClassSaveEnable`. It carries the same exposure as
`MembershipClassSaleViewModel`.

| ViewModel | Reloads after save? | Exposed? |
|---|---|---|
| `MembershipClassSaleViewModel` (line 910) | No — adds stale object | **Yes** |
| `CustomerProfilePopupViewModel` (line 1852) | No — only `AfterUpdate` | **Yes** |
| `AddCustomerPopupViewModel` (line 17393) | Yes — `LoadCustomerClasses2()` | No |

---

## 5. Causal chain

```
1. POS screen loads AssignedMemberClasses once, when opened.
2. User assigns class 1332. Client builds payload = AssignedMemberClasses + {ID:null, 1332}.
3. Client guard (MembershipClassSaleViewModel:676) scans AssignedMemberClasses.
   1332 is not there yet -> PASSES.
4. Server CCD-1361 guard (Controller:244) looks for >1 null-ID entry of the same class
   in this one payload. Only one -> PASSES.
5. Server overlap loop (Controller:258) builds its "existing" set from the PAYLOAD.
   DB row 62216 is not in the payload -> invisible. Self-compare skipped (null != null).
   -> PASSES.
6. Insert (Controller:336,376): ID == null -> INSERT. Row 62216 created @ 19:16:25.217.
7. Client success handler (MembershipClassSaleViewModel:921) adds the SAME object,
   ID still null. response.Record discarded. Window does not close (CurrentWindow == null).
8. User clicks Save again @ 19:16:39. Payload is byte-identical to step 2.
9. Steps 3-6 repeat, all blind for the same reasons.
   -> Row 62217 created @ 19:16:39.933.  ** DUPLICATE **
```

---

## 6. Why it could not be reproduced

Reproduction requires a **second Save on the same screen instance, with no intervening reload**:

- It is **not** a double-click — the two requests are 14 seconds apart.
- On the normal path the dialog closes on success (`CurrentWindow != null`), which discards the
  stale state and makes the defect unreachable.
- Any action that reloads the customer's classes (reopening the screen, switching tabs, the
  `AddCustomerPopupViewModel` path) repairs the IDs and masks the bug.

So the trigger is the **narrow window where the dialog remains open after a successful save**.
Manual testing naturally closes and reopens screens, which is precisely why the issue evades
scripted repro attempts while still occurring in production use.

---

## 7. Open questions / caveats

These do not change the root cause, but affect fix scoping:

1. **Exact calling screen is not 100% pinned.** The payload field casing
   (`CustomerClassTypes`, `CustomerId`, plus the presence of `TerminalId`) fingerprints
   `MembershipClassSaleViewModel` — `CustomerProfilePopupViewModel` serialises
   `customerClassTypes` / `customerId` and sends **no** `TerminalId`. However, the client-side
   date-stamping observed in §2.4(4) matches `UpdateCustomerClassModifyBy`, which in the current
   `release_5_8` source exists only in `CustomerProfilePopupViewModel` and
   `AddCustomerPopupViewModel`. The 2026-09-14 CC16 build likely differs from `release_5_8`.

2. **Analysed source is `release_5_8`; the incident was 2026-09-14.** The read-only mirror at
   `looper-code-artifacts\stable-codebase\` is on `release_5_8` and its git history is too shallow
   to confirm whether the CCD-1361 guard (line 244) was deployed to CC16 at the time. The
   request-sourced validation at line 258 is a defect in the **current** code regardless.

3. **Blast radius beyond POS.** `CustomerClassType/AddClassTypes` is also reachable from
   `sgs-cts-angular` and `cc_membership_portal`. Because the validation gap is server-side, every
   caller is exposed — this is the main argument for fixing at the API layer rather than per-screen.

4. **Existing duplicate data needs remediation.** Fixing the code does not clean up rows already
   created (62216/62217 and whatever the CC16/CC32 audit sheets list), nor their orphaned
   `GF_MembershipRecurringBillingItem` rows (30593/30594). A data-cleanup decision is required
   separately from the code fix.

---

## 8. Candidate fix directions (for Requirements Analysis to decide)

Recorded as options, **not** decisions — see `requirement-verification-questions.md`.

| # | Layer | Change |
|---|---|---|
| A | Server (`AddClassTypes`) | Build the overlap/duplicate set from `db.GF_CustomerClassType` for the customer, unioned with the payload — instead of from the payload alone (line 258). Hardens all callers at once. |
| B | Server (insert path) | Add an explicit pre-insert check at line 336: reject if an active, non-expired row already exists for `(CustomerId, ClassTypeId)` with an overlapping date range. |
| C | Database | Filtered unique index on `(CustomerId, ClassTypeId)` where `Status = 'A' AND IsActive = 1 AND ExpiredDate IS NULL` as a last-resort backstop. Needs existing-duplicate cleanup first. |
| D | POS client | Reconcile `response.Record` back into `AssignedMemberClasses` after a successful save, so IDs are never stale — in `MembershipClassSaleViewModel` and `CustomerProfilePopupViewModel`. |
| E | POS client | Make the post-save window close unconditional, or keep Save disabled until the collection has been refreshed. |
| F | Data | One-off cleanup script for existing duplicate rows + their recurring billing items. |

---

## 9. Code reference index

| Concern | File | Line |
|---|---|---|
| API entry point | `golfler_asp_2/PosApi/Controllers/CustomerClassTypeController.cs` | 103 |
| CCD-1361 in-request guard (insufficient) | same | 244–257 |
| **Faulty payload-sourced validation set** | same | **258** |
| Overlap loop (self-compare skip) | same | 259–296 |
| DB query used only for billing flag | same | 325, 604 |
| Unguarded insert | same | 336, 376 |
| POS endpoint constant | `golfler_pos_2/POSApp/POSApp.Data/Config/RestConfig.cs` | 1765 |
| POS HTTP call | `golfler_pos_2/POSApp/POSApp.Data/Repository/POSDataAccess.cs` | 8551 |
| **Stale-ID success handler** | `golfler_pos_2/POSApp/POSApp/ViewModels/MembershipClassSaleViewModel.cs` | **921** |
| Client-side blind guard | same | 676 |
| Conditional window close | same | 925 |
| Same exposure, second screen | `golfler_pos_2/POSApp/POSApp/ViewModels/CRM/CustomerProfilePopupViewModel.cs` | 1852 |
| Unaffected screen (reloads) | `golfler_pos_2/POSApp/POSApp/ViewModels/CRM/AddCustomerPopupViewModel.cs` | 17393 |
