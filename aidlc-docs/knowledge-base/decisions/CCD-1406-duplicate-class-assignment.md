---
title: Decisions — CCD-1406 (Duplicate Class Assignment Root-Cause Findings and Approved Fix Scope)
tags: [membership, class-assignment, defect, CCD-1406, CCD-1361]
source_features: [CCD-1406]
last_updated: 2026-09-21
related_files:
  - aidlc-docs/CCD-1406-duplicate-class-assignment/inception/requirements/root-cause-analysis.md
  - aidlc-docs/CCD-1406-duplicate-class-assignment/inception/requirements/requirement-verification-questions.md
  - aidlc-docs/CCD-1406-duplicate-class-assignment/inception/requirements/requirements.md
  - golfler_asp_2/PosApi/Controllers/CustomerClassTypeController.cs
  - golfler_pos_2/POSApp/POSApp/ViewModels/MembershipClassSaleViewModel.cs
  - golfler_pos_2/POSApp/POSApp/ViewModels/CRM/CustomerProfilePopupViewModel.cs
  - golfler_pos_2/POSApp/POSApp/ViewModels/CRM/AddCustomerPopupViewModel.cs
---
# Decisions — CCD-1406

## Overview

CCD-1406 investigated duplicate `GF_CustomerClassType` rows for the same customer + class. Root-cause analysis established the diagnosis as fact (see the Findings below); Requirements Analysis has now been **approved**, fixing the scope decisions below. The durable rules/flow knowledge this investigation surfaced live in `business-logic/membership.md` and `flows/customer-class-assignment.md`.

## Rules

### Finding — CCD-1361 and CCD-1406 are the same defect family at different scopes

**Finding**: CCD-1361 previously patched duplicate class-assignment entries arriving *within a single HTTP request* (a guard that rejects a request containing more than one `ID == null` entry for the same `ClassTypeId`). CCD-1406 is the *cross-request* case of the identical underlying weakness: the server's duplicate/overlap validation is built from the request payload rather than the database, so it can only ever see duplication that is visible within one payload. Two requests, each containing exactly one `ID == null` entry for the same class, sail through the CCD-1361 guard untouched because neither request individually contains a duplicate — the duplication only exists when the two requests (and the database) are considered together.

**Why this matters going forward**: any future request-scoped duplicate guard added to this endpoint (or a similar one) will have the same structural blind spot unless it also consults persisted state. Treat "the guard only sees what's in the payload" as the root architectural issue, not the specific CCD-1361 fix as a completed solution.

### Finding — stale-client-ID is a recurring POS client-state hazard

**Finding**: A POS client screen that (a) loads a customer's class list once into memory when the screen opens, and (b) on a successful save does not reconcile the server's returned record (with its newly-assigned `ID`) back into that in-memory collection, is left holding an `ID == null` "phantom" entry for a class that has actually already been persisted. If the screen instance stays open (e.g. because a dialog-close guard fails to fire) and the user saves again, the phantom is re-submitted as a new insert, producing a duplicate row — and, because class assignment and recurring billing are written together, a duplicate billing item as well.

This is recorded as a **general pattern**, not a one-off bug, because it was observed to vary by screen within the same client:

| ViewModel | Reloads customer classes after a successful save? | Exposed to this hazard? |
|---|---|---|
| `MembershipClassSaleViewModel` | No — appends the same stale object it started with | Yes |
| `CustomerProfilePopupViewModel` | No — only raises an `AfterUpdate` event, does not refetch | Yes |
| `AddCustomerPopupViewModel` | Yes — calls `LoadCustomerClasses2()` after save | No |

**Implication for future work**: any POS ViewModel (in this or another feature) that caches server-identified records in memory and mutates that cache across multiple save cycles should be checked for the same pattern — does it reconcile server-assigned IDs after a save, and does it reliably tear down/reload on the success path rather than leaving a stale in-memory view reachable for a second save.

### Decision — fix is server-side only, in `AddClassTypes`, repo `golfler_asp_2` only

