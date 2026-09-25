# Fix duplicate class assignment in PosApi AddClassTypes

**Jira Ticket:** [CCD-1406](https://clubcaddie.atlassian.net/browse/CCD-1406)
**RePIT Version:** 1.0.0
**Priority:** P3 - Important
**Labels:** `CCStability`
**Reporter / Assignee:** Praful More
**Origin:** AIDLC Inception (Bridge Path B) — see `aidlc-docs\CCD-1406-duplicate-class-assignment\`

## Overview

Duplicate rows are created in `GF_CustomerClassType` when the same class assignment is submitted
twice from a client whose in-memory class list is stale. Duplicate detection in
`CustomerClassTypeController.AddClassTypes` is computed from the client-supplied request payload
rather than from the database, so an already-persisted class re-sent with `ID: null` passes every
guard and is inserted again. This RePIT replaces that payload-sourced check with a database-sourced
one.

## Problem Statement

On CC16 (2026-09-14), customer 622185 was assigned class type 1332 twice — rows **62216**
(19:16:25.217) and **62217** (19:16:39.933) — 14 seconds apart, each with its own
`GF_MembershipRecurringBillingItem` (30593 and 30594). The duplication therefore propagates into
recurring billing, not just the class table.

Root cause, established during AIDLC Inception (full trace in
`aidlc-docs\CCD-1406-duplicate-class-assignment\inception\requirements\root-cause-analysis.md`):

1. **Server (`CustomerClassTypeController.cs:258`)** — the validation set is built from
   `request.CustomerClassTypes`, not `db.GF_CustomerClassType`. A row that exists in the database
   but is absent from the payload is invisible to every check that follows. The self-comparison
   guard `x.ID != existingFutureOrActiveClass.ID` additionally evaluates `null != null` → `false`.
2. **CCD-1361 guard (`:244`)** — rejects duplicates only *within a single request*. Both CCD-1406
   inserts arrived in separate requests carrying one `ID == null` entry each, so it passed.
3. **Insert (`:336`, `:376`)** — `ID == null` is treated as an unconditional insert, with no
   database pre-check and no unique constraint backstop.
4. **POS client** — discards the server-assigned ID from `response.Record`, leaving an `ID: null`
   phantom in its collection that the next Save re-sends as new. **Out of scope for this RePIT**
   (see Non-Goals).

## Goals

- Prevent creation of duplicate `GF_CustomerClassType` rows for the same customer, class type and
  effective date, regardless of which client sends the request or how stale its local state is
- Fix at the API layer so all callers (WPF POS, Angular CCOnline, Member Portal) are protected with
  no client release
- Preserve every existing validation rule in `AddClassTypes` unchanged
- Confirm the `golfler_asp_2` branch/build deployed to CC16 before writing the fix

## Non-Goals

- **Cleanup of existing duplicate rows** (62216/62217 and the CC16/CC32 audit-sheet rows) and their
  orphaned `GF_MembershipRecurringBillingItem` rows — excluded by AIDLC decision D1
- **Recurring duplicate-detection report** / the ticket's original "check for 4 weeks" ask — D1
- **POS client stale-ID fix** (`MembershipClassSaleViewModel.cs:921`,
  `CustomerProfilePopupViewModel.cs:1852`) — excluded by D2/D5; follow-up ticket recommended
- **Database unique constraint / filtered index** — excluded by D2
- Changes to `golfler_pos_2`, `sgs-cts-angular`, `cc_membership_portal`
- Broader overlap-based duplicate definition — excluded by D3 in favour of the narrow definition

## Requirements

### Functional Requirements

1. **FR-1** — Duplicate detection must query `GF_CustomerClassType` for the customer, not inspect
   `request.CustomerClassTypes`.
2. **FR-2** — A submitted entry with `ID == null` is a duplicate when an existing row matches all of:
   same `CustomerId`, same `ClassTypeId`, same `EffectiveDate` (date component), and the row is
   active (`Status = 'A'` and `IsActive = 1`).
   *Accepted limitation*: a stale client re-sending the same class with a **different**
   `EffectiveDate` is not caught. Deliberate — catching it needs the broader overlap definition,
   which risks blocking legitimate sequential re-assignments.
3. **FR-3** — On match, reject and insert nothing. Response must use the existing convention:
   `return new Response { Status = 0, Message = "<message>", Record = null };` and name the class
   (`ClassTypeName`), consistent with every other guard in this method.
4. **FR-4** — Rejection is whole-request, not partial. No partial-save semantics.
5. **FR-5** — Existing validation rules must not regress (see Design Considerations for the list).
6. **FR-6** — The fix must protect every caller of `POST /CustomerClassType/AddClassTypes`.
7. **FR-7** — Verify which `golfler_asp_2` branch/build is deployed to CC16 and whether the line
   references below hold on the branch being patched.

### Non-Functional Requirements

1. **NFR-1** — The new query must be scoped to the customer and, where the schema allows, the
   club/course. It must not read across customers or clubs.
2. **NFR-2** — Prefer a single query covering the customer's existing classes, reused across the
   loop, over one query per submitted entry.
3. **NFR-3** — No change to the request or response shape of `AddClassTypes`. No client redeployment
   required.
4. **NFR-4** — Change confined to `AddClassTypes`. No refactoring of the surrounding method; no
   changes to the insert path's billing, ledger or customer-group logic.
5. **NFR-5** — Existing `Logger.Trace` calls retained, so a recurrence stays diagnosable from logs
   alone — the method by which this bug was originally traced.
6. **NFR-6** *(documented limit, not a requirement)* — A read-then-insert check does not close a true
   concurrent race; two simultaneous requests could both pass. The observed incident was 14 seconds
   apart and therefore sequential, so FR-1 fully addresses it. Closing the race needs a database
   unique constraint, excluded by D2.

## Design Considerations

**Target method**: `PosApi/Controllers/CustomerClassTypeController.cs` → `AddClassTypes` (line 103).

**The faulty line (258)**:
```csharp
var allExistingFutureOrActiveClasses = request.CustomerClassTypes
    .Where(f => f.ExpiredDate == null || f.ExpiredDate.Value >= currentCourseDate)
    .ToList();
```

**Existing rules that must not regress (FR-5)** — verified verbatim against `release_5_8`:

| Rule | Line | Message |
|---|---|---|
| Outstanding dues block membership delete | 141 | "This Member has dues outstanding towards the club and hence cannot be deleted." |
| Sub-members cannot purchase classes | 165 | "Memberships can only be purchased by new customer or current primary members. However, your current role as a sub member is not eligible to purchase classes." |
| One membership per management company (MCO) | 167 | "You have already opted membership on another club belongs to same management company." |
| Mandatory contact fields on new signup | 176–195 | "First name / Last name / Email / Address / Mobile is mandatory" |
| Membership Id uniqueness | 202 | "Membership Id '{id}' is already in use. Please use a different Membership Id." |
| CCD-1361 in-request duplicate guard | 244–257 | "Duplicate class assignment is not allowed in a single request - {ClassTypeName}" |
| Class assignment limit per club | 270 | "Membership assignment limit has been reached for the class - {ClassTypeName}" |
| Effective/expiry overlap (new classes) | 290 | "Membership already has the active class, Please set the effective date after the existing class expiry - {ClassTypeName}" |
| Effective/expiry overlap (existing classes) | 316 | "Membership already has the active class, Please set the effective date after the existing class expiry - {ClassTypeName}" |

The CCD-1361 guard at 244 **stays**. It solves the in-payload case; FR-1 solves the cross-request
case. Complementary, not redundant.

**Note on line 325** — `customersExistingClasses` already queries the database, but its only use is
at line 604 (`if (customersExistingClasses.Count > 0) isNewCashClassAdded = false;`) — a billing
flag, not a duplicate guard. Do not overload it; NFR-4 requires the new check to stand alone.

**Risk profile**: `AddClassTypes` is a ~500-line method combining nine validation rules with the
insert path plus billing, ledger, customer-group and billing-schedule side effects. The risk is
regression in neighbouring logic, not in the new check. A **false positive would block legitimate
membership sales at the point of sale** — this is the highest-consequence failure mode and drives
the narrow FR-2 definition.

**Detailed design** — TBD (Step 2: exact query shape, placement relative to line 258, and whether
the existing overlap loop is left untouched or fed from the same DB-sourced set).

## Repos & Projects Affected

| Repo | Project / App | Change Summary |
|---|---|---|
| `golfler_asp_2` | PosApi | Database-sourced duplicate guard in `CustomerClassTypeController.AddClassTypes` |

> All other repos are out of scope per AIDLC decisions D2/D5. `golfler_pos_2`, `sgs-cts-angular` and
> `cc_membership_portal` call this endpoint and are protected automatically (FR-6, NFR-3) — no change
> and no coordinated release required.

## Dependencies

- **Database**: `GF_CustomerClassType`, `GF_MembershipRecurringBillingItem` (read/write; no schema change)
- **CC16 environment access** — required for FR-7 build/branch verification (Phase 1)
- **Test environment + test customer** — required for acceptance testing (Phase 2)
- No external systems or third-party APIs

---

## Implementation

### Phase 1: CC16 Build & Branch Verification

> Sequenced first because every line reference in this RePIT was derived from the `release_5_8`
> stable mirror, while the incident occurred on CC16 on 2026-09-14. If the deployed build diverges,
> Phase 2's plan must be corrected before code is written rather than after.

#### Backend Changes

> No code changes in this phase — verification only. No feature branch is created here.

##### Database Changes
N/A

##### API Changes for PosApi Project

- [ ] **1.0 Verify the deployed CC16 build**
  - [ ] 1.1 [Human] Identify which `golfler_asp_2` branch/build is deployed to CC16 and record it in this RePIT
  - [ ] 1.2 [Agent] Confirm whether the CCD-1361 guard (line 244) exists on that branch
  - [ ] 1.3 [Agent] Confirm the line references in Design Considerations hold on that branch — 258, 290, 316, 336, 376
  - [ ] 1.4 [Agent] Record any divergence from `release_5_8` here and update Phase 2 tasks accordingly

**Relevant Files:**
- `PosApi/Controllers/CustomerClassTypeController.cs` — verification target, no change in this phase

##### API Changes for GolferApi Project
N/A

#### Changes for POSAPI Consumers

##### WPF PosApp
N/A

##### Angular CConline App
N/A

##### FnB React Native App
N/A

##### Mobile POS App (React Native)
N/A

#### Changes for GolferApi Consumers

##### API Manager (PHP CodeIgniter)
N/A

##### Member Portal (PHP CodeIgniter)
N/A

##### Android Mobile App (Kotlin)
N/A

##### iOS App (Swift)
N/A

---

### Phase 2: Database-Sourced Duplicate Guard

> TBD — tasks generated after the plan is approved.

#### Backend Changes

##### API Changes for PosApi Project

TBD

**Relevant Files:**
- `PosApi/Controllers/CustomerClassTypeController.cs` — add database-sourced duplicate check

---

## Open Questions

- **C2 (carried from AIDLC)** — sequencing of the CC16 build verification. Resolved by assumption as
  **Phase 1 of this RePIT** (AIDLC clarification C2 = B, recommended and not contradicted). Revisit
  if the user wants a hard stop before Construction instead.
- **Exact calling POS screen not pinned** — the logged payload's field casing fingerprints
  `MembershipClassSaleViewModel`, but the client-stamped `CreatedDate`/`ModifiedDate` matches a
  helper found only in the other two ViewModels on `release_5_8`. Strong evidence the CC16 build
  differs. Does not affect this server-side fix; relevant only to the deferred client follow-up.
- **Publishing** — `aidlc-docs\` is not the Bitbucket repo named in CLAUDE.md's Plan Publishing rule,
  so neither the AIDLC docs nor this RePIT have been published. Unresolved.

---

## Contributors

| Author | Agent | AI Model | Date |
|--------|-------|----------|------|
| Pravin Narkhede | looper-code v0.7.4 | Claude Code — Opus 5 | 2026-09-21 |

---

## Changelog

| Version | Author | Summary |
|---------|--------|---------|
| 1.0.0 | Pravin Narkhede | Initial plan created |

---

## Sessions

TBD — appended at the end of this looper-plan run.
