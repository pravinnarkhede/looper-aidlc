# Components — CRB-11774

**Scope**: narrowed to the user's two points (see `requirements.md` §11 A-3).
**Repo**: `golfler_asp_2` only. No new components, no new projects, no new classes.

This design changes **four existing locations** in two existing files. Everything else is unchanged.

---

## C1 — Inventory Import Writer

| | |
|---|---|
| **Location** | `PosApi/Models/FoodBeverage.cs` → `SaveProductOnImport` (`:724`) |
| **Existing responsibility** | Create or update a `GF_CourseFoodItemDetail` from one parsed import row. Shared by both import endpoints. |
| **Change** | Add a combo divergence guard (**N-1**) and extend the recalculation trigger (**N-2**). |
| **Interface** | Unchanged — `Response SaveProductOnImport(Product menuItemRequestBody, string[] additionalBarcodes = null)` |

**New behaviour**

1. Before persisting a price for an item whose `InventoryType == "COMBO"`, compare the incoming price against the sum of the combo's non-deleted component `Price` values. On mismatch, return `Status = 0` with an actionable message and persist nothing for that row.
2. After a successful save, trigger recalculation when the **price** changed, not only when the tax group changed.

**Why the guard lives here rather than in the controllers**: both `ProductsController.Import` (`:240`) and `ProductsController.ImportInventoryWithModifierV2` (`:674`) call this one method, and both already translate a `Status = 0` response into a `{ LineNumber, Line, Error }` entry on the `Failure` list. One change satisfies FR-2.2 and reuses the whole existing error path.

---

## C2 — Inventory UI Writer

| | |
|---|---|
| **Location** | `PosApi/Models/FoodBeverage.cs` → `SaveProduct` (`:179`) |
| **Existing responsibility** | Create or update a `GF_CourseFoodItemDetail` from the combo/inventory editor. |
| **Change** | Extend the recalculation trigger (**N-2**) only. **No divergence guard here** — the editor is the intended place to author a combo discount (Q3 = B, FR-2.3). |
| **Interface** | Unchanged |

Included because the `taxGroupUpdated` gate is identical here (`:548`). Fixing only the import path would leave ordinary price edits still failing to re-cost unclosed events — the same bug by a different door.

---

## C3 — Event Product Re-coster

| | |
|---|---|
| **Location** | `PosApi/Models/EventProducts.cs` → `RecalculateUnclosedEventProduct` (`:1385`) |
| **Existing responsibility** | Re-cost every event product on unclosed events (`RevenuePosted == false`) for a changed inventory item, including combos and items *contained in* combos. |
| **Change** | **None to this method.** It already does the right thing. |

This component is the reason the fix is small: the machinery for point 2 already exists and already handles combos correctly. The defect is entirely in **when it is called** (C1, C2), not in what it does.

Its combo block at `:1437-1458` carries the `Sum(UnitPrice)` vs `Price` basis mismatch, corrected under **N-4** for consistency with C5.

---

## C4 — Event Product Amount Refactorer

| | |
|---|---|
| **Location** | `PosApi/Models/EventProducts.cs` → `refactorProductAmount` (`:810-866`), called from `Save()` (`:669`) |
| **Existing responsibility** | Compute display amounts — discount, tax, total — when a product is saved onto an event. |
| **Change** | **N-3.** Always prorate a divergent combo, and compute tax on the prorated component amounts. |
| **Interface** | Unchanged — `EventProductsClass refactorProductAmount(EventProductsClass product, bool isTaxExempt, bool itemTaxExempt)` |

**The defect**: the proration block is gated on `product.UnitListPrice != product.UnitPrice`. When the two are equal — the normal case for a combo whose list price *is* its selling price — the block is skipped entirely, yet the tax loop below it still iterates the raw component `Price` values. The result is tax computed on an 18.25 basis while `product.Total` uses `UnitPrice * Quantity` at 17.25.

This is the only one of the three combo money paths with this shape, and it is the target of hypothesis **A1** — which remains unverified (no database access).

---

## C5 — Event Finalize Order Writer

| | |
|---|---|
| **Location** | `PosApi/Models/FoodOrder.cs` → `AddInventoryToOrderOnFinalPayment` (`:7472`), combo block at `:7551-7578` |
| **Existing responsibility** | On event finalization, write `GF_OrderDetails` and `GF_OrderLineItemTax` rows — one per combo component — and accumulate order totals. |
| **Change** | **N-4.** Column-basis correction only. Its proration and its tax basis are already correct. |
| **Interface** | Unchanged |

This is the code that produced the reported 2.13 / 2.13 / 4.96 / 8.03. It is a near-verbatim copy of C3's combo block and carries the same denominator/value column mismatch.

---

## Components explicitly NOT changing

| Component | Why |
|---|---|
| `GF_InventoryComboDetail`, `GF_InventoryCombo` (EF entities) | Generated from a template; no schema change (NFR-3). The column decision is made in consumers. |
| `ProductsController.Import` / `ImportInventoryWithModifierV2` | The `{ Success, Failure }` contract and per-row `continue` already exist (A-2). |
| `setup-combo` editor (`sgs-cts-angular`) | Divergence is legitimate and this is where it is authored (Q3 = B). De-scoped at A-3. |
| `golfler_pos_2` | No local proration arithmetic (E5). Verification only. |
| The allocation algorithm itself | Settled at Q9 = A — keep existing behaviour, including last-component remainder absorption and `MidpointRounding.AwayFromZero`. |
| Any shared allocation service/helper | De-scoped at A-3. The three call sites keep their own loops. |

---

## Known consequence of not extracting a shared helper

C3, C4 and C5 remain three separate implementations of one rule. This design corrects them to agree, but nothing structurally prevents them drifting apart again — which is how the current defect arose. Recorded here as an accepted consequence of the narrowed scope, not as a recommendation to widen it.
