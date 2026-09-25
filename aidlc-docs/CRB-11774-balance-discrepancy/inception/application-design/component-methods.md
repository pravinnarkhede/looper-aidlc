# Component Methods — CRB-11774

Method-level contracts for the four changes. Detailed implementation is deferred to the Looper RePIT; this fixes signatures, inputs, outputs and observable behaviour.

**No public signature changes anywhere in this design.** Every change is internal behaviour or an added guard.

---

## C1 — `SaveProductOnImport`

```
Response SaveProductOnImport(Product menuItemRequestBody, string[] additionalBarcodes = null)
```

| | |
|---|---|
| **Input** | `menuItemRequestBody.SellingPrice`, `.InventoryType`, plus the existing item identity fields |
| **Output** | Existing `Response { Status, Message, Record }`. `Status = 0` + `Message` is already rendered by both controllers as a `Failure` row. |
| **Signature change** | None |

### Added guard — N-1

| Step | Behaviour |
|---|---|
| 1 | Resolve the existing `GF_CourseFoodItemDetail`. If `InventoryType != "COMBO"`, skip this guard entirely. |
| 2 | Load non-deleted `GF_InventoryComboDetail` rows for the item's combo. If there are none, skip the guard — a combo with no components is a pre-existing data condition, not this ticket's concern. |
| 3 | `componentSum = Σ(component.Price ?? 0)` — **unweighted by `Quantity`**, matching the existing proration code and the ticket's own arithmetic (2.25 + 2.25 + 5.25 + 8.50 = 18.25). |
| 4 | If `incomingPrice != componentSum` (exact `decimal` comparison, no tolerance — NFR-1), return `Status = 0` and persist nothing for this row. |
| 5 | Otherwise continue with the existing save. |

**Message text (FR-2.4)** — must name the combo, both amounts, and the remedy:

```
Combo "{itemName}": price {incomingPrice:C} does not match the sum of its
component items ({componentSum:C}). Combo pricing cannot be changed by import.
Remove this row from the file, or correct the combo in Inventory > Combo Setup.
```

> **Behavioural note for test design**: because the test is on *state* not delta (Q11 = B), a combo that is already divergent fails this guard on **every** import, even one that does not touch its price. That is limitation **L1**, decided deliberately. AC-5b requires it to be demonstrated.

### Extended trigger — N-2

Currently:

```
if (taxGroupUpdated) { eventProduct.RecalculateUnclosedEventProduct(courseProduct.ID); }
```

Required:

```
if (taxGroupUpdated || priceUpdated) { eventProduct.RecalculateUnclosedEventProduct(courseProduct.ID); }
```

`priceUpdated` is a new local flag set where the selling price is assigned, mirroring exactly how `taxGroupUpdated` is set today (`:1077`). Compared on the **stored** value before assignment, so an unchanged price does not trigger needless recalculation.

---

## C2 — `SaveProduct`

```
Response SaveProduct(Product menuItemRequestBody)
```

| | |
|---|---|
| **Signature change** | None |
| **Change** | N-2 only — identical `priceUpdated` flag and identical guard extension at `:548`, mirroring `taxGroupUpdated` as set at `:503`. |
| **Not changed** | No N-1 divergence guard. The editor is the intended authoring path for a combo discount (FR-2.3). |

---

## C3 — `RecalculateUnclosedEventProduct`

```
void RecalculateUnclosedEventProduct(long courseFoodItmDetailId)
```

| | |
|---|---|
| **Signature change** | None |
| **Selection logic** | Unchanged. Already selects event products on unclosed events (`RevenuePosted == false`) where the product **is** the changed item or **contains** it as a combo component. |
| **Change** | N-4 column basis only, within its combo block (`:1437-1458`). |

### N-4 column correction (applies identically to C5)

| | Today | Required |
|---|---|---|
| Denominator | `comboItemDetails.Sum(s => s.UnitPrice ?? 0)` | `comboItemDetails.Sum(s => s.Price ?? 0)` |
| Change trigger | `eventProduct.UnitPrice != comboItemDetails.Sum(s => s.UnitPrice)` | `eventProduct.UnitPrice != comboItemDetails.Sum(s => s.Price)` |
| Value prorated | `comboDetail.Price` | `comboDetail.Price` — **unchanged** |

**Decision**: `Price` wins. It is already what gets prorated, so this preserves the observed 2.13 / 2.13 / 4.96 / 8.03 output exactly and changes only the denominator. Choosing `UnitPrice` would alter output wherever the two columns differ, and that cannot be assessed without database access (Q6 = C). Recorded in `requirements.md` §11 A-3.

**Where the two columns already agree, this change is a no-op** — which is the expected case and is what makes it safe (NFR-2).

---

## C4 — `refactorProductAmount`

```
EventProductsClass refactorProductAmount(EventProductsClass product, bool isTaxExempt, bool itemTaxExempt)
```

| | |
|---|---|
| **Signature change** | None |
| **Change** | N-3 — always prorate; tax on prorated amounts. |

### Required behaviour

| Step | Today | Required |
|---|---|---|
| 1 | Load combo components as `ComboInventoryDetail { Price, TaxGroup }`, ordered ascending by `Price` | Unchanged |
| 2 | **Only if `UnitListPrice != UnitPrice`**, prorate the difference across components | **Always** compute the divergence as `product.UnitPrice − Σ(component.Price)` and prorate it |
| 3 | Tax loop iterates `item.Price` — raw when step 2 was skipped | Tax loop iterates the **prorated** `item.Price` in all cases |
| 4 | `product.Total = (UnitPrice × Quantity) + TaxAmount` | Unchanged |

**The substantive change is the basis of step 2.** Today it measures `UnitPrice` against `UnitListPrice` — two fields on the *event product* — which says nothing about whether the combo's components sum to its price. It must measure against the component sum, exactly as C3 and C5 already do. Once it does, the `UnitListPrice == UnitPrice` skip disappears naturally, because the correct condition is "does the component sum differ from the combo price".

**`DiscountAmount`**: currently set to `adjustableAmount * -1` when negative. With the corrected basis, the combo discount becomes visible on every divergent combo rather than only when list and selling price differ. **This is a deliberate behaviour change and needs confirmation during Looper research** that surfacing it does not double-count against an existing event-level discount.

---

## C5 — `AddInventoryToOrderOnFinalPayment` (combo block)

```
void AddInventoryToOrderOnFinalPayment(long eventId, long orderId, ref decimal orderSubtotal,
    ref decimal orderTaxAmount, ref decimal outingCheckinTotal, ref decimal serviceChargeAmount,
    DateTime checkindate, ref string orderTaxExempt)
```

| | |
|---|---|
| **Signature change** | None |
| **Change** | N-4 column correction only — identical to C3. |
| **Not changed** | Proration, tax basis (already the prorated `comboOrderDetail.UnitPrice`), `GF_OrderLineItemTax` row creation, service charge handling, rounding mode. |

---

## Traceability

| Requirement | Method(s) | Acceptance criterion |
|---|---|---|
| N-1 — reject divergent combo import rows | C1 | AC-4, AC-5, AC-5b |
| N-2 — recalculate unclosed events on price change | C1, C2 → C3 | New — see `application-design.md` §5 |
| N-3 — event product save prorates and taxes correctly | C4 | AC-1, AC-2, AC-8 |
| N-4 — one column basis across event paths | C3, C5 | AC-3, AC-6 |
| NFR-1 exactness / NFR-4 rounding determinism | C3, C4, C5 | AC-1, AC-6 |
| NFR-2 no regression | all | AC-6 |
