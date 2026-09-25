# Units of Work — CRB-11774

**Created**: 2026-09-21T07:29:32Z
**Decomposition decisions**: U-Q1 = A · U-Q2 = B · U-Q3 = B · U-Q4 = B (recommendations accepted)
**Repo**: `golfler_asp_2` · **Base branch**: `release_5_8` · **Construction path**: Looper (Path B)

Units here are **work packages mapping to Looper RePIT phases**, not independently deployable services. This is a brownfield monolith correction — no new modules, no deployment boundaries.

---

## Release grouping (U-Q2 = B)

| Increment | Units | Gated by | Rationale |
|---|---|---|---|
| **Increment 1** | U1, U2 | Nothing | Both rest on **confirmed** findings (F1, F2). U2 alone corrects every already-mismatched combo on an open event. Releasable without waiting on hypothesis validation. |
| **Increment 2** | U3 | **AC-8** — hypothesis A1/F3 validated against a reproduction of event #12518 | Rests on an **unverified** hypothesis. Coupling it to Increment 1 would let a wrong hypothesis delay a fix that was never in doubt. |

**U4 is not a unit** (U-Q3 = B) — the detection SQL is delivered as an Inception artifact at `inception/units-generation/combo-integrity-detection.sql` and posted to Jira. AC-7 still tracks it.

---

## U1 — Import rejection of divergent combo rows

| | |
|---|---|
| **Requirement** | N-1 |
| **RePIT phase** | Phase 1 |
| **Repo / file** | `golfler_asp_2` → `PosApi/Models/FoodBeverage.cs` |
| **Component** | C1 — `SaveProductOnImport` (`:724`) |
| **Risk** | Low |
| **Depends on** | Nothing |

### Responsibility
Prevent bulk inventory import from setting a COMBO item's price to a value that disagrees with the sum of its component prices.

