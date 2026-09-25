# CCD-1406 — Requirements

**Feature**: CCD-1406 — CC | Stability | Check if Duplicate Class assigned to Members
**Jira**: [CCD-1406](https://clubcaddie.atlassian.net/browse/CCD-1406) — Task, P3 - Important, label `CCStability`
**Stage**: INCEPTION — Requirements Analysis
**Generated**: 2026-09-21T14:20:00Z
**Depth**: Standard

---

## 1. Intent Analysis

| Aspect | Assessment |
|---|---|
| **User request** | Duplicate class assignments appear in production and could not be reproduced. Trace the POS → backend request path and identify where duplicate-creation validation fails. |
| **Request clarity** | Clear — supported by a production request log, the duplicate DB rows, and a completed code-level trace |
| **Request type** | **Bug Fix** |
| **Scope estimate** | **Single Component** — `PosApi.Controllers.CustomerClassTypeController.AddClassTypes` |
| **Complexity estimate** | **Moderate** — the change itself is small, but it sits inside a long method carrying several other validation rules that must not regress |
| **Project type** | Brownfield |

**Root cause** (established before this stage — see [`root-cause-analysis.md`](root-cause-analysis.md)):
duplicate-detection logic in `AddClassTypes` is computed from the **client-supplied request payload**
rather than from the database, so a class already persisted but re-sent by a stale client with
`ID: null` passes every guard and is inserted again.

---

## 2. Scope Decisions

Taken from `requirement-verification-questions.md` (round 1) and
`requirement-clarification-questions.md` (clarification round).

| # | Decision | Value | Source |
|---|---|---|---|
| D1 | Deliverable | Code fix only — no data cleanup, no monitoring report | Q1 = A |
| D2 | Fix layer | Server only (`AddClassTypes`) | Q2 = A |
| D3 | Duplicate definition | Same `CustomerId` + `ClassTypeId` + same `EffectiveDate` | Q4 = C |
| D4 | Response on detection | Reject the request with an error message | C1 = A |
| D5 | Repos in scope | `golfler_asp_2` only | Q5 = A |
| D6 | CC16 build verification | Required — sequencing still open (C2 unanswered) | Q6 = A |
| D7 | Construction path | Path B — Looper RePIT | Q7 = A |
| D8 | Extensions | Security: No · Resiliency: No · PBT: No | Q8/Q9/Q10 |

---

## 3. Functional Requirements

### FR-1 — Duplicate detection must read from the database
`AddClassTypes` must determine whether a submitted class assignment already exists by querying
`GF_CustomerClassType` for the customer, **not** by inspecting `request.CustomerClassTypes`.

The current validation set at
`PosApi/Controllers/CustomerClassTypeController.cs:258` is built from the request payload. Any row
that exists in the database but is absent from the payload is invisible to every check that follows.
This is the defect.

**Priority**: Must have

### FR-2 — Definition of a duplicate
A submitted entry with `ID == null` is a duplicate when an existing `GF_CustomerClassType` row
matches **all** of:

- same `CustomerId`
- same `ClassTypeId`
- same `EffectiveDate` (date component)
- row is active — `Status = 'A'` and `IsActive = 1`

Per D3 this is the narrowest of the three definitions considered. It was validated against the
reported incident: rows 62216 and 62217 both carry `EffectiveDate = 2026-09-14 00:00:00`, so the
narrow rule is sufficient for this bug.

**Known limitation, accepted**: a stale client that re-sends the same class with a *different*
`EffectiveDate` will not be caught by this rule. That case is deliberately out of scope under D3 —
it is a genuine data-entry variation, and catching it would require the broader overlap definition
(original Q4 option B), which carries a higher regression risk against legitimate sequential
re-assignments.

**Priority**: Must have

### FR-3 — Rejection behaviour
When FR-2 matches, the request must be rejected and no row inserted. The response must follow the
existing convention used throughout this controller:

```csharp
return new Response { Status = 0, Message = "<message>", Record = null };
```

The message must name the class (`ClassTypeName`), consistent with every other validation message in
this method.

**Priority**: Must have

### FR-4 — Rejection is whole-request, not partial
Consistent with every existing guard in `AddClassTypes`, rejection returns immediately and no part of
the request is persisted. The method must not adopt partial-save semantics.

**Priority**: Must have

### FR-5 — Existing validation rules must not regress
`AddClassTypes` already enforces the rules below. All must continue to behave exactly as they do
today; the new check is **additive**.

| Rule | Line | Message |
|---|---|---|
| Outstanding dues block membership delete | 141 | "This Member has dues outstanding towards the club and hence cannot be deleted." |
| Sub-members cannot purchase classes | 165 | "Memberships can only be purchased by new customer or current primary members. However, your current role as a sub member is not eligible to purchase classes." |
| One membership per management company (MCO) | 167 | "You have already opted membership on another club belongs to same management company." |
| Mandatory contact fields on new signup | 176–195 | "First name / Last name / Email / Address / Mobile is mandatory" |
| Membership Id uniqueness | 202 | "Membership Id '{id}' is already in use. Please use a different Membership Id." |
| **CCD-1361 in-request duplicate guard** | 244–257 | "Duplicate class assignment is not allowed in a single request - {ClassTypeName}" |
| Class assignment limit per club | 270 | "Membership assignment limit has been reached for the class - {ClassTypeName}" |
| Effective/expiry overlap (new classes) | 290 | "Membership already has the active class, Please set the effective date after the existing class expiry - {ClassTypeName}" |
| Effective/expiry overlap (existing classes) | 316 | "Membership already has the active class, Please set the effective date after the existing class expiry - {ClassTypeName}" |

The CCD-1361 guard at 244 stays in place. It solves the *in-payload* case; FR-1 solves the
*cross-request* case. They are complementary, not redundant.

**Priority**: Must have

### FR-6 — Fix applies to every caller
Because the fix is server-side, it must protect all clients of
`POST /CustomerClassType/AddClassTypes` — the WPF POS app (`golfler_pos_2`), `sgs-cts-angular`, and
`cc_membership_portal` — with no client-side change required. This is the primary justification for
D2 (server-only).

**Priority**: Must have

### FR-7 — Verify the deployed CC16 build
Before the fix is written, confirm which `golfler_asp_2` branch/build is deployed to CC16 and whether
it matches `release_5_8` — specifically whether the CCD-1361 guard (line 244) is present, and whether
the line references in this document hold against the branch actually being patched.

**Open**: whether this is a hard gate before Construction, RePIT Phase 1, or informational
(clarification question C2, unanswered). This does not block Requirements Analysis or any later
Inception stage; it must be settled before Construction begins.

**Priority**: Must have (sequencing TBD)

---

## 4. Non-Functional Requirements

### NFR-1 — Multi-tenant isolation
The new database query must be scoped to the customer and, where the schema allows, the club/course —
consistent with the platform rule that queries carry tenant scoping. It must not read across
customers or clubs.

### NFR-2 — Query cost
The check adds at most one indexed lookup per submitted `ID == null` entry, on a path that already
performs multiple queries per entry (`GF_ClassTypeClub`, `GF_ClassTypeClubSaleStrategy`,
`GF_ClassTypeBillingSchedule`). A single query covering the customer's existing classes, reused
across the loop, is preferred over one query per entry. No measurable latency regression is expected.

### NFR-3 — API contract stability
No change to the request or response shape of `AddClassTypes`. The rejection uses the existing
`Response { Status, Message, Record }` envelope already returned by every other guard, so no client
needs redeployment to understand it.

### NFR-4 — Surgical change
Change confined to `CustomerClassTypeController.AddClassTypes`. No refactoring of the surrounding
method, no changes to the insert path's billing/ledger/customer-group logic.

### NFR-5 — Observability
The existing `Logger.Trace` calls in this method are retained. A rejection should be traceable in the
PosApi log to the same degree as the existing guards, so a recurrence can be diagnosed from logs
alone — the method by which this bug was originally diagnosed.

### NFR-6 — Concurrency (documented limit, not a requirement)
A read-then-insert check does not close a true concurrent-race window: two requests executing the
check simultaneously could both pass. The observed incident was **14 seconds apart**, so it is
sequential, not concurrent, and FR-1 fully addresses it. Closing the race would require a database
unique constraint — explicitly out of scope under D1/D2 (original Q2 option C). Recorded so the
residual risk is known and not rediscovered later.

---

## 5. Out of Scope

Each of these was considered and explicitly excluded by a recorded decision:

| Item | Excluded by |
|---|---|
| Cleanup of existing duplicate rows (62216/62217 and the CC16/CC32 audit-sheet rows) and their `GF_MembershipRecurringBillingItem` rows (30593/30594) | D1 (Q1 = A) |
| Recurring duplicate-detection report / the ticket's original "check for 4 weeks" ask | D1 (Q1 = A) |
| **POS client stale-ID fix** — `MembershipClassSaleViewModel.cs:921` and `CustomerProfilePopupViewModel.cs:1852` continue to discard `response.Record` | D2 (Q2 = A), D5 (Q5 = A) |
| Database unique constraint / filtered index | D2 (Q2 = A) |
| `golfler_pos_2`, `sgs-cts-angular`, `cc_membership_portal` changes | D5 (Q5 = A) |
| Broader overlap-based duplicate definition | D3 (Q4 = C) |

### Accepted consequence of leaving the client unfixed

This is the most important known trade-off in this feature and is recorded deliberately.

The POS client will continue to hold an `ID: null` entry after a successful save and will continue to
re-send it. With D4 (reject with an error), a user who saves twice on an unrefreshed screen will now
see *"Membership already has the active class..."* where the screen previously appeared to succeed —
and, because nothing refreshes the client's collection, **that error will repeat on every subsequent
Save until the screen is closed and reopened**.

This is a deliberate trade: correct data over a smoother error path. A follow-up ticket against
`golfler_pos_2` is the appropriate remedy and is **not** part of CCD-1406.

---

## 6. Acceptance Criteria

### AC-1 — Cross-request duplicate is rejected
Send `POST /CustomerClassType/AddClassTypes` twice, unchanged, with a `CustomerClassTypes` entry of
`{ "ID": null, "ClassTypeId": <X>, "EffectiveDate": <D> }` for a customer who does not yet hold class
`<X>`.

- First call: succeeds, one row created.
- Second call: `Status = 0` with the duplicate message. **No second row.**

Verify:

```sql
SELECT ID, CustomerId, ClassTypeId, Status, IsActive, EffectiveDate, CreatedDate
FROM GF_CustomerClassType
WHERE CustomerId = <customer> AND ClassTypeId = <X>
ORDER BY CreatedDate;
```

Exactly one row, and exactly one corresponding `GF_MembershipRecurringBillingItem`.

### AC-2 — The original incident no longer reproduces
Replaying the logged 19:16:24 and 19:16:39 payloads from
`D:\1-logs\duplicate class assignemnt\Untitled-2.txt` against a test customer produces one row, not
two.

### AC-3 — Legitimate assignments still succeed
- A customer with no existing assignment of class `<X>` can be assigned it.
- A customer whose existing assignment of class `<X>` has expired can be re-assigned it with a later
  `EffectiveDate` (must **not** be blocked — this is what D3's narrow definition protects).
- Assigning a *different* class to a customer who already holds other classes still succeeds.

### AC-4 — No regression in existing validation
Every rule in FR-5 still fires with its exact current message. The CCD-1361 in-request guard still
rejects two identical `ID == null` entries inside one payload.

### AC-5 — Update path unaffected
Requests carrying real `ID` values (updates to effective/expiry dates, expiring a class) behave
exactly as before. The new check applies only to `ID == null` entries.

### AC-6 — All callers protected
The rejection occurs at the API layer, verifiable by direct HTTP call with no POS client involved.

### AC-7 — Build verification recorded
The `golfler_asp_2` branch/build deployed to CC16 is confirmed and documented, with any divergence
from `release_5_8` in `AddClassTypes` noted (FR-7).

---

## 7. Summary

A single server-side defect in `AddClassTypes` allows duplicate class assignments: duplicate
detection is computed from the client's request payload rather than from the database, so an
already-persisted class re-sent with `ID: null` by a stale client is inserted again.

The fix is **surgical and server-only** — replace the payload-sourced validation set at
`CustomerClassTypeController.cs:258` with a database-sourced check, using the narrow duplicate
definition (same customer + class + effective date), rejecting with the existing `Response` envelope.
One repo (`golfler_asp_2`), one method, no API contract change, and every client is protected without
a POS release.

Two things are knowingly deferred and documented rather than silently dropped: **existing duplicate
rows are not cleaned up**, and **the POS client keeps its stale-ID defect**, which means users on an
unrefreshed screen will now see a repeating error where they previously saw apparent success.

---

## 8. Traceability

| Requirement | Source | Evidence |
|---|---|---|
| FR-1 | Root cause §3.1 | `CustomerClassTypeController.cs:258` |
| FR-2 | Q4 = C | Rows 62216 / 62217 share `EffectiveDate 2026-09-14` |
| FR-3, FR-4 | C1 = A | Existing `Response` convention, lines 141–316 |
| FR-5 | Root cause §3.3, code scan | Lines 141, 165, 167, 176, 202, 244, 270, 290, 316 |
| FR-6 | Q2 = A, Q5 = A | Shared endpoint across POS / Angular / portal |
| FR-7 | Q6 = A | Root cause §7 caveat 2 |
| NFR-6 | Root cause §2.3 | 14-second gap between requests 2 and 3 |
| Out-of-scope (client) | Q2 = A, Q5 = A | `MembershipClassSaleViewModel.cs:921` |
