# Application Design — CRB-11774 (Consolidated)

**Feature**: CRB-11774 — Event balance discrepancy from combo price / component-sum divergence
**Created**: 2026-09-21T07:29:32Z
**Scope**: narrowed by the user to two points — see `requirements.md` §11 A-3
**Repo**: `golfler_asp_2` only · **Files**: 3 · **New classes**: 0 · **Schema changes**: 0

Consolidates `components.md`, `component-methods.md`, `services.md` and `component-dependency.md`.

---

## 1. The design in one paragraph

Two of the three combo money paths are already correct. The import writer is missing a guard, and — the finding that makes this small — the machinery for re-costing open events already exists and already handles combos, but **it is only ever triggered by a tax-group change, never by a price change**. So the fix is: add one guard to the import writer, extend one boolean condition in two places, correct one genuinely defective calculation, and align a column basis. Three files, no new components.

---

## 2. Scope, as stated by the user

> 1. do not allow / reject combo price from import if the combo item detail sum is not matching
> 2. if already updated, item needs to be adjusted correctly in event product and finalize event item in save

| User point | Requirement | Component |
|---|---|---|
| 1 | **N-1** Reject divergent combo rows on import | C1 |
| 2 (already-updated items) | **N-2** Re-cost unclosed events when **price** changes, not only tax group | C1, C2 → C3 |
| 2 (event product) | **N-3** Event product save must prorate and tax on prorated amounts | C4 |
| 2 (finalize event item in save) | **N-4** Finalize writer uses the same rule and column basis | C5, C3 |

---

## 3. Components

| ID | Location | Change | Risk |
|---|---|---|---|
| **C1** | `FoodBeverage.cs` → `SaveProductOnImport` (`:724`) | N-1 guard + N-2 trigger | Low |
| **C2** | `FoodBeverage.cs` → `SaveProduct` (`:179`) | N-2 trigger only | Low |
| **C3** | `EventProducts.cs` → `RecalculateUnclosedEventProduct` (`:1385`) | N-4 column basis | Low |
| **C4** | `EventProducts.cs` → `refactorProductAmount` (`:810-866`) | **N-3 — the actual defect** | **Medium** |
| **C5** | `FoodOrder.cs` → `AddInventoryToOrderOnFinalPayment` (`:7472`) | N-4 column basis | Low |

C2 is included deliberately: the `taxGroupUpdated` gate is identical in the UI save path, so fixing only import would leave the same bug reachable through ordinary price edits.

---

## 4. The three findings this design rests on

| # | Finding | Status |
|---|---|---|
| **F1** | `SaveProductOnImport` never writes `GF_InventoryComboDetail` — import can move a combo's price and leave components stale | **Confirmed** (reporter's original finding) |
| **F2** | `RecalculateUnclosedEventProduct` exists, handles combos, and is gated on `taxGroupUpdated` at both call sites (`FoodBeverage.cs:548`, `:1107`). `taxGroupUpdated` is set only on tax-group change (`:503`, `:1077`). **No price change has ever re-costed an open event.** | **Confirmed** |
| **F3** | The residual $2.50 originates in `refactorProductAmount` skipping proration when `UnitListPrice == UnitPrice` while still taxing raw component prices | **Unverified hypothesis (A1)** — no database access |

**F2 is the important one for point 2.** It is confirmed, it does not depend on F3, and it explains "already updated items are not adjusted" directly. Even if F3 turns out wrong, N-1 and N-2 remain correct and worth shipping.

---

## 5. Behaviour changes

| # | Before | After |
|---|---|---|
| N-1 | Import silently sets a combo price that disagrees with its components | Row rejected with a named, actionable error; batch continues |
| N-2 | Price change never re-costs open events | Price change re-costs open events, exactly as a tax-group change already does |
| N-3 | `refactorProductAmount` skips proration when `UnitListPrice == UnitPrice`, taxes raw component prices (18.25 basis) against a 17.25 total | Always prorates against the component sum; taxes the prorated amounts |
| N-4 | Denominator `Sum(UnitPrice)`, value prorated `Price` | Both `Price`. No-op wherever the columns already agree |

---

## 6. Decisions made without a further question round

The user asked for this not to be complex. These were settled rather than sent back:

| Question | Decision | Rationale |
|---|---|---|
| D1 — where the allocation rule lives | **No shared component** | De-scoped. Three call sites keep their own loops. |
| D2 — how far to converge | **Fix C4, align C3/C5 basis** | Minimum that satisfies point 2 |
| D3 — `Price` or `UnitPrice` | **`Price`** | Already the prorated value; preserves observed 2.13/2.13/4.96/8.03 exactly. `UnitPrice` would change output where columns differ, unassessable without DB access. |
| D4 — where the import guard lives | **Inside `SaveProductOnImport`** | One change covers both endpoints and reuses the existing `Failure` contract |
| D5 — definition of component sum | **`Σ(Price)`, unweighted** | Matches existing proration and the ticket's own arithmetic |
| D6 — combo editor | **No change** | Divergence is legitimate and this is where it is authored (Q3 = B) |
| D7 — comparison tolerance | **Exact `decimal` equality** | NFR-1 zero-tolerance; `decimal` has no float error |
| D8 — combos outside events | **Out of scope** | Not raised by the ticket |

---

## 7. Open items carried into Construction

| # | Item | Why not resolved here |
|---|---|---|
| **R1 / AC-8** | Hypothesis F3 unverified | No database access (Q6 = C). Must be validated against a reproduction of event #12518 before sign-off. |
| **R2** | `sgs-cts-angular` import entry point not located | Expected to need **no change** (the `Failure` contract is unchanged), but unconfirmed |
| **P1** | N-2 makes re-costing fire on every price change, including every row of a bulk import | Needs a realistic import file and populated data to measure |
| **P2** | `refactorProductAmount` `DiscountAmount` will now surface on every divergent combo, not only when list ≠ selling price | Needs confirming it does not double-count against an event-level discount |
| **P3** | `RecalculateUnclosedEventProduct` swallows exceptions; under N-2 it runs far more often | Silent failure would mean stale event products — the symptom being fixed. Logging is a research question, not in scope. |

---

## 8. Verification

| AC | Covered by |
|---|---|
| AC-1 exact reconciliation | C3, C4, C5 |
| AC-2 tax on prorated basis | C4 |
| AC-3 all paths agree | C3, C4, C5 |
| AC-4 divergent row rejected | C1 |
| AC-5 matching combo imports fine | C1 |
| AC-5b limitation L1 demonstrated | C1 |
| AC-6 no regression on matched combos | all — N-4 is a no-op when columns agree |
| AC-7 detection SQL posted to Jira | standalone deliverable |
| AC-8 hypothesis F3 validated | gating task in the RePIT |
| **New** — price change re-costs open events | C1, C2 → C3 |

---

## 9. Proposed units for the next stage

| Unit | Content | Files |
|---|---|---|
| **U1** | N-1 import rejection | `FoodBeverage.cs` |
| **U2** | N-2 recalculation trigger on price change | `FoodBeverage.cs` (2 sites) |
| **U3** | N-3 + N-4 combo money correction | `EventProducts.cs`, `FoodOrder.cs` |
| **U4** | FR-4 detection SQL + Jira comment | none — deliverable only |

U3 carries essentially all the risk. U1 and U2 are independently shippable and independently valuable — **U2 alone fixes point 2 for every already-mismatched combo on an open event**, whether or not U3's hypothesis proves correct.