### Scope
- Add a guard in `SaveProductOnImport`: for `InventoryType == "COMBO"`, compare incoming price against `Σ(GF_InventoryComboDetail.Price)` for non-deleted components.
- Exact `decimal` comparison, no tolerance (NFR-1).
- Unweighted sum — `Σ(Price)`, not `Σ(Price × Quantity)` — matching existing proration and the ticket's arithmetic.
- On mismatch: return `Status = 0` with the specified message, persist nothing for that row.
- Skip the guard when the combo has no non-deleted components (pre-existing data condition, not this ticket's concern).

### Out of scope
- No controller changes — both endpoints already convert `Status = 0` into a `{ LineNumber, Line, Error }` failure row.
- No combo editor changes (FR-2.3).

### Done criteria
- [ ] AC-4 — divergent combo row rejected with a named, actionable error; other rows in the batch import successfully
- [ ] AC-5 — combo row whose price equals its component sum imports normally
- [ ] AC-5b — **limitation L1 demonstrated**: a round-trip export/import of a deliberately discounted combo fails by design, and the error text tells the operator to remove the row or fix the combo in the editor
- [ ] Both endpoints verified (`Import`, `ImportInventoryWithModifierV2`)
- [ ] Unit tests covering: divergent combo, matching combo, non-combo item, combo with zero components, NULL component price

### Carried open items
- None

---

## U2 — Re-cost unclosed events when price changes

| | |
|---|---|
| **Requirement** | N-2 |
| **RePIT phase** | Phase 2 |
| **Repo / file** | `golfler_asp_2` → `PosApi/Models/FoodBeverage.cs` |
| **Components** | C1 (`SaveProductOnImport` `:1107`), C2 (`SaveProduct` `:548`) → C3 |
| **Risk** | Low (code) / Medium (runtime volume — see P1) |
| **Depends on** | Nothing. Touches the same file as U1 but a different concern; Phase 2 chains off Phase 1's branch. |

### Responsibility
Make an inventory **price** change re-cost event products on unclosed events, exactly as a tax-group change already does.

### The defect
`RecalculateUnclosedEventProduct` (`EventProducts.cs:1385`) already exists, already selects event products on events where `RevenuePosted == false`, and already handles combos — including event products whose own item *is* the combo. But both call sites are gated:

```
if (taxGroupUpdated) { eventProduct.RecalculateUnclosedEventProduct(courseProduct.ID); }
```

`taxGroupUpdated` is set only on tax-group change (`:503`, `:1077`). **No price change has ever triggered re-costing** — not by import, not by ordinary UI edit.

### Scope
- Add a `priceUpdated` local flag in both methods, set where the selling price is assigned, compared against the **stored** value before assignment so an unchanged price does not trigger needless work. Mirrors exactly how `taxGroupUpdated` is set today.
- Extend both guards to `if (taxGroupUpdated || priceUpdated)`.
- **Both** call sites — fixing only the import path would leave the identical bug reachable through the inventory editor.

### Out of scope
- No change to `RecalculateUnclosedEventProduct` itself under this unit (its column-basis correction belongs to U3).
- Closed events (`RevenuePosted == true`) remain untouched — consistent with Q12 = A.

### Done criteria
- [ ] Changing a combo's price via import re-costs its event products on unclosed events
- [ ] Changing a combo's price via the inventory editor does the same
- [ ] Changing an unrelated field does **not** trigger recalculation
- [ ] Closed events are unaffected
- [ ] **P1 addressed** — recalculation measured against a realistic bulk import (it now fires per changed row, not per rare tax-group edit); result recorded in the RePIT
- [ ] **P3 assessed** — `RecalculateUnclosedEventProduct` wraps its body in `try/catch`; under this unit it runs far more often, so a silent failure would reproduce the exact stale-event-product symptom being fixed. Decide and record whether it should log.

### Carried open items
- **P1** — recalculation volume
- **P3** — swallowed exceptions

---

## U3 — Combo money correction

| | |
|---|---|
| **Requirements** | N-3, N-4 |
| **RePIT phase** | Phase 3 |
| **Repo / files** | `golfler_asp_2` → `PosApi/Models/EventProducts.cs`, `PosApi/Models/FoodOrder.cs` |
| **Components** | C4 (`refactorProductAmount` `:810-866`), C3 (`RecalculateUnclosedEventProduct` `:1437-1458`), C5 (`AddInventoryToOrderOnFinalPayment` `:7551-7578`) |
| **Risk** | **Medium — carries nearly all the risk in this ticket** |
| **Depends on** | Nothing technically, but **gated by AC-8** |

### Responsibility
Make all three combo money paths compute the same component amounts and the same tax for the same inputs.

### Scope

**N-3 — `refactorProductAmount` (the actual defect)**
- Replace the `UnitListPrice != UnitPrice` gate with a comparison against the **component sum**, matching what C3 and C5 already do.
- Always prorate the divergence; compute tax on the **prorated** amounts, never the raw component prices.

**N-4 — single column basis, applied to C3 and C5**
- Denominator changes from `Sum(s.UnitPrice)` to `Sum(s.Price)`.
- Value prorated stays `comboDetail.Price`.
- **No-op wherever the two columns already agree** — which is the expected case and what makes it safe.

### Unchanged (explicitly)
- The allocation algorithm itself — proportional by price, ascending order, last component absorbs the remainder (Q9 = A).
- `MidpointRounding.AwayFromZero` at 2 dp (NFR-4).
- `GF_OrderLineItemTax` row creation and service-charge handling in C5.

### Done criteria
- [ ] AC-1 — component amounts sum to exactly `combo price × quantity`; Event Charge, receipt and Applied Amount agree
- [ ] AC-2 — tax computed on the prorated basis (17.25), not the raw component basis (18.25)
- [ ] AC-3 — all three paths return identical component amounts and tax for identical inputs
- [ ] AC-6 — combos whose price equals their component sum produce **byte-identical** order details before and after (NFR-2)
- [ ] **AC-8 — hypothesis A1/F3 validated** against a reproduction of event #12518. If disproved, stop and revisit requirements; do **not** declare the fix complete on a disproved hypothesis.
- [ ] **P2 resolved** — `refactorProductAmount` sets `DiscountAmount`; with the corrected basis this now surfaces on every divergent combo rather than only when list ≠ selling price. Confirm it does not double-count against an event-level discount.
- [ ] **R2 resolved / U-Q4** — `golfler_pos_2` and `sgs-cts-angular` confirmed unaffected, with evidence recorded. Includes locating the Angular inventory import entry point, which Inception could not find.
- [ ] Unit tests: the ticket's exact case (17.25 combo; 2.25 / 2.25 / 5.25 / 8.50 components → 2.13 / 2.13 / 4.96 / 8.03), a matched combo, quantity > 1, and a tax-exempt combo

### Carried open items
- **R1 / AC-8** — unverified hypothesis (blocking)
- **R2** — Angular import entry point not located
- **P2** — `DiscountAmount` double-count risk

---

## Not a unit — combo integrity detection SQL

| | |
|---|---|
| **Requirement** | FR-4 / AC-7 |
| **Deliverable** | `inception/units-generation/combo-integrity-detection.sql` |
| **Action** | Run against CC18, post query + results as a Jira comment on CRB-11774 |

Answers Adam Bailey's outstanding request for a list of other affected combos. No code ships, no branch, no build — treating it as a RePIT phase would add ceremony to a one-query deliverable while Adam waits.

---

## Summary

| Unit | Phase | Files | Risk | Gated by | Increment |
|---|---|---|---|---|---|
| U1 | 1 | `FoodBeverage.cs` | Low | — | 1 |
| U2 | 2 | `FoodBeverage.cs` | Low / Med runtime | — | 1 |
| U3 | 3 | `EventProducts.cs`, `FoodOrder.cs` | **Medium** | **AC-8** | 2 |

**Total**: 3 units, 3 files, 1 repo. Well inside the Looper "stop if uncertain" thresholds (300 lines / 5 files) — but this is money arithmetic, so AC-8 gates regardless of size.
