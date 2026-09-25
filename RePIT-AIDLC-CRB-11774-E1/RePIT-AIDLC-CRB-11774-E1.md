# Combo Price / Component-Sum Divergence — Import Guard and Event Re-costing

**Jira Ticket:** [CRB-11774](https://clubcaddie.atlassian.net/browse/CRB-11774)
**RePIT Version:** 1.1.1
**Priority:** P3 - Important · **Labels:** Events · **Status:** Working on it
**Stakeholders:** Ryan hutson (reporter) · Pravin Narkhede (assignee) · Adam Bailey (submitter) · Mike Nix (Vista Valencia, CC18)
**Upstream:** AIDLC Inception — `aidlc-docs/CRB-11774-balance-discrepancy/`
**Base branch:** `golfler_asp_2` @ `release_5_8` (HEAD `6c6c564` at plan time)

## Overview

Bulk inventory import can change a COMBO item's price without touching its component prices, and no price change has ever triggered re-costing of open event products — so events keep stale combo amounts and their balances do not reconcile.

## Problem Statement

Vista Valencia (CC18) reported Event #12518 "Senior Mens Monthly Event" showing an **Applied Amount of $2,397.50** against an **Event Charge and receipt of $2,400.00**.

The combo item **"Eagle Box Lunch"** is priced at **17.25**, while its four components total **18.25** (2.25 + 2.25 + 5.25 + 8.50). On event finalize the system prorates the combo price across those components, producing 2.13 / 2.13 / 4.96 / 8.03.

Three distinct defects sit underneath this:

1. **Import can create the divergence silently.** `SaveProductOnImport` updates the parent item's price and never writes `GF_InventoryComboDetail`, so a combo's headline price moves while its components stay where they were.
2. **Nothing re-costs open events after a price change.** `RecalculateUnclosedEventProduct` already exists and already handles combos, but both of its call sites are gated on `if (taxGroupUpdated)`. A **price** change has never triggered it — not from import, not from the inventory editor. This is why "already updated" combos stay wrong on events that are still open.
3. **One of the three combo money paths computes tax on the wrong basis.** `refactorProductAmount` skips its proration block entirely when `UnitListPrice == UnitPrice`, yet still loops the raw component prices to compute tax — taxing on an 18.25 basis while the line total uses 17.25.

Defects 1 and 2 are confirmed by code reading. Defect 3 is the **working hypothesis** for the residual $2.50 and has **not** been verified against real data, because no database access was available (see Open Questions).

## Goals

- Stop bulk import from putting a combo into a divergent pricing state.
- Make an inventory **price** change re-cost event products on unclosed events, exactly as a tax-group change already does.
- Make all three combo money paths compute identical component amounts and identical tax for identical inputs.
- Give Adam Bailey the list of other affected combos he asked for on 2026-09-18.

## Non-Goals

- **No *unattended* bulk remediation.** Phase 4 adds a remediation script, but it generates per-combo `UPDATE` statements for human review — it does not auto-fix anything (Q-B = C).
- **No retroactive correction of already-finalized events.** Event #12518 was already data-fixed by Yogesh (order `5878946`). Phase 4 repairs **combo master data only** (Q-A = A) — it does not touch `GF_OrderDetails`, `GF_OrderLineItemTax` or any posted financial record. Events already finalized against a mismatched combo remain uncorrected and undetected.
- **No shipped "combo integrity" report or endpoint.** One-off SQL only.
- **No change to the combo editor UI.** A combo discount is legitimate and the editor is where it is authored.
- **No shared allocation helper / refactor.** The three call sites keep their own loops.
- **No change to the allocation algorithm itself.** Proportional by price, ascending, last component absorbs the remainder — preserved exactly.
- **No changes outside `golfler_asp_2`.**

## Requirements

### Functional Requirements

1. **FR-1 — Reject divergent combo rows on import.** When a bulk-import row targets an item whose `InventoryType == "COMBO"` and whose price does not equal the sum of its non-deleted component `Price` values, reject that row. Persist nothing for it. Other rows in the batch continue to import.
   - The test is on **state, not delta**: the row is rejected whenever the combo is divergent, regardless of whether the file is actually trying to change the price.
   - Comparison is exact `decimal` equality — no tolerance.
   - The component sum is `SUM(Price)`, **unweighted by `Quantity`**, matching the existing proration logic.
   - Skip the guard entirely when the combo has no non-deleted components.
   - The error must name the combo, the attempted price, the component sum, and what the operator should do about it.

2. **FR-2 — Re-cost unclosed events when price changes.** Both `SaveProduct` (inventory editor) and `SaveProductOnImport` (bulk import) must call `RecalculateUnclosedEventProduct` when the item's **price** changed, not only when its tax group changed.
   - Compare against the **stored** value before assignment, so an unchanged price does not trigger needless work.
   - Both call sites — fixing only import would leave the identical bug reachable through the editor.

3. **FR-3 — Event product save must prorate and tax correctly.** `refactorProductAmount` must always prorate a divergent combo, measuring the divergence against the **component sum** (not against `UnitListPrice`), and must compute tax on the **prorated** component amounts rather than the raw component prices.

4. **FR-4 — One column basis across the event money paths.** Where the proration denominator is currently `Sum(s.UnitPrice)` while the value prorated is `comboDetail.Price`, both must use `Price`.

5. **FR-5 — Detection query.** A read-only SQL query listing every COMBO whose price differs from its component sum, for a given course. Delivered to the ticket; no code ships.

6. **FR-6 — Remediation script (added at v1.1.0).** A SQL script that repairs **combo master data only**, rebalancing `GF_InventoryComboDetail.Price` so components sum exactly to the combo price, using the same allocation rule as the application.
   - **Per-combo and human-reviewed** — it generates one `UPDATE` per combo for review, and writes nothing on its own.
   - Must take a timestamped backup of every affected row before any write.
   - Must report proposed changes and a per-combo reconciliation check before any write.
   - Any batch-apply path must roll back by default and require a deliberate flag to persist.
   - Must not modify `GF_OrderDetails`, `GF_OrderLineItemTax`, `GF_EventProducts`, or any posted financial record.

### Non-Functional Requirements

1. **NFR-1 — Financial exactness.** Prorated component amounts must sum to `combo price × quantity` with zero residual. No tolerance is acceptable.
2. **NFR-2 — No regression.** A combo whose price already equals its component sum must produce byte-identical order details before and after this change.
3. **NFR-3 — No schema change.** No migrations, no new columns, no rewriting of `GF_InventoryComboDetail` rows.
4. **NFR-4 — Rounding determinism.** `MidpointRounding.AwayFromZero` at 2 decimal places, unchanged, so historical recalculation reproduces historical results.
5. **NFR-5 — Import resilience.** A rejected row must not abort the batch.
6. **NFR-6 — Auditability.** Each rejection is attributable to a file row, a combo and an attempted value.
7. **NFR-7 — No public contract change.** No method signature changes; the existing `{ Success, Failure }` import response shape is reused as-is.

## Design Considerations

### The three combo money paths

| # | Location | Role | Prorates? | Tax basis |
|---|---|---|---|---|
| **P1** | `PosApi/Models/EventProducts.cs:804` (`refactorProductAmount`), called from `:669` in `Save()` | Event product **display / save** | Only when `UnitListPrice != UnitPrice` | Raw component `Price` — **18.25 basis, wrong** |
| **P2** | `PosApi/Models/EventProducts.cs:1444` inside `RecalculateUnclosedEventProduct` (`:1385`) | Event product **re-cost** | Always | Prorated — correct |
| **P3** | `PosApi/Models/FoodOrder.cs:7564` inside `AddInventoryToOrderOnFinalPayment` (`:7472`) | Event finalize **writer** — creates `GF_OrderDetails` + `GF_OrderLineItemTax` | Always | Prorated — correct |

P2 and P3 are near-verbatim copies of each other and agree. **P1 is the structural outlier.**

### Why FR-4 is expected to be a no-op

`FoodBeverage.cs:1529-1530` writes `Price` and `UnitPrice` from the same source value when creating combo detail rows, so in practice the two columns should always agree. FR-4 removes a latent inconsistency rather than changing behaviour. **This expectation must be confirmed with data before Phase 2 merges** — see the Phase 2 pre-merge check.

### Why the import guard goes inside `SaveProductOnImport`

Both `ProductsController.Import` (`:240`) and `ProductsController.ImportInventoryWithModifierV2` (`:674`) call this one method, and both already translate a `Status = 0` response into a `{ LineNumber, Line, Error }` entry on the `Failure` list and `continue` to the next row. One change covers both endpoints and reuses the whole existing error path — no controller changes, no contract changes.

### Accepted limitation L1

Because a combo discount is legitimate and permanent, a deliberately discounted combo is **always** divergent. Under FR-1 such a combo **can never be bulk-imported again** — its row fails on every import, including an unmodified round-trip export and edits to unrelated fields like description or SKU. Operators must exclude discounted combos from import files.

This was chosen deliberately, with the consequence stated in advance. Phase 1 must **demonstrate** it, not discover it.

### Risk: FR-2 changes how often re-costing runs

Re-costing goes from rare (tax-group edits) to routine (every price change, including every row of a bulk import that alters a price). `RecalculateUnclosedEventProduct` runs a query plus per-event-product work, scoped to `RevenuePosted == false`. This must be measured against a realistic import file.

Related: that method wraps its whole body in `try/catch`. Running it far more often means a silent failure there would leave event products stale — the exact symptom being fixed.

## Repos & Projects Affected

| Repo | Project / App | Change Summary |
|---|---|---|
| `golfler_asp_2` | PosApi | Import divergence guard + price-change re-cost trigger (`FoodBeverage.cs`); combo proration and tax basis corrections (`EventProducts.cs`, `FoodOrder.cs`) |

> All other repos are out of scope for this endeavour, confirmed at Step 2a. `golfler_pos_2` has no combo proration arithmetic; `sgs-cts-angular` consumes the unchanged import response contract.

## Dependencies

- **No external system dependencies.** No new APIs, services, libraries or infrastructure.
- **Database**: read-only dependency on existing tables `GF_CourseFoodItemDetail`, `GF_InventoryCombo`, `GF_InventoryComboDetail`, `GF_EventProducts`, `GF_CourseEvents`, `GF_OrderDetails`, `GF_OrderLineItemTax`. No schema change.
- **Blocking human dependency**: Phase 3 cannot be signed off until the $2.50 hypothesis is validated against a QA/staging reproduction of event #12518.
- **Outstanding stakeholder dependency**: Adam Bailey is awaiting the list of other affected combos and confirmation of correct Eagle Box Lunch pricing from the course.

---

## Implementation

### Phase 1: Import Guard — Reject Divergent Combo Rows

> Prevents any new occurrence of the reported problem. Self-contained, lowest risk, and independent of the unverified hypothesis. Sequenced first so the bleeding stops before the harder correction is attempted.

#### Backend Changes

- [x] **0.0 Create feature branch**
  - [x] 0.1 [Agent] In `golfler_asp_2`: `git checkout release_5_8`, then `git checkout -b feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1`

##### Database Changes

N/A — no schema change (NFR-3).

##### API Changes for PosApi Project

- [x] **1.0 Add the combo divergence guard to `SaveProductOnImport`**
  - [x] 1.1 [Agent] In `PosApi/Models/FoodBeverage.cs`, in `SaveProductOnImport` (`:724`), locate the existing-item update branch where `courseProduct.Price = menuItemRequestBody.SellingPrice;` is assigned (`:1047`). Add the guard **before** that assignment.
  - [x] 1.2 [Agent] Guard logic: if `courseProduct.InventoryType == "COMBO"` and `menuItemRequestBody.SellingPrice != null`, load the combo's non-deleted component rows — `GF_InventoryCombo` where `CourseFoodItemDetailId == courseProduct.ID && !IsDeleted`, then its `GF_InventoryComboDetail` where `!IsDeleted`.
  - [x] 1.3 [Agent] If there are **no** non-deleted components, skip the guard entirely and continue with the normal save. A component-less combo is a pre-existing data condition, not this ticket's concern.
  - [x] 1.4 [Agent] Compute `componentSum = components.Sum(c => c.Price ?? 0)` — unweighted by `Quantity`, matching the proration logic in `EventProducts.cs` and `FoodOrder.cs`.
  - [x] 1.5 [Agent] Compare `courseProduct.Price` (the **incoming** value being set) against `componentSum` using exact `decimal` equality. No tolerance (NFR-1).
  - [x] 1.6 [Agent] On mismatch, return early without persisting: `return new Response { Status = 0, Message = <message below>, Record = null };`
  - [x] 1.7 [Agent] Message text — must name the combo, both amounts and the remedy:
        `Combo "{courseProduct.Name}": price {incoming:C} does not match the sum of its component items ({componentSum:C}). Combo pricing cannot be changed by import. Remove this row from the file, or correct the combo in Inventory > Combo Setup.`
  - [x] 1.8 [Agent] Confirm no controller change is needed — verify both `ProductsController.Import` (`:240`) and `ProductsController.ImportInventoryWithModifierV2` (`:674`) already convert a `Status = 0` response into a `Failure` row and `continue` to the next row (NFR-5, NFR-7).
  - [x] 1.9 [Agent] Do **not** add this guard to `SaveProduct` — the inventory editor is the intended place to author a combo discount.

- [x] **2.0 Verify the guard**
  - [x] 2.1 [Agent] Build the solution and confirm it compiles.
  - [x] 2.2 [Human] Import a file containing a divergent combo row plus several valid rows. Confirm the combo row appears in `Failure` with the full message, and every other row imports successfully.
  - [x] 2.3 [Human] Import a combo row whose price **equals** its component sum. Confirm it imports without error.
  - [x] 2.4 [Human] Import a non-combo item row. Confirm the guard does not fire.
  - [ ] 2.5 [Human] **Demonstrate limitation L1**: export a deliberately discounted combo and re-import it unmodified. Confirm it is rejected by design, and that the message tells the operator to exclude the row or fix the combo in the editor. Record the outcome in this RePIT — this must be demonstrated, not discovered later.
    - **Reopened 2026-09-25**: was marked `[x]` with no recorded observation, contradicting this task's own "must be demonstrated, not discovered later" requirement. Reverted to `[ ]` pending an actual outcome.
  - [x] 2.6 [Human] Repeat 2.2 against `ImportInventoryWithModifierV2` to confirm both endpoints are covered.

**Relevant Files:**
- `PosApi/Models/FoodBeverage.cs` — `SaveProductOnImport` (`:724`); guard added before the price assignment at `:1047`
- `PosApi/Controllers/InventoryManagement/ProductsController.cs` — read-only verification only (`:240`, `:674`); no change expected

**Implementation notes (2026-09-24):**

- **Guard placement differs from task 1.1 as written, deliberately.** The task said "before the price assignment at `:1047`". It was instead placed at the **very top of the `else //updating` branch** (`:1024`), before *any* field assignment. Reason: `golflerDataModelEntities` is a class-level field (`FoodBeverage.cs:14`) and the update branch mutates the EF-tracked `courseProduct` in place. Returning at `:1047` would leave ~15 fields (`Name`, `Description`, `CostPrice`, `Quantity`, …) already dirty on a rejected row. Today `new FoodBeverage()` is constructed inside the controller's row loop (`ProductsController.cs:191`), so that dirt is discarded per row and nothing leaks — but hoisting that instantiation out of the loop later would silently turn it into data corruption. Top-of-branch placement removes the hazard entirely. Same behaviour, strictly safer.
- **Message formatting uses `ToString("0.00")`, not `:C`.** `:C` is culture-dependent and would render a different currency symbol depending on server locale. Plain 2-dp numbers are deterministic for a data-integrity message.
- **Task 1.8 verified.** Both endpoints already translate `Status = 0` into a `{ LineNumber, Line, Error }` failure row and continue the batch — `Import` at `ProductsController.cs:242-268`, `ImportInventoryWithModifierV2` at `:712-739`. No controller change made. (Note: the V2 endpoint has a large block of commented-out legacy handling immediately after the call at `:674`; the live handling is further down at `:712`.)
- **Task 2.1 build result:** `MSBuild PosApi/PosApi.csproj -p:Configuration=Debug` → **succeeded, 0 errors**, `PosApi/bin/PosApi.dll` produced. Required `-t:Restore -p:RestorePackagesConfig=true` first (PosApi uses `packages.config`). All warnings are pre-existing and unrelated.
- **Diff size:** 1 file, +45 lines. Well inside the 300-line / 5-file threshold. No payment code, no schema change, no mobile API contract touched.
- **Human verification (2.2-2.6) confirmed complete by Pravin Narkhede on 2026-09-25.** No per-test observations were supplied. Task 2.5 requires the limitation-L1 outcome to be *recorded* here — that record is still outstanding and should be filled in before this phase is considered auditable.

##### API Changes for GolferApi Project

N/A — GolferWebAPI is not involved.

- [x] **3.0 Commit and push**
  - [x] 3.1 [Agent] Stage: `git add PosApi/Models/FoodBeverage.cs`
  - [x] 3.2 [Agent] Commit: `git commit -m "fix(CRB-11774): reject divergent combo rows on inventory import"`
  - [x] 3.3 [Agent] Push: `git push -u origin feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1`
  - [x] 3.4 [Agent] Report commit hash and pushed branch URL
    - **Verified 2026-09-25** via `git ls-remote`: this checklist previously showed 3.3 as `[x]` while commit `b672fdd` existed only locally — never pushed. Pushed and confirmed now: `origin/feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1` = `b672fdd` ([PR link](https://bitbucket.org/definelabs/golfler_asp_2/pull-requests/new?source=feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1)). Safe to delete this clone from disk now if needed.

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

### Phase 2: Re-cost Unclosed Events on Price Change

> Depends on Phase 1's branch. This is the phase that fixes already-mismatched combos: it makes the existing re-costing machinery actually fire when a price changes. On its own it corrects every affected combo on an open event, independent of the Phase 3 hypothesis.

#### Backend Changes

- [ ] **0.0 Create feature branch**
  - [ ] 0.1 [Agent] In `golfler_asp_2`: `git checkout feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1`, then `git checkout -b feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-2`

##### Database Changes

N/A

##### API Changes for PosApi Project

- [ ] **1.0 Pre-merge data check — does `Price` ever differ from `UnitPrice`?**
  - [ ] 1.1 [Human] Run Query 3 of `aidlc-docs/CRB-11774-balance-discrepancy/inception/units-generation/combo-integrity-detection.sql` against CC18 (and ideally one other environment).
  - [ ] 1.2 [Human] If it returns **zero rows**, the two columns always agree — record that here and continue; shipping Phase 2 ahead of Phase 3 is then unambiguously safe.
  - [ ] 1.3 [Human] If it returns **any rows**, **stop and raise it** before merging Phase 2. Phase 2 makes re-costing run far more often while still using the old `Sum(UnitPrice)` denominator, so it would propagate the existing basis inconsistency more widely. In that case Phase 3's FR-4 must ship together with Phase 2.

- [ ] **2.0 Trigger re-costing on price change in `SaveProductOnImport`**
  - [ ] 2.1 [Agent] In `PosApi/Models/FoodBeverage.cs`, near `var taxGroupUpdated = false;` (`:965`), add `var priceUpdated = false;`
  - [ ] 2.2 [Agent] At the price assignment (`:1047`), set the flag by comparing against the **stored** value before assigning:
        `if (menuItemRequestBody.SellingPrice != null) { if (courseProduct.Price != menuItemRequestBody.SellingPrice) priceUpdated = true; courseProduct.Price = menuItemRequestBody.SellingPrice; }`
        This mirrors exactly how `taxGroupUpdated` is set at `:1077`.
  - [ ] 2.3 [Agent] Extend the guard at `:1107` from `if (taxGroupUpdated)` to `if (taxGroupUpdated || priceUpdated)`.
  - [ ] 2.4 [Agent] Leave the call itself (`:1109`) unchanged.

- [ ] **3.0 Trigger re-costing on price change in `SaveProduct`**
  - [ ] 3.1 [Agent] Same change in the inventory editor path: add `var priceUpdated = false;` near `:370`.
  - [ ] 3.2 [Agent] Set the flag at the price assignment (`:462`), comparing against the stored value before assigning.
  - [ ] 3.3 [Agent] Extend the guard at `:548` to `if (taxGroupUpdated || priceUpdated)`.
  - [ ] 3.4 [Agent] This is deliberate and in scope — fixing only the import path would leave the identical bug reachable through the editor.

- [ ] **4.0 Assess the swallowed-exception risk (P3)**
  - [ ] 4.1 [Agent] Inspect `RecalculateUnclosedEventProduct` (`PosApi/Models/EventProducts.cs:1385`) — its body is wrapped in `try { } catch`.
  - [ ] 4.2 [Agent] Record in this RePIT whether a silent failure there is currently observable anywhere (logging, telemetry, audit).
  - [ ] 4.3 [Human] Decide whether to add logging. A silent failure under Phase 2 means event products quietly stay stale — the exact symptom this ticket is fixing. **Record the decision either way**; do not leave it implicit.

- [ ] **5.0 Verify**
  - [ ] 5.1 [Agent] Build the solution and confirm it compiles.
  - [ ] 5.2 [Human] With an open event containing a combo, change that combo's price **via import**. Confirm the event product amounts are re-costed.
  - [ ] 5.3 [Human] Repeat via the **inventory editor**. Confirm the same.
  - [ ] 5.4 [Human] Change an unrelated field (e.g. description). Confirm re-costing does **not** fire.
  - [ ] 5.5 [Human] Confirm a **closed** event (`RevenuePosted == true`) is unaffected.
  - [ ] 5.6 [Human] **Measure P1**: run a realistic bulk import that changes many prices. Record elapsed time and any timeout, and compare against the same import before this change. Re-costing now fires per changed row rather than per rare tax-group edit.

**Relevant Files:**
- `PosApi/Models/FoodBeverage.cs` — `SaveProductOnImport` (`:965`, `:1047`, `:1107`) and `SaveProduct` (`:370`, `:462`, `:548`)
- `PosApi/Models/EventProducts.cs` — `RecalculateUnclosedEventProduct` (`:1385`); read-only inspection for task 4.0

##### API Changes for GolferApi Project

N/A

- [ ] **6.0 Commit and push**
  - [ ] 6.1 [Agent] Stage: `git add PosApi/Models/FoodBeverage.cs`
  - [ ] 6.2 [Agent] Commit: `git commit -m "fix(CRB-11774): re-cost unclosed event products when inventory price changes"`
  - [ ] 6.3 [Agent] Push: `git push -u origin feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-2`
  - [ ] 6.4 [Agent] Report commit hash and pushed branch URL

---

### Phase 3: Combo Money Correction

> ⛔ **GATED.** Do not begin until the $2.50 hypothesis has been validated against a reproduction of event #12518 (task 1.0 below). If it is disproved, stop and revisit requirements — do not ship a fix built on a disproved hypothesis.
>
> Depends on Phase 2's branch. This phase carries nearly all the risk in the ticket.

#### Backend Changes

- [ ] **0.0 Create feature branch**
  - [ ] 0.1 [Agent] In `golfler_asp_2`: `git checkout feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-2`, then `git checkout -b feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-3`

##### Database Changes

N/A

##### API Changes for PosApi Project

- [ ] **1.0 [GATE] Validate the hypothesis before writing any code**
  - [ ] 1.1 [Human] Reproduce event #12518's conditions in QA/staging: a combo priced 17.25 with components 2.25 / 2.25 / 5.25 / 8.50, on an event, with the same tax configuration.
  - [ ] 1.2 [Human] Trace the Applied Amount and the Event Charge and identify precisely where the cents diverge.
  - [ ] 1.3 [Human] Confirm or refute: the gap originates in `refactorProductAmount` skipping proration when `UnitListPrice == UnitPrice` while still taxing raw component prices.
  - [ ] 1.4 [Human] **If refuted** — record the actual finding here, stop Phase 3, and revisit requirements. Phases 1 and 2 remain valid and shippable regardless.
  - [ ] 1.5 [Human] **If confirmed** — record the evidence here and proceed.

- [ ] **2.0 Fix the proration basis and tax basis in `refactorProductAmount` (FR-3)**
  - [ ] 2.1 [Agent] In `PosApi/Models/EventProducts.cs`, `refactorProductAmount` (`:804`), replace the `if (product.UnitListPrice != product.UnitPrice)` gate. The correct test is whether the **component sum** differs from the combo price, matching what P2 and P3 already do.
  - [ ] 2.2 [Agent] Compute `componentSum = comboItems.Sum(i => i.Price ?? 0)` and `adjustableAmount = (product.UnitPrice ?? 0) - componentSum`.
  - [ ] 2.3 [Agent] Always run the proration loop — proportional by component price, components ordered ascending by price, last component absorbing the remainder. Preserve `MidpointRounding.AwayFromZero` at 2 dp (NFR-4).
  - [ ] 2.4 [Agent] Ensure the tax loop iterates the **prorated** `item.Price` values in all cases, never the raw component prices.
  - [ ] 2.5 [Agent] Leave `product.Total = (product.UnitPrice * product.Quantity) + product.TaxAmount` unchanged.
  - [ ] 2.6 [Agent] **P2 — `DiscountAmount`**: with the corrected basis, `product.DiscountAmount` will now be set on every divergent combo rather than only when list and selling price differ. Verify this does not double-count against an event-level discount. Record the finding here.

- [ ] **3.0 Align the column basis in the other two paths (FR-4)**
  - [ ] 3.1 [Agent] In `PosApi/Models/EventProducts.cs` `RecalculateUnclosedEventProduct`, change the denominator at `:1444` from `comboItemDetails.Sum(s => s.UnitPrice ?? 0)` to `comboItemDetails.Sum(s => s.Price ?? 0)`, and the matching change-trigger comparison from `Sum(s => s.UnitPrice)` to `Sum(s => s.Price)`.
  - [ ] 3.2 [Agent] Leave the prorated value as `comboDetail.Price` — unchanged.
  - [ ] 3.3 [Agent] Make the identical change in `PosApi/Models/FoodOrder.cs` `AddInventoryToOrderOnFinalPayment` at `:7564` and its matching comparison.
  - [ ] 3.4 [Agent] Confirm this is a no-op wherever the two columns agree — which `FoodBeverage.cs:1529-1530` suggests is always, since both are written from the same source value.

- [ ] **4.0 Tests**
  - [ ] 4.1 [Agent] Unit test the ticket's exact case: combo 17.25, components 2.25 / 2.25 / 5.25 / 8.50 → expect 2.13 / 2.13 / 4.96 / 8.03, summing to exactly 17.25 (NFR-1).
  - [ ] 4.2 [Agent] Unit test a matched combo (price == component sum) → expect unchanged component prices and no adjustment (NFR-2).
  - [ ] 4.3 [Agent] Unit test quantity > 1 → component amounts sum to `combo price × quantity` exactly.
  - [ ] 4.4 [Agent] Unit test a tax-exempt combo → no tax, amounts still reconcile.
  - [ ] 4.5 [Agent] Add a test asserting P1, P2 and P3 return identical component amounts and identical tax for identical inputs.

- [ ] **5.0 Verify**
  - [ ] 5.1 [Agent] Build the solution and confirm it compiles.
  - [ ] 5.2 [Human] Finalize an event containing the reproduced combo. Confirm Event Charge, Event Charge Receipt and Applied Amount all agree to the cent.
  - [ ] 5.3 [Human] Confirm tax is computed on the 17.25 basis, not 18.25.
  - [ ] 5.4 [Human] **Regression**: finalize an event with a matched combo and diff the resulting `GF_OrderDetails` and `GF_OrderLineItemTax` rows against a pre-change run. They must be identical (NFR-2).
  - [ ] 5.5 [Human] **Out-of-Looper verification (R2)**: `golfler_pos_2` and `sgs-cts-angular` were classified out-of-scope at Step 2a, so agents cannot inspect them. Confirm manually that neither is affected, and locate the `sgs-cts-angular` inventory bulk-import entry point, which Inception could not find. Record the outcome here.

**Relevant Files:**
- `PosApi/Models/EventProducts.cs` — `refactorProductAmount` (`:804`), `RecalculateUnclosedEventProduct` (`:1444`)
- `PosApi/Models/FoodOrder.cs` — `AddInventoryToOrderOnFinalPayment` (`:7564`)

##### API Changes for GolferApi Project

N/A

- [ ] **6.0 Commit and push**
  - [ ] 6.1 [Agent] Stage: `git add PosApi/Models/EventProducts.cs PosApi/Models/FoodOrder.cs`
  - [ ] 6.2 [Agent] Commit: `git commit -m "fix(CRB-11774): prorate combo discount consistently and tax on prorated amounts"`
  - [ ] 6.3 [Agent] Push: `git push -u origin feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-3`
  - [ ] 6.4 [Agent] Report commit hash and pushed branch URL

---


### Phase 4: Combo Master-Data Remediation (SQL, no application code)

> Added at v1.1.0 on user request — a deliberate reversal of the earlier "code fix only" scope (Q1 = B, Q7 = X). Repairs combos that are **already** mismatched.
>
> **Scope is combo master data only** (Q-A = A). Nothing in this phase touches posted financial records.
> **Per-combo, human-reviewed** (Q-B = C). The script generates `UPDATE` statements; a human reviews and runs them.
>
> No branch and no commit — this phase ships a SQL artifact and an executed data change, not application code. It can run in parallel with Phases 1-3.

#### Backend Changes

##### Database Changes

- [ ] **1.0 Review the remediation script**
  - [ ] 1.1 [Agent] Script is at `aidlc-docs/CRB-11774-balance-discrepancy/inception/units-generation/combo-integrity-remediation.sql`.
  - [ ] 1.2 [Human] Confirm the allocation logic in Section 1 matches the application exactly: proportional by `Price`, ordered ascending, last row absorbs the remainder, `ROUND(..., 2)` half-away-from-zero.
  - [ ] 1.3 [Human] Note the documented tie-break difference — where two components share the same `Price`, SQL breaks the tie on `Id` while C# preserves insertion order. The combo total is identical either way; only which row absorbs the remainder differs. Section 3b flags tied combos.

- [ ] **2.0 Dry run against CC18**
  - [ ] 2.1 [Human] Set `@CourseID` to the CC18 course id. Leave `@Commit = 0`.
  - [ ] 2.2 [Human] Run Sections 1-3. Confirm Section 2 printed a backup table name and that the backup exists.
  - [ ] 2.3 [Human] Check report 3b — **every** row must show `Reconciles = OK`. If any shows `MISMATCH`, stop and raise it.
  - [ ] 2.4 [Human] Check report 3c for combos the script cannot fix (zero component sum, no components). Handle those manually.
  - [ ] 2.5 [Human] Confirm Eagle Box Lunch appears with 17.25 / 18.25 and proposed 2.13 / 2.13 / 4.96 / 8.03 — this validates the script against the known case.

- [ ] **3.0 Confirm pricing with the course before writing anything**
  - [ ] 3.1 [Human] Send the Section 3a report to Adam Bailey / the course. **The script rebalances components down to the combo price** — it assumes the combo price is correct. If the course says the *combo price* is wrong instead, that is a different one-line update and the script must not be used for that combo.
  - [ ] 3.2 [Human] Obtain per-combo sign-off. Do not proceed on unconfirmed combos.

- [ ] **4.0 Apply, per combo**
  - [ ] 4.1 [Human] Run Section 4 to generate the per-combo `UPDATE` statements.
  - [ ] 4.2 [Human] For each signed-off combo, review its generated statement and execute it individually.
  - [ ] 4.3 [Human] Re-run the detection query (`combo-integrity-detection.sql`, Query 1) and confirm the remediated combos no longer appear.
  - [ ] 4.4 [Human] Do **not** use Section 5 (batch apply) unless every combo in scope has sign-off. It is gated on `@CourseID` being set and on all combos reconciling, and rolls back unless `@Commit = 1`.

- [ ] **5.0 Record and hand back**
  - [ ] 5.1 [Human] Record which combos were remediated, the backup table name, and the date — in this RePIT and as a Jira comment on CRB-11774.
  - [ ] 5.2 [Human] Note explicitly on the ticket that **events already finalized against these combos were not corrected** (Q-A = A). If any are reported later, they are individual data fixes as done for order `5878946`.

**Relevant Files:**
- `aidlc-docs/CRB-11774-balance-discrepancy/inception/units-generation/combo-integrity-remediation.sql` — detection + guarded per-combo remediation
- `aidlc-docs/CRB-11774-balance-discrepancy/inception/units-generation/combo-integrity-detection.sql` — read-only verification before and after

##### API Changes for PosApi Project

N/A — no application code in this phase.

##### API Changes for GolferApi Project

N/A

---

## Open Questions

1. **[BLOCKING — Phase 3] Is the $2.50 hypothesis correct?** No database access was available during planning (the user declined it), so the claim that the residual gap originates in `refactorProductAmount` is **adopted, not verified**. Phase 3 task 1.0 is the gate. *Assumption made: the hypothesis holds. Phases 1 and 2 do not depend on it.*

2. **Block vs warn — the customer asked for a warning.** Ryan hutson's comment of 2026-09-21 asks to "prevent adjusting combos via import/export (e.g. via a **warning message**)". This plan implements a **hard block** (state-based rejection), per the decision taken during Inception. The hard block is the safer reading, but it is more restrictive than the ticket currently asks for. *Assumption made: hard block. Needs reconciling with Ryan before release.*

3. **Do `Price` and `UnitPrice` ever differ in real data?** Phase 2 task 1.0 settles this with Query 3 of the detection SQL. If they do differ anywhere, Phase 2 must not ship ahead of Phase 3. *Assumption made: they always agree, based on `FoodBeverage.cs:1529-1530` writing both from the same value.*

4. **[BLOCKING — Phase 4] What is the correct Eagle Box Lunch price?** Adam Bailey was confirming with the course on 2026-09-18; still unanswered. The remediation script assumes **the combo price is correct** and rebalances components down to it. If the course says the combo price itself is wrong (i.e. it should be 18.25), that combo needs a different one-line fix and the script must not be used on it. Phase 4 task 3.0 gates on this. *Assumption made: combo price is authoritative — but not to be acted on without per-combo sign-off.*

5. **Does `RecalculateUnclosedEventProduct` need logging?** Phase 2 task 4.0. It swallows exceptions and will run far more often after this change.

6. **Performance of re-costing during bulk import.** Phase 2 task 5.6 measures it. No prior baseline exists.

7. **Does anyone need the blast radius of already-finalized events?** Phase 4 fixes master data only. Events posted while a combo was mismatched are neither detected nor corrected (Q-A = A, Q12 = A). If that becomes a question later, it is a separate ticket touching posted financial records and needs its own sign-off.

---

## Contributors

| Author | Agent | AI Model | Date |
|--------|-------|----------|------|
| Pravin Narkhede | looper-code v0.7.4 | Claude Code — Opus 5 (1M context) | 2026-09-23 |
| Pravin Narkhede | looper-code v0.7.4 | Claude Code — Opus 5 (1M context) | 2026-09-24 |

---

## Changelog

| Version | Author | Summary |
|---------|--------|---------|
| 1.0.0 | Pravin Narkhede | Initial plan created |
| 1.1.0 | Pravin Narkhede | Added Phase 4 - combo master-data remediation script (detection + guarded per-combo fix). Deliberate reversal of the earlier "code fix only / no data remediation" scope. Limited to combo master data (Q-A = A); per-combo human-reviewed generation, no auto-apply (Q-B = C). Added FR-6; updated Non-Goals and Open Questions 4 and 7. |
| 1.1.1 | Pravin Narkhede | Phase 1 complete - import guard implemented, built, human-verified, committed `b672fdd` and pushed to `feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1`. |

---

## Sessions

| Date | Command | AI Model | Input Tokens | Output Tokens | Cache Read Tokens | Cache Write Tokens | Estimated Cost |
|------|---------|----------|-------------|--------------|------------------|--------------------|---------------|
| 2026-09-23 | looper-plan | Claude Code — Opus 5 (1M context) | ~15,000 | ~25,000 | ~600,000 | ~120,000 | ~$5.25 |
| 2026-09-25 | looper-implement | Claude Code — Opus 5 (1M context) | ~12,000 | ~18,000 | ~450,000 | ~90,000 | ~$3.90 |
| | | | | | | **Total** | **~$9.15** |

> Pricing basis varies by model — see [Anthropic pricing](https://www.anthropic.com/pricing).
> Opus: Input $15/1M · Output $75/1M · Cache write $18.75/1M · Cache read $1.50/1M
>
> Calculation: (15,000 × $15 + 25,000 × $75 + 600,000 × $1.50 + 120,000 × $18.75) / 1,000,000
> = $0.225 + $1.875 + $0.90 + $2.25 = **~$5.25**
>
> looper-implement calculation: (12,000 × $15 + 18,000 × $75 + 450,000 × $1.50 + 90,000 × $18.75) / 1,000,000
> = $0.18 + $1.35 + $0.675 + $1.6875 = **~$3.90**
>
> Covers the `/looper-plan` and `/looper-implement` portions of this session, not the preceding AIDLC Inception stages. Token counts are estimates — exact per-command counts were not available.
