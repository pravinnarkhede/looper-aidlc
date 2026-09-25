# Code Review — CCD-9 Fractional Quantity

| Field | Value |
|---|---|
| **Ticket** | [CCD-9](https://clubcaddie.atlassian.net/browse/CCD-9) — *Split Checks Option for Multiple Items* (Story, P2 - Urgent, F&B POS, **QA In Progress**) |
| **ASP branch** | `fractional_release_step28` @ `31f2f015` — *"fractional_release_step28 updated with master"*, 2026-09-11 |
| **POS branch** | `fractional_release_step6` @ `5b3b0b36` — *"only 2 decimal places for modifiers"*, **2026-09-15** |
| **Diff base** | ASP `1f69ca611` (merge-base vs `master`, 70 commits ahead) · POS `12598f3ad` (merge-base vs `master`, 17 ahead) |
| **Change surface** | ASP 103 files · POS 66 files |
| **Reviewer** | Claude Code (automated review), full re-audit of fractional-quantity handling |
| **Date** | 2026-09-18 |

> **Two notes on the branches themselves**
> 1. ASP `fractional_release_step28` may be **superseded** — Jira's newest comment (2026-09-17) says `fractional_release_step_27 created from fractional_release_step28`, and `fractional_release_step29` also exists on the remote. Reviewed step28 as requested.
> 2. POS `fractional_release_step6` has **moved since the 2026-09-11 comment** — its tip is now dated 2026-09-15.

---

## Verdict

The **plumbing work is genuinely good** — the `int → decimal` migration is coherent, deliberately designed, and closes **13 of the 18** action items from the June 2026 reviews. The `IsFractionalQuantityColumn` reflection helper plus five login-delivered feature flags is a clean way to keep POS input rules in step with the actual column types, and it is properly documented in code.

Three things stop this from being shippable against CCD-9's acceptance criteria:

1. **The migration is incomplete at the model layer.** `GolflerDataModel.edmx` was migrated to `decimal(18,2)`; the solution's **four other EF models were not**, and three of them are live. They still describe `GF_OrderDetails.Quantity` as `int` against a column that is now `DECIMAL(18,2)`.
2. **The spec asks for 3 decimal places; the implementation is 2 decimal places end-to-end**, deliberately and consistently. This is a product decision that is far cheaper to make now than after release.
3. **The CCD-9 feature itself is not present on these branches.** There is no "Split Items" UI, no multi-select split dialog, and no sum-to-1 validation anywhere in the POS. These branches deliver only the enabling infrastructure.

Point 3 is very likely intentional phasing (the branch names say `int_to_fractionalquantity`, and the 2026-06-25 module checklist reads like an infrastructure plan). It is flagged because the ticket sits in **QA In Progress** and its written acceptance criteria cannot pass on this code.

### Findings by severity

| Severity | Count |
|---|---|
| Critical | 3 |
| High | 7 |
| Medium | 5 |
| Low | 4 |

---

## What is correct

Verified working, and worth keeping:

- **`GF_OrderDetails.Quantity` is `DECIMAL(18,2)`** in the DB and in `GolflerDataModel.edmx` — SSDL *and* CSDL both updated, which is the part usually missed.
- **7 tables migrated** `INT → DECIMAL(18,2)`: `GF_OrderDetails`, `GF_AwardOrderDetails`, `GF_CourseFoodItemDetail`, `GF_InventoryAuditCount` (both `Counted` and `Quantity`), `GF_LoyaltyOrderDetails`, `GF_OrderDetailPreperation`, `GF_OrderRefundLineItem`, plus all 3 quantity columns on **both** `GF_PurchaseOrderItem` and `GF_PurchaseInvoiceItem`.
- **`CommonFunctions.IsFractionalQuantityColumn`** (`GolflerShared/Modules/CommonFunctions.cs:3936`) — resolves the column type off the mapped entity with a `ConcurrentDictionary` cache and no extra DB round trip. It also deliberately redirects to the `GolflerDataModel` entity because *"several projects carry stale look-alike copies"*. Good defensive design.
- **`QuantityInputRules`** (`golfler_pos_2/POSApp/POSApp/Common/QuantityInputRules.cs`) — one shared input gate covering both typing and paste, wired into all 7 quantity entry screens. Correctly handles the paste path, which `PreviewTextInput` misses.
- **Five separate feature flags** (`AllowFractionalQuantity`, `…PurchaseInvoiceQuantity`, `…PurchaseOrderQuantity`, `…ItemStock`, `…AuditCount`) rather than one global switch — allows staged rollout per area.
- **Loyalty modifier scaling fix** (`CommonFunctions.cs:2638`) — correctly identifies that `UnitPrice` is per-unit while `Amount` is quantity-extended, and scales modifiers accordingly. The code comment quantifies the bug it fixes. This was a real defect.

---

## Critical

### [C1] Four sibling EF models still map quantity as `int` against `DECIMAL(18,2)` columns

`GolflerDataModel.edmx` was migrated. The solution's other four EDMX models were not:

| Project | EDMX | Live? | `GF_OrderDetails.Quantity` | `GF_CourseFoodItemDetail.Quantity` |
|---|---|---|---|---|
| **PosApi** | `PosApi/Models/PosApi.edmx` | **Yes** — staff POS API | `int` | `int` |
| **GolferWebAPI** | `GolferWebAPI/Models/GolferWebApi.edmx` | **Yes** — customer/mobile API | `int` | `int` |
| **Golfler** | `Golfler/Models/GolflerDB.edmx` | **Yes** — admin portal | `int` | `int` |
| CourseWebApi | `CourseWebApi/Models/CourseWebApi.edmx` | Deprecated | `int` | `int` |
| *GolflerDataModel* | *`GolflerDataModel.edmx`* | *Yes* | *`decimal(18,2)` ✅* | *`decimal(18,2)` ✅* |

These are not inert DTOs. Each project has its own `GolflerEntities` context (`PosApi.Context.cs:122`, `GolferWebApi.Context.cs:38`, `GolflerDB.Context.cs:38`), all compiled (`<Compile Include>` + `<EntityDeploy>` in each `.csproj`), and instantiated **151 / 110 / 207** times respectively. Because the `DbSet<T>` type comes from the context class rather than a `using`, every access through these contexts binds to the `int`-mapped entity.

**24 confirmed live (non-commented) call sites.** The most consequential:

| File:line | Path | Operation |
|---|---|---|
| `GolferWebAPI/Models/Order.cs:382` | Customer order creation | **write** — `_db.GF_OrderDetails.Add(objItems)` with `Quantity = item.Quantity` |
| `PosApi/Models/Kitchen.cs:423` | **KDS** `MarkReady` | read, then copies into `GF_OrderDetailsPreparation.Quantity` (also `int`) |
| `PosApi/Models/Return.cs:919`, `:934` | **Refund** amount calculation | read/join on `GF_OrderDetails` |
| `PosApi/Models/FoodOrder.cs:14954` | Refund original-line lookup | read |
| `PosApi/Models/ApplicationEmails.cs:600` | Order confirmation email | read |
| `PosApi/Models/Menu.cs:452` | Menu item stock | **write** — `db.GF_CourseFoodItemDetail.Add(...)` |
| `Golfler/Models/MenuItem.cs:1098`, `:1152` | Admin portal item stock | **write** |

**Failure scenario (write, confirmed by inspection):** `GolferWebAPI/Models/Order.cs:368` constructs `new GF_OrderDetails` — unqualified, so `GolferWebAPI.Models.GF_OrderDetails`, whose `Quantity` is `Nullable<int>`. A customer places an on-demand order for a 0.5-quantity line; `Quantity = item.Quantity` cannot represent it, and the row persists with a truncated or zero quantity while `Amount` is computed from the true value. The order total and the line quantity then disagree.

**Read path — needs one runtime check.** The store model declares the column `int` while the physical column is `DECIMAL(18,2)`. EF6 materializes that column into an `Int32` property. In EF6 this normally surfaces as a materialization cast failure rather than silent truncation, which would make these paths throw on *any* row, not just fractional ones. I could not confirm which of the two happens without executing against a migrated database — **please verify empirically** by calling one endpoint that goes through `PosApi/Models/Kitchen.cs:423` or `PosApi/Models/Return.cs:919` against a migrated DB. Either outcome is a blocker; the difference only changes how loudly it fails.

**Fix:** update the SSDL *and* CSDL for `GF_OrderDetails.Quantity` and `GF_CourseFoodItemDetail.Quantity` in `PosApi.edmx`, `GolferWebApi.edmx` and `GolflerDB.edmx`, and regenerate the designer classes. Note `PosApi.edmx` is **UTF-16 encoded** while the other EDMX files are UTF-8 — preserve that or tooling will produce a spurious whole-file diff. Decide separately whether `CourseWebApi` (deprecated) is migrated or excluded from deployment.

> This also subsumes the still-open June item "`PosApi/Models/GF_CourseFoodItemDetail.cs:36` `Quantity`: `int?` → `decimal?`" — the `.cs` file is generated from `PosApi.edmx`, so the EDMX is the real fix site.

---

### [C2] Spec requires 3 decimal places; the implementation is 2, end-to-end

CCD-9's spec is explicit: *"need to display 3 decimal places ---- the **addition of the Split Item(s) HAS to always equal 1**"*, with a worked example of `0.333`.

The implementation is consistently **2** decimal places, by deliberate decision:

- Every quantity column in the schema is `DECIMAL(18,2)`. A scan of `GolflerDB/dbo/Tables/` found **zero** columns with scale 3.
- `QuantityInputRules.cs:17` — `private const int DecimalPlaces = 2;` with the comment *"Every quantity column is DECIMAL(18,2), so two places is the most that can be stored."*
- The POS branch tip commit is literally *"only 2 decimal places for modifiers"*.

**Failure scenario:** a user splits a $60 activity booking three ways as the spec's example describes. They cannot type `0.333` — the third decimal is rejected at the keystroke by the `Fractional` regex. They must instead enter `0.34 / 0.33 / 0.33`. That still sums to 1 and still allocates $60.00 exactly, so money is not lost — but the displayed quantities do not match the spec or the customer-facing video, and the three shares are visibly unequal.

This is a **product decision, not a defect** — the 2-decimal design is internally coherent. It is Critical because of cost asymmetry: changing it later means another migration across 7+ tables plus every EDMX, whereas deciding now is cheap. Get an explicit ruling from Michael Rawlins / Dan Taylor on whether 2 decimal places is acceptable, and if so, amend the ticket so QA does not test against the 3-decimal spec.

---

### [C3] The CCD-9 feature itself is absent from these branches

The spec's core deliverables are a **"Split Items" button**, a **multi-select split dialog**, removal/rename of Save/Cancel to **"Pull Tabs"**, and the invariant that **split parts sum to 1**.

Searches across `golfler_pos_2/POSApp` (`*.cs` and `*.xaml`) found:

- `SplitItem` / `SplitCheck` / `SplitTab` / `"Split Items"` — **0 hits**
- sum-to-1 or split-total validation — **0 hits**
- "Pull Tabs" — present, but as the **pre-existing** tab-reopen feature (`ReopenOrdersPopupView.xaml:313`, `OrderViewModel.cs:4101`), not the renamed Register button

Nothing generates a set of fractional shares, and nothing enforces that they total 1. A user can independently set two lines to `0.5` and `0.9`; no code objects.

Almost certainly intentional phasing — but the ticket is in **QA In Progress**, so either the remaining scope needs its own ticket, or CCD-9 should move back to In Progress. Worth confirming which, since CCD-9 carries 9 client labels (Arcis, Brown_Golf, CultusLakeGolfClub, lakeside, redwater, southernbunker …).

---

## High

### [H1] `RefundsHandler.cs` — both June-flagged truncations are still present

Flagged as HIGH on 2026-06-11 and **not fixed**:

```csharp
GolflerShared/Modules/RefundsHandler.cs:746    Players = Convert.ToInt32(orderDetail.Quantity ?? -1),
GolflerShared/Modules/RefundsHandler.cs:2076   Quantity = Convert.ToInt32(item.Quantity ?? 1)
```

**Failure scenario:** refunding a `0.5`-quantity line calls `Convert.ToInt32(0.5m)` → `0` (banker's rounding to even). The refund is computed against quantity 0. Line 746 writes into a `Players` count, so a split tee booking refund also loses its player count.

### [H2] `RefundController.cs` — six more of the same truncation

```
PosApi/Controllers/OrderRefund/RefundController.cs:636    Players   = Convert.ToInt32(orderDetail.Quantity ?? -1)
PosApi/Controllers/OrderRefund/RefundController.cs:2613   Players   = Convert.ToInt32(orderDetail.Quantity ?? -1)
PosApi/Controllers/OrderRefund/RefundController.cs:4228   Quantity  = Convert.ToInt32(item.Quantity ?? 1)
PosApi/Controllers/OrderRefund/RefundController.cs:5524   Players   = Convert.ToInt32(orderDetail.Quantity ?? -1)
PosApi/Controllers/OrderRefund/RefundController.cs:9174   Players   = Convert.ToInt32(orderDetail.Quantity ?? -1)
PosApi/Controllers/OrderRefund/RefundController.cs:10609  Quantity  = Convert.ToInt32(item.Quantity ?? 1)
```

Refund was listed as **Pending** on the 2026-06-25 checklist and is still the weakest area. `RefundController.cs` is the single largest logic change on this branch (56 added / 37 removed) yet these remain.

### [H3] Loyalty `Math.Floor` → `Math.Ceiling` changes points for *every* order, not just fractional ones

```csharp
// CommonFunctions.cs:2564 and :2672
- loyaltyPoint = (long)Math.Floor(amount / conversionAmount);
+ loyaltyPoint = (long)Math.Ceiling(amount / conversionAmount);
```

Both changes are **unconditional** — not gated on `AllowFractionalQuantity` or on the line having a fractional quantity.

**Failure scenario:** a club with a $10-per-point rate, customer spends $25 on a normal whole-quantity order. Before: `Floor(2.5)` = **2** points. After: `Ceiling(2.5)` = **3** points. Every customer at every club earns more points on most orders, retroactively changing loyalty economics — a business-rule change with global blast radius riding inside a fractional-quantity branch.

The intent is visible and reasonable (`Math.Ceiling` keeps a fractional line from earning 0, and the `:2618` change comments it well). But the fix is broader than the problem. Either gate the rounding change on the line actually being fractional, or get explicit product sign-off that all clubs' loyalty accrual is intentionally changing.

### [H4] KDS: `GF_OrderDetailsPreparation.Quantity` is still `INT` — and there are two near-identically-named tables

The migration updated **`GF_OrderDetailPreperation`** (`DECIMAL(18,2)` ✅). It did **not** update **`GF_OrderDetailsPreparation`** — note *Details* vs *Detail* and *Preparation* vs *Preperation*:

| Table | DB type | EF (`GolflerDataModel.edmx`) |
|---|---|---|
| `GF_OrderDetailPreperation` | `DECIMAL(18,2)` ✅ | `Decimal(18,2)` ✅ |
| `GF_OrderDetailsPreparation` | `INT` ❌ | `Int32` ❌ |

`PosApi/Models/Kitchen.cs:431` copies `orderDetails.Quantity` straight into `GF_OrderDetailsPreparation.Quantity`, and further truncations sit at `Kitchen.cs:188`, `:364` (`Quantity = (int)orderDetails.Quantity`), `PosApi/Models/Order.cs:4970` (`int diff = (int)((od.Quantity ?? 0) - prepared)`), and `GolflerDataModel/Models/OrderDetailsPreperationsDocket.cs:211`, `:388`, `:470`.

**Failure scenario:** a `1.5`-quantity item is sent to the kitchen. The prep record stores `1`. `Order.cs:4970` then computes `(int)(1.5 - 1)` = `0`, so the remaining half-unit is never queued and the ticket looks complete while half the order is unmade. KDS was listed **Pending** in June and still is.

Confirm which of the two tables is live before changing either — the name collision is itself a hazard.

### [H5] Reports: one `UnitsSold` truncation survived, plus two `Int64` quantity sums

The June review listed ~22 `Convert.ToInt32` wrappers on `UnitsSold` in `Reports.cs`. Nearly all are fixed — **one remains**:

```csharp
PosApi/Models/Reports.cs:21607   UnitsSold = Convert.ToInt32(x.Sum(z => z.orderDetails.Quantity)),
```

And two dashboard aggregations truncate via `Int64`:

```csharp
PosApi/Models/Reports.cs:386   Value = ….Sum(orderDetail => Convert.ToInt64(orderDetail.Quantity)),
PosApi/Models/Reports.cs:392   long totalMenuItemsSold = ….Sum(orderDetail => Convert.ToInt64(orderDetail.Quantity));
```

`Convert.ToInt64` is applied **per line before summing**, so 10 lines of `0.5` report as `0` sold, not `5`.

### [H6] Combos still integer-only at three layers

| Layer | Location | Type |
|---|---|---|
| DB | `GolflerDB/dbo/Tables/GF_InventoryComboDetail.sql:5` | `INT` |
| EF | `GolflerDataModel.edmx` → `GF_InventoryComboDetail.Quantity` | `Int32` |
| POS | `POSApp.Data/DataModels/MenuItem.cs:822` (`class ComboDetail`) | `int` |

`ComboOrderDetail.Quantity` (line 858) *was* migrated to `decimal`, so the two combo models now disagree. This is the same area as the Jira bug from 2026-07-17 — *"Input string '1.00' is not a valid integer. Path 'Record.ItemsOrdered[0].ComboOrderDetails[0].Quantity'"*. That symptom was patched; the underlying integer combo model was not.

### [H7] Refund modifier quantity rounds to zero on a half-quantity line

```csharp
POSApp/POSApp/ViewModels/RefundOrderPopupViewModel.cs:2906
Quantity = (int)Math.Round(option.Quantity * itemQuantity),
```

Every sibling field in the same initialiser is scaled as `decimal` — `UnitListPrice * itemQuantity`, `Amount * itemQuantity`, `ServiceCharge * itemQuantity`. Only `Quantity` is forced to `int`.

**Failure scenario:** refunding a `0.5`-quantity item that carries one modifier. `(int)Math.Round(1 × 0.5)` = `(int)Math.Round(0.5)` = **0** (`MidpointRounding.ToEven`). The refund record claims 0 modifiers while charging a non-zero modifier `Amount` — quantity and money disagree on the same row.

---

## Medium

### [M1] The wire contract sends `Quantity` as a polymorphic `object`

Introduced in at least 8 places, e.g.:

```csharp
POSApp/POSApp/ViewModels/OrderViewModel.cs:16269
Quantity = menuItem.ItemQuantity % 1 == 0 ? (object)(int)menuItem.ItemQuantity : (object)menuItem.ItemQuantity,
```
Also `OrderViewModel.cs:16314`, `:18069`, `:18355`, `OnDemandViewModel.cs:1747`, `RefundOrderPopupViewModel.cs:2003`, `:2007`, `AddPurchaseOrderViewModel.cs:1500-1502`, `AddInventoryItemPopupViewModel.cs:2835`, `EditInventoryItemPopupViewModel.cs:2382`.

This serialises `Quantity` as a JSON **integer** when the value is whole and a **decimal** otherwise — a backward-compatibility device so older servers keep working. It works, but it makes the field's JSON type value-dependent, which is exactly the shape of the `'1.00' is not a valid integer` bug already seen on this ticket. Any strict consumer that binds `Quantity` to `int` will work on whole quantities and fail on fractional ones — the worst failure distribution, since testing with whole numbers passes.

Prefer versioning the endpoint or negotiating via the existing `AllowFractionalQuantity` flag over type-punning the payload. If it must stay, document it on the DTO and add a contract test that round-trips both shapes.

### [M2] `OrderRefundLineItem.Quantity` fixed in one model set, still `int?` in the other

```
POSApp/POSApp.Data/DataModels/Sales/OrderDetail.cs:290     Nullable<decimal> Quantity   ✅
POSApp/POSApp.Data/DataModels/LsSales/OrderDetailLs.cs:145 Nullable<int>     Quantity   ❌
```

The `LsSales` set is not dead — `OrderDetailLs` is referenced 5 times outside its own folder, `OrderLineItemLs` 3 times, `OrderDetailMenuItemLs` 2. Sibling `LsSales` models are also still integer: `MenuItemLs.cs:16`, `OrderDetailMenuItemLs.cs:16`, `OrderLineItemLs.cs:16`.

### [M3] `PurchaseOrders.cs:352` — `TotalQuantity` still `Nullable<long>`

The June item on POS purchase models is otherwise done (12 of 13 fields now `decimal`). This one was missed, while `PurchaseOrders.cs:204` — the same property name on a sibling class — was migrated.

### [M4] Seven `(int)y.Quantity` projections remain in DTO mapping

```
PosApi/Models/FoodOrder.cs:10882                              Quantity = (int)y.Quantity
GolferWebAPI/Models/OrderDetails.cs:53                        Quantity = (int)y.Quantity
GolflerDataModel/Models/Order.cs:473                          Quantity = (int)y.Quantity
Golfler/Models/Order.cs:492                                   Quantity = (long)y.Quantity
GolflerDataModel/Models/OrderDetailsPreperationsDocket.cs:211 Quantity = (int)y.Quantity
GolflerDataModel/Models/OrderDetailsPreperationsDocket.cs:388 Quantity = (int)y.Quantity
GolflerDataModel/Models/OrderDetailsPreperationsDocket.cs:470 Quantity = (int)y.Quantity
```

The `OrderMenuItemDetail.Quantity` **property** was correctly changed to `decimal` in both `Order.cs` files, but these projection sites still cast on assignment, so the widened property never receives a fractional value.

### [M5] `PosApi/Models/FoodBeverage.cs:1281` — `Quantity = Convert.ToInt32(menuItem.Quantity)`

F&B item mapping, which is precisely CCD-9's component. Same truncation class as H1/H2.

---

## Low

- **[L1] `POSApp.Data/DataModels/MenuItem.cs:30`** — `class MenuItem` still has `public int ItemQuantity`, while `class OrderDetails` (line 493) has `decimal ItemQuantity`. Most `.ItemQuantity` call sites resolve to the `OrderDetails` one; `OrderViewModel.cs:2687` (`menuItemObj.ItemQuantity`) should be checked to confirm which type it binds. Flagged as Low because I did not confirm it is on a fractional path.
- **[L2] Label-print quantity truncation** — `AddInventoryItemPopupViewModel.cs:4421`, `:4459` and `EditInventoryItemPopupViewModel.cs:2966`, `:3009` read `Convert.ToInt32(itemProduct.Quantity)` to decide how many labels to print. Printing 0 labels for a 0.5 stock item is cosmetic, not financial. The June recommendation to use `decimal.TryParse` was not adopted, though the input path is now guarded by `QuantityInputRules` instead, which is arguably better.
- **[L3] Minimum Spend — unverified, not shown broken.** The spec requires fractional sales to count toward Minimum Spend Requirements. Minimum spend appears to be computed from monetary amounts rather than quantities (the only quantity-based minimum-spend code found, `PosApi/Models/Inventory.cs:3762-3774` and `:6476`, is commented out), so fractional quantities should flow through correctly via `Amount`. No defect found — but no test covers it either. Listed so QA explicitly exercises it.
- **[L4] No automated test coverage.** `PosApiUnitTest` remains empty. A change that rewrites the quantity type across 7 tables, 5 EF models and ~170 files has no regression test. At minimum, add contract tests for the M1 polymorphic payload and a rounding test for the H3 loyalty change.

---

## June 2026 action items — scorecard

**13 of 18 closed.**

| # | Item | Status |
|---|---|---|
| 1 | `CreateOrderRequestBody` Quantity → `decimal` | ✅ Fixed (`:148`, `:222`) |
| 2 | Remove ~22 `Convert.ToInt32` on `UnitsSold` in `Reports.cs` | ⚠️ Partial — 1 remains (`:21607`) → **H5** |
| 3 | `SalesTaxDetail.cs:491` truncation | ✅ Fixed — no `Convert.ToInt32` left in file |
| 4 | `OrderMenuItemDetail.Quantity` → `decimal` (both `Order.cs`) | ⚠️ Property fixed; 7 cast sites remain → **M4** |
| 5 | `RefundsHandler.cs:746` & `:2075` | ❌ **Not fixed** → **H1** |
| 6 | `Return.cs:1612` | ✅ Fixed |
| 7 | POS refund `(int)` casts in `RefundOrderPopupViewModel.cs` | ⚠️ Old sites fixed; `:2906` remains → **H7** |
| 8 | `SalesViewModel` `menuItemsCount` accumulator | ✅ Fixed — now `decimal` (`:1184`) |
| 9 | `GF_AwardOrderDetails.Quantity` DB column | ✅ Fixed — `DECIMAL(18,2)` |
| 10 | `PosApi/Models/GF_CourseFoodItemDetail.cs:36` → `decimal?` | ❌ **Not fixed** → rolled into **C1** |
| 11 | `GF_PurchaseOrderItem` all 3 qty columns | ✅ Fixed — DB + EF |
| 12 | `GF_PurchaseInvoiceItem.PurchaseQuantity` | ✅ Fixed — DB + EF |
| 13 | 8 casts in `InventoryAuditCountController.cs` (incl. reconcile write `:229`) | ✅ Fixed — 0 remain |
| 14 | 3 casts in `ProductsController.cs` | ✅ Fixed |
| 15 | `InventoryModels.cs` export `Quantity`/`Adjustment` → `decimal?` | ⚠️ Partial — 3 `int?` remain (`:32`, `:125`, `:326`) |
| 16 | `InventoryAuditFoodBeverage.cs` `BaseProduct` + `ProductList` | ✅ Fixed — `decimal?` (`:527`, `:561`) |
| 17 | POS `GF_InventoryAuditCount.Counted`/`Quantity` → `decimal?` | ✅ Fixed |
| 18 | POS `PurchaseQuantity` `long`/`int` → `decimal` | ⚠️ 12 of 13 fixed; `PurchaseOrders.cs:352` remains → **M3** |

---

## 2026-06-25 module checklist — status on these branches

| Module | June status | Now |
|---|---|---|
| Refund | Pending | ❌ Still the weakest area — **H1**, **H2**, **H7** |
| KDS | Pending | ❌ Still integer — **H4** |
| OnDemand | Pending | ⚠️ `GolferWebAPI` path blocked by **C1** |
| Event | Pending | ❌ `GF_EventProducts`, `GF_EventRegistrations` still `INT` (may be by design — events sell whole tickets) |
| Loyalty gain/redeem | Pending | ⚠️ Reworked, but with global blast radius — **H3** |
| Minimum spend | Pending | ⚠️ No defect found; unverified — **L3** |
| Inventory / Receive / Audit / PO | Done | ✅ Confirmed done |
| Combos | — | ❌ Integer at 3 layers — **H6** |
| Record changelog, membership invoice | Pending | Not assessed this pass |

---

## Recommended order of work

1. **Decide C2 (2 vs 3 decimal places)** before anything else — it determines whether the schema is final.
2. **Fix C1** — the three live EDMX models. Everything downstream is unreliable until the store model matches the column. Run the runtime check on the read path first to learn whether these paths currently throw.
3. **Confirm C3's scope split** — move the Split Items UI to its own ticket, or return CCD-9 to In Progress.
4. **Close H1/H2/H7** — refund is a money path and has the most residual truncation.
5. **Gate or sign off H3** — a global loyalty accrual change should not ship implicitly.
6. **Fix H4** (KDS) and **H6** (combos) — and resolve the `GF_OrderDetailPreperation` / `GF_OrderDetailsPreparation` naming collision while in there.
7. Mop up H5, M1–M5.
8. Add the tests in L4 before the next round, so the next review is a diff and not another full re-audit.

---

## Method and limits

- **Reviewed:** full working tree at both branch tips, plus the feature diff against each merge-base (ASP `1f69ca611`, POS `12598f3ad`).
- **Technique:** DB schema scan of `GolflerDB/dbo/Tables/`; EDMX SSDL/CSDL parse across all 5 models with per-encoding handling (`PosApi.edmx` is UTF-16 — an initial scan silently missed it); scope-aware binding analysis to attribute each `db.GF_*` access to the correct `DbContext`; pattern sweep for `Convert.ToInt32`/`Convert.ToInt64`/`(int)`/`(long)` against quantity expressions; targeted re-verification of all 18 June action items.
- **Not done:** no compile or build was run; no execution against a database. **C1's read-path behaviour is the one finding that needs a runtime check** — its write-path half is confirmed by inspection.
- **False-positive filtering:** the `Convert.ToInt64(Math.Ceiling(... * Quantity))` sites in `FoodOrder.cs` (`:3290`, `:3303`, `:5948`, `:5957`, `:6553`, `:6562`) are **correct by design** — loyalty points are integral and the ceiling is deliberate. Punch-card and event-registration integer quantities are likely correct by design and are not reported as defects.
