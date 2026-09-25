# Requirements — CRB-11774

**Feature**: CRB-11774 — Event balance discrepancy from combo price / component-sum divergence
**Jira**: [CRB-11774](https://clubcaddie.atlassian.net/browse/CRB-11774) — Bug, P3 - Important, label `Events`
**Stage**: Inception → Requirements Analysis
**Created**: 2026-09-21T07:29:32Z
**Status**: **Final** — all 16 questions answered (14 initial + follow-up Q11, Q12). No open questions.

---

## 1. Intent Analysis

| Aspect | Assessment |
|---|---|
| **User request** | Event #12518 "Senior Mens Monthly Event" at Vista Valencia (CC18, 5.7.15) shows Applied Amount $2,397.50 against an Event Charge and receipt of $2,400.00. Root cause reported by the assignee: the combo item "Eagle Box Lunch" is priced 17.25 while its four components total 18.25, a divergence that bulk inventory import can introduce silently. |
| **Request type** | **Bug Fix** with a preventative **Enhancement** component (import validation) |
| **Scope estimate** | **Multiple Components** — inventory bulk import, event finalize / charge calculation, and the UI surfaces that report import failures |
| **Complexity estimate** | **Moderate** — small code surface, but it is money arithmetic on live customer financial records |
| **Repos in scope** | `golfler_asp_2`, `golfler_pos_2`, `sgs-cts-angular` (Q8) |
| **Construction path** | **Path B — Looper** (RePIT), per the Construction Methodology opt-in |

---

## 2. Domain Decision (drives everything else)

**A combo priced below the sum of its components is legitimate and intentional** — it is a combo *discount* (Q3 = B). Components keep their standalone prices; the difference is a real discount that must be prorated across components at sale/finalize time.

Therefore the defect is **not** the divergence itself. The defect is that the codebase contains more than one way of handling that divergence, and those ways disagree, which leaks cents into event balances.

This reframes the reported root cause. The assignee's import finding is correct and confirmed, but it is the *trigger*, not the whole fault: import creates a divergence the operator did not intend, and the inconsistent downstream handling then turns that divergence into a balance error.

---

## 3. Evidence Base

### 3.1 Confirmed by code reading

| # | Finding | Location |
|---|---|---|
| E1 | `SaveProductOnImport` — the shared write path behind **both** inventory import endpoints — never writes `GF_InventoryComboDetail`. It updates the parent item's selling price only. An import can therefore move a combo's price while leaving component prices untouched. | `PosApi/Models/FoodBeverage.cs:724`, called from `PosApi/Controllers/InventoryManagement/ProductsController.cs:240` (`Import`) and `:674` (`ImportInventoryWithModifierV2`) |
| E2 | The event-finalize combo proration reproduces the reported split exactly: 2.25→2.13, 2.25→2.13, 5.25→4.96, 8.50→8.03. | `PosApi/Models/EventProducts.cs:1437-1458` |
| E3 | That proration **reconciles exactly** to the combo price (2.13+2.13+4.96+8.03 = 17.25) because the last component, ordered by price, absorbs the rounding remainder. It does not by itself lose cents. | `PosApi/Models/EventProducts.cs:1450-1458` |
| E4 | The same block mixes two different columns of `GF_InventoryComboDetail`: the denominator is `Sum(s.UnitPrice)` but the value actually prorated is `comboDetail.Price`. Correct only while the two columns agree. | `PosApi/Models/EventProducts.cs:1442-1453` |
| E5 | `golfler_pos_2` contains combo **models and display** but no proration arithmetic (no `adjustmentFactor` / `adjustableAmount`). Combo money is computed server-side. | `POSApp/POSApp.Data/DataModels/…`, `ViewModels/Settings/InventoryCombo.cs` |
| E6 | `sgs-cts-angular` owns the combo editor (`setup-combo` component). No inventory bulk-import screen was found under `src/app/setting/inventory-center/` — the import entry point still needs locating. | `src/app/setting/inventory-center/add-manage-items/inventory-management-popup/setup-combo/` |

### 3.2 Working assumption — explicitly unverified

**A1.** The residual $2.50 originates in `refactorProductAmount` (`PosApi/Models/EventProducts.cs:810-866`), a second and structurally different combo path. It skips its adjustment block entirely when `UnitListPrice == UnitPrice`, yet still computes tax by looping the raw component `Price` values — taxing on an 18.25 basis while the line total uses 17.25.

Per Q5 = B this assumption is adopted as the design basis. Per Q6 = C there is **no database access**, so it cannot be confirmed against event #12518's actual rows before implementation.

> **Risk R1 (accepted by the answers given)**: if A1 is wrong, the delivered fix may not close the $2.50 gap. Construction must therefore include a step that validates A1 against real data — via a QA/staging reproduction — **before** the fix is considered verified. This is carried into the Looper RePIT as a gating task, not left to post-release discovery.

---

## 4. Functional Requirements

### FR-1 — Combo divergence is a first-class, prorated discount
The system shall treat `combo price − Σ(component prices)` as a combo discount, and shall apply **one** allocation rule to it wherever combo money is computed.

- **FR-1.1** The allocation rule is the existing event-finalize behaviour (Q9 = A): proportional to component price, components ordered ascending by price, with the **last** component absorbing the rounding remainder so the allocated amounts sum **exactly** to the combo price.
- **FR-1.2** The prorated component amounts shall sum exactly to `combo price × quantity`, with zero residual cents, for every combo and quantity.
- **FR-1.3** Tax, service charge and gratuity for a combo shall be computed on the **prorated** component amounts, never on the raw component prices. *(This is the corrective change implied by assumption A1.)*
- **FR-1.4** All **three** combo money paths shall produce identical component amounts and identical tax for the same inputs: `refactorProductAmount` (`EventProducts.cs:810-866`), the event charge preview path (`EventProducts.cs:1437-1458`), and the event-finalize **writer** path (`FoodOrder.cs:7551-7578`, inside `AddInventoryToOrderOnFinalPayment`). *(Amended — see §11.)*
- **FR-1.5** The column-basis inconsistency at `EventProducts.cs:1442-1453` shall be resolved so that a single column of `GF_InventoryComboDetail` is used consistently as both the proration denominator and the prorated value.

### FR-2 — Bulk inventory import shall reject divergent combo rows (state-based)
The import shall **reject any row for a COMBO item whose price does not equal the sum of its non-deleted component prices**, with a validation error naming the combo, the attempted price and the component sum. Other rows in the same file shall continue to import (Q2 = A, Q11 = B).

The test is on **state, not delta**: the row is rejected whenever the combo is in a divergent condition, regardless of whether the import file is actually trying to change the price.

- **FR-2.1** The rejection shall be surfaced in the import result payload so the operator sees it immediately, alongside existing per-row import errors.
- **FR-2.2** The block shall apply to both import endpoints — `ProductsController.Import` and `ProductsController.ImportInventoryWithModifierV2` — since both share `SaveProductOnImport`.
- **FR-2.3** Combo pricing shall remain fully editable through the combo editor UI. This requirement restricts the import path only.
- **FR-2.4** The error message shall tell the operator what to do — i.e. that the row must be removed from the import file, or the combo corrected in the combo editor first.

> **Accepted limitation L1 (decided at Q11 = B, with the consequence stated before the decision).**
> Because a combo discount is legitimate and permanent (FR-1 / Q3 = B), a deliberately discounted combo is *always* in the divergent state. Under FR-2 such a combo therefore **can never be bulk-imported again** — its row fails on every import, including a plain round-trip of an unmodified export, and including edits to unrelated fields on that row such as description, SKU or barcode.
>
> Operators must exclude discounted combos from import files. The trade-off accepted here is: eliminate any possibility of import silently altering combo pricing, at the cost of making discounted combos un-importable. Operational guidance to courses is a support/documentation task outside this ticket's code scope.

### FR-3 — Event-level correction, no master-data rewriting
Where a combo's divergence affects an event, the difference shall be handled as a discount **on that event's order details only** (Q7 = X). The system shall not rewrite `GF_InventoryComboDetail` master prices as a side-effect of event processing.

- **FR-3.1** No bulk migration or automatic rebalance of existing mismatched combos shall ship (Q1 = B, Q7 = X).
- **FR-3.2** Event #12518 / order `5878946` is already data-fixed by Yogesh Waghulde and requires no further action from this ticket.

### FR-4 — Detection query for already-affected combos
A **one-off SQL query** shall be produced (Q4 = A) that lists, for a given course, every COMBO item whose price differs from the sum of its non-deleted `GF_InventoryComboDetail` prices, showing item name, combo price, component sum and delta.

- **FR-4.1** This is a delivered artifact for the ticket, not shipped product code. No admin report or endpoint is in scope.
- **FR-4.2** The query answers Adam Bailey's outstanding request on the ticket and shall be posted as a Jira comment with its results.

### FR-5 — Surface coverage
- **FR-5.1** `golfler_asp_2` — all of FR-1 and FR-2. This is where the confirmed defect lives.
- **FR-5.2** `sgs-cts-angular` — display the new FR-2 import rejection to the operator, and confirm the combo editor communicates that combo price and component sum may legitimately differ. The import entry point must be located first (see E6).
- **FR-5.3** `golfler_pos_2` — **verification only** unless research finds client-side combo money arithmetic. E5 indicates POS displays combos but computes no proration, so the expected change here is nil-to-minimal. Scope to be confirmed during Looper research; if no change is needed, this is recorded and the repo drops out.

---

## 5. Non-Functional Requirements

| # | Requirement |
|---|---|
| **NFR-1** | **Financial exactness.** Allocated component amounts must sum to the combo total with zero residual. No tolerance threshold is acceptable. |
| **NFR-2** | **No regression in existing combo sales.** Combos where price equals the component sum must produce byte-identical order details before and after the change. |
| **NFR-3** | **Backward compatibility of stored data.** No schema change to `GF_InventoryCombo` / `GF_InventoryComboDetail`, and no rewriting of existing rows (FR-3.1). |
| **NFR-4** | **Rounding determinism.** Rounding must remain `MidpointRounding.AwayFromZero` at 2 decimal places, matching current behaviour, so historical recalculation reproduces historical results. |
| **NFR-5** | **Import resilience.** A rejected combo row must not abort the import batch; remaining rows continue (FR-2). |
| **NFR-6** | **Auditability.** Import rejections must be attributable — which combo, which attempted value, which file row. |
| **NFR-7** | **Testability.** The allocation rule must be extracted or exposed such that it can be unit-tested directly against the 17.25 / 18.25 four-component case from this ticket. |

---

## 6. Explicitly Out of Scope

| Item | Reason |
|---|---|
| Bulk remediation of existing mismatched combos | Q1 = B, Q7 = X — code fix only; data handled by ops per-course |
| Shipped "combo price integrity" admin report or endpoint | Q4 = A — one-off SQL only |
| Retroactive recalculation of already-finalized events other than #12518 | Q7 = X, Q12 = A — already-finalized events stand as posted; support data-fixes individually on report, as Yogesh did for #12518 |
| Detection of already-affected *finalized events* (as opposed to combos) | Q12 = A — FR-4 lists mismatched **combos** only; it does not enumerate events already mis-posted, so the blast radius stays unmeasured by choice |
| Security Baseline extension | Opted out — no new external surface, auth change or PII handling |
| Property-Based Testing extension | Opted out — conventional unit tests including the ticket's case |
| Resiliency Baseline extension | Opted out — no new service dependencies or failure modes |
| `cc_api_manager`, `cc_membership_portal`, mobile apps | Not selected in Q8 |

---

## 7. Extension Configuration

| Extension | Enabled | Decided At |
|---|---|---|
| Looper (Construction) | **Yes** | Requirements Analysis |
| Security Baseline | No | Requirements Analysis |
| Property-Based Testing | No | Requirements Analysis |
| Resiliency Baseline | No | Requirements Analysis |

---

## 8. Construction Approach

Looper is opted in, so AIDLC Code Generation is replaced by the **Bridge Handoff Protocol (Path B)**.

- **Task workspace**: `RePIT-AIDLC-CRB-11774-balance-discrepancy-E1\`
- **RePIT document**: `RePIT-AIDLC-CRB-11774-balance-discrepancy-E1.md`
- **Base branches** (Q10 = A, from `looper-code\artifacts\project-structure.md`):

| Repo | Release Branch |
|---|---|
| `golfler_asp_2` | `release_5_8` |
| `golfler_pos_2` | `release_5_8` |
| `sgs-cts-angular` | `release_v1_7` |

No extension rules gate the Looper phases, since all three opt-in extensions were declined.

---

## 9. Acceptance Criteria

| # | Criterion |
|---|---|
| **AC-1** | For a combo priced 17.25 with components 2.25 / 2.25 / 5.25 / 8.50, event finalize produces component amounts summing to exactly 17.25 × quantity, and the Event Charge, Event Charge Receipt and Applied Amount all agree. |
| **AC-2** | Tax on that combo is computed on the prorated amounts (basis 17.25), not the raw component prices (basis 18.25). |
| **AC-3** | `refactorProductAmount` and the event-finalize path return identical component amounts and tax for identical inputs. |
| **AC-4** | A bulk import row for a COMBO item whose price differs from its component sum is rejected with a named, actionable error; other rows in the file import successfully. |
| **AC-5** | A bulk import row for a COMBO item whose price **equals** its component sum imports normally — the rejection is scoped to divergent combos only and does not break combo import generally. |
| **AC-5b** | Limitation L1 is demonstrated and documented, not discovered later: a round-trip export/import of a deliberately discounted combo is confirmed to fail by design, with the error message telling the operator to exclude the row or fix the combo in the editor. |
| **AC-6** | Combos whose price equals their component sum produce unchanged order details — no regression. |
| **AC-7** | The FR-4 SQL query returns Eagle Box Lunch for CC18 and is posted to CRB-11774 with its results. |
| **AC-8** | Assumption A1 is validated against a reproduction of event #12518 before the fix is signed off; if A1 proves wrong, the finding is recorded and requirements are revisited rather than the fix being declared complete. |

---

## 10. Summary

The reported symptom is a $2.50 gap on one event. The confirmed mechanism is that bulk inventory import changes a combo's headline price without touching its component prices, creating a divergence the operator never intended. The decided domain model is that such a divergence is a legitimate combo *discount*, so the fix is not to forbid divergence but to (a) stop import from authoring it silently, and (b) make every code path prorate it the same way — including tax, which is the most likely source of the missing cents.

Three things are deliberately carried forward as known weaknesses rather than hidden:

1. The precise origin of the $2.50 is an **adopted hypothesis, not a verified fact** (A1), because database access was declined. AC-8 gates sign-off on validating it.
2. Import rejection is **state-based** (Q11 = B), which permanently prevents bulk-importing any deliberately discounted combo — limitation **L1**, accepted with the consequence stated in advance.
3. The **blast radius is unmeasured** (Q12 = A): other events may already carry the same silent error, and nothing in this ticket will find them.

---

## 11. Post-Approval Amendments

Recorded openly rather than edited in silently. Both findings come from deeper code research performed at the start of Application Design, after this document was approved.

### A-1 (2026-09-21) — there are **three** combo money paths, not two

`FR-1.4` originally named two. A third was found: `PosApi/Models/FoodOrder.cs:7551-7578`, inside `AddInventoryToOrderOnFinalPayment` (`:7472`). **This is the path that actually writes the `GF_OrderDetails` rows** — it is the origin of the reported 2.13 / 2.13 / 4.96 / 8.03 values, and it is a near-verbatim copy of the `EventProducts.cs:1437-1458` block.

| # | Path | Role | Tax basis |
|---|---|---|---|
| P1 | `EventProducts.cs:810-866` (`refactorProductAmount`, called from `:669`) | Event product **display / read** | Raw component `Price` — **skips proration entirely when `UnitListPrice == UnitPrice`** |
| P2 | `EventProducts.cs:1437-1458` | Event charge **preview / aggregate** | Prorated `comboDetailUniPrice` — correct |
| P3 | `FoodOrder.cs:7551-7578` | Event finalize **writer** (creates `GF_OrderDetails` + `GF_OrderLineItemTax`) | Prorated `comboOrderDetail.UnitPrice` — correct |

P2 and P3 are duplicated logic that agrees. **P1 is the structural outlier**, which strengthens rather than weakens hypothesis A1: it is the only one of the three that can tax on the 18.25 basis while totalling on 17.25.

**Effect on requirements**: FR-1.4 updated to cover all three. FR-1.5 (the `Sum(UnitPrice)` denominator vs `Price` prorated mismatch) now applies to P2 **and** P3, since P3 carries the same copy-pasted defect. No change to scope, cost or acceptance criteria — the work was always "make the paths agree"; there is simply one more path than recorded.

### A-2 (2026-09-21) — the import error contract already exists

`FR-2.1` required the rejection to surface in the import result payload. Research shows **no contract change is needed**: `ProductsController.Import` already returns `Record = { Success, Failure }` where each failure is `{ LineNumber, Line, Error }`, and per-row validation failures already `continue` past the bad row while the batch proceeds.

**Effect on requirements**: FR-2.1 and NFR-5 are already satisfied by existing infrastructure; the work reduces to adding one more validation case and its message. This also de-risks FR-5.2 — if `sgs-cts-angular` already renders the `Failure` list, the Angular change may be **nil**, not merely minor. To be confirmed once R2 (locating the import entry point) is resolved.

### A-3 (2026-09-21) — **scope narrowed by the user to two points**, and the mechanism for point 2 identified

The user reviewed the Application Design questions and cut the scope back, in their words:

> 1. do not allow / reject combo price from import if the combo item detail sum is not matching
> 2. if already updated, item needs to be adjusted correctly in event product and finalize event item in save

This supersedes the broader hardening implied by the earlier FR set. It does **not** change FR-1's allocation rule or FR-2's rejection rule — it removes the optional extras.

#### Mechanism found for point 2 (new, confirmed)

`RecalculateUnclosedEventProduct` (`EventProducts.cs:1385`) already exists to re-cost event products on unclosed events (`RevenuePosted == false`), and it already handles combos — including finding event products whose own item is the combo.

**But both of its call sites are gated on a tax-group change only:**

| Call site | Guard | Consequence |
|---|---|---|
| `FoodBeverage.cs:548-551` inside `SaveProduct` (normal UI edit) | `if (taxGroupUpdated)` | A **price** change never triggers recalculation |
| `FoodBeverage.cs:1107-1110` inside `SaveProductOnImport` (import) | `if (taxGroupUpdated)` | A **price** change never triggers recalculation |

`taxGroupUpdated` is set in exactly two places (`:503`, `:1077`), both on tax-group change. **No price change — by import or by ordinary UI edit — has ever caused unclosed event products to be re-costed.**

This is the concrete, confirmed mechanism behind "already-updated items are not adjusted correctly". It is a better-evidenced finding than hypothesis A1 and does not depend on it.

#### Revised requirement set (supersedes the FR numbering above where they conflict)

| # | Requirement | Location |
|---|---|---|
| **N-1** | Reject a bulk-import row for a COMBO item whose price does not equal the sum of its non-deleted component prices. Return via the existing `{ LineNumber, Line, Error }` failure contract; other rows continue. | `FoodBeverage.cs` `SaveProductOnImport` |
| **N-2** | Trigger `RecalculateUnclosedEventProduct` when an item's **price** changes, not only when its tax group changes — at **both** call sites, so ordinary UI edits are covered as well as imports. | `FoodBeverage.cs:548`, `:1107` |
| **N-3** | Event product save must prorate a divergent combo and compute tax on the **prorated** amounts. Today `refactorProductAmount` skips proration entirely when `UnitListPrice == UnitPrice` and taxes raw component prices. | `EventProducts.cs:810-866`, called from `Save()` at `:669` |
| **N-4** | Event finalize save must use the same allocation rule and the same column basis as N-3. It already prorates correctly; the remaining defect is the `Sum(UnitPrice)` denominator vs `Price` prorated mismatch. | `FoodOrder.cs:7551-7578` |

#### De-scoped by this narrowing

| Dropped | Was |
|---|---|
| Extracting a shared allocation service/helper | Design question D1 / FR-1.4 structural convergence |
| Any change to the combo editor UI | Design question D6 |
| Investigating combo sales outside events (Register) | Design question D8 |
| Changing the allocation algorithm itself | Already settled at Q9 = A — keep existing behaviour |

`golfler_pos_2` and `sgs-cts-angular` are expected to need **no change** under this narrowed scope: POS has no proration arithmetic (E5) and the import failure contract already exists (A-2). They stay in scope for verification only.

#### Decision recorded without a further question round

`Price` vs `UnitPrice` (FR-1.5 / design question D3) is resolved as: **use `Price` consistently**, as both the proration denominator and the prorated value. Rationale — the existing code already prorates `Price`, so this preserves the observed 2.13 / 2.13 / 4.96 / 8.03 output exactly and changes only the denominator. Choosing `UnitPrice` would alter output wherever the two columns differ, which cannot be assessed without database access.