**Decision**: The approved fix touches only `PosApi.Controllers.CustomerClassTypeController.AddClassTypes` in `golfler_asp_2`. No changes to `golfler_pos_2`, `sgs-cts-angular`, or `cc_membership_portal`.

**Rationale**: `AddClassTypes` is the single shared entry point for every calling client (see `flows/customer-class-assignment.md`), so a server-only fix protects all callers at once without requiring a coordinated multi-repo release.

### Decision — duplicate definition: same CustomerId + same ClassTypeId + same EffectiveDate, active row

**Decision**: A submitted `ID == null` entry is treated as a duplicate when an existing `GF_CustomerClassType` row matches all of: same `CustomerId`, same `ClassTypeId`, same `EffectiveDate` (date component), and the row is active (`Status = 'A'`, `IsActive = 1`).

**Rationale**: This is the narrowest of the candidate duplicate definitions considered, and it was validated directly against the reported incident (rows 62216/62217 share `EffectiveDate = 2026-09-14 00:00:00`). A broader overlap-based definition was considered and rejected as carrying higher regression risk against legitimate sequential re-assignments (e.g. re-assigning an expired class with a later `EffectiveDate` must keep succeeding).

**Accepted limitation**: a stale client that re-sends the same class with a *different* `EffectiveDate` is not caught by this narrow rule. Treated as a genuine data-entry variation, not this defect.

### Decision — on detection, reject the whole request using the existing `Response` envelope

**Decision**: When the duplicate definition above matches, `AddClassTypes` rejects the entire request immediately — no partial save — returning `Response { Status = 0, Message = "<message>", Record = null }`, the same convention already used by every other guard in this method. No change to the request/response contract shape.

**Rationale**: Consistency with the method's existing error-handling convention avoids a new response shape that would require client updates, and whole-request rejection matches how every other validation guard in `AddClassTypes` already behaves.

### Decision — scope exclusions

**Decision**: The following are explicitly out of scope for CCD-1406:
- Cleanup of existing duplicate `GF_CustomerClassType` rows (and their paired `GF_MembershipRecurringBillingItem` rows) already in the database
- A recurring/scheduled duplicate-detection report
- The POS client stale-ID fix (`MembershipClassSaleViewModel.cs:921`, `CustomerProfilePopupViewModel.cs:1852` continue to discard `response.Record`)
- Any database-level unique constraint or filtered index

**Rationale**: Scope discipline — this ticket is a targeted server-side validation fix, not a data-cleanup, reporting, client-hardening, or schema-change initiative. Each exclusion is a legitimate, separately-scoped follow-up if needed.

**Accepted trade-off**: because the POS client keeps its stale-ID defect, a user who saves twice on an unrefreshed screen will now get a **repeating rejection error** (the overlap/duplicate message) where the screen previously appeared to succeed silently — and the error will recur on every Save attempt until the screen is closed and reopened, since nothing in the client refreshes its in-memory collection. This trade was made deliberately: correct data (no duplicate row/billing item) was chosen over a smoother client-side error experience. A follow-up ticket against `golfler_pos_2` is the appropriate remedy and is not part of CCD-1406.

**Known residual risk**: a read-then-insert check does not close a true concurrent race — two requests executing the check at the same instant could both pass. The observed incident was **14 seconds apart** (sequential, not concurrent), so this fix fully covers the observed case. Closing the race genuinely would require a database unique constraint, which is explicitly out of scope above.

## Open Questions

- **Exact calling screen not fully pinned**: the payload shape observed in the incident log points to `MembershipClassSaleViewModel`, but an observed client-side date-stamping behavior matches a helper that, in the analyzed `release_5_8` source, exists only in `CustomerProfilePopupViewModel` and `AddCustomerPopupViewModel`. The production build involved in the incident (CC16, 2026-09-14) may differ from `release_5_8`. Flag for human review before attributing a fix to one specific screen.
- **CC16 build verification pending (FR-7)**: requirements.md records this as required before Construction but leaves the exact sequencing (hard gate before Construction vs. RePIT Phase 1 vs. informational) unresolved (clarification question C2, unanswered). Flag for human review before Construction begins.
