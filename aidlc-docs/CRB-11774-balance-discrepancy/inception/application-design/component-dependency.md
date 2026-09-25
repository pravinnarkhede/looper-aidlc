# Component Dependencies — CRB-11774

---

## 1. Dependency matrix

Rows call columns. `E` = existing dependency, unchanged. `—` = none. No new edges are introduced by this design.

| ↓ calls → | C1 `SaveProductOnImport` | C2 `SaveProduct` | C3 `RecalculateUnclosed…` | C4 `refactorProductAmount` | C5 `AddInventoryToOrder…` | EF entities |
|---|---|---|---|---|---|---|
| **`ProductsController`** | E | — | — | — | — | — |
| **C1 `SaveProductOnImport`** | — | — | **E** (guard extended) | — | — | E |
| **C2 `SaveProduct`** | — | — | **E** (guard extended) | — | — | E |
| **C3 `RecalculateUnclosed…`** | — | — | — | — | — | E |
| **C4 `refactorProductAmount`** | — | — | — | — | — | E |
| **`EventProducts.Save`** | — | — | — | E | — | E |
| **C5 `AddInventoryToOrder…`** | — | — | — | — | — | E |

**The only edges this ticket touches** are C1→C3 and C2→C3, and only their *guard condition* — the calls themselves already exist.

---

## 2. Component relationship diagram

```mermaid
flowchart LR
    subgraph IMPORT["Import path"]
        PC["ProductsController<br/>Import / ImportInventoryWithModifierV2"]
        C1["C1 SaveProductOnImport<br/>N-1 guard, N-2 trigger"]
    end

    subgraph UI["Editor path"]
        C2["C2 SaveProduct<br/>N-2 trigger"]
    end

    subgraph EVENT["Event money paths"]
        C3["C3 RecalculateUnclosedEventProduct<br/>N-4 column basis"]
        C4["C4 refactorProductAmount<br/>N-3 prorate and tax"]
        C5["C5 AddInventoryToOrderOnFinalPayment<br/>N-4 column basis"]
    end

    DB[("GF_CourseFoodItemDetail<br/>GF_InventoryComboDetail<br/>GF_EventProducts<br/>GF_OrderDetails")]

    PC --> C1
    C1 -->|price or taxgroup changed| C3
    C2 -->|price or taxgroup changed| C3
    C1 --> DB
    C2 --> DB
    C3 --> DB
    C4 --> DB
    C5 --> DB

    style C1 fill:#FFA726,stroke:#E65100,stroke-width:2px,color:#000
    style C2 fill:#FFA726,stroke:#E65100,stroke-width:2px,color:#000
    style C3 fill:#FFF59D,stroke:#F57F17,stroke-width:2px,color:#000
    style C4 fill:#EF5350,stroke:#B71C1C,stroke-width:2px,color:#fff
    style C5 fill:#FFF59D,stroke:#F57F17,stroke-width:2px,color:#000
    style PC fill:#BDBDBD,stroke:#424242,stroke-width:2px,color:#000
    style DB fill:#BBDEFB,stroke:#0D47A1,stroke-width:2px,color:#000
```

Red = the defective path (C4). Orange = new guard/trigger logic. Yellow = column-basis correction only. Grey = unchanged.

**Text alternative**

```
ProductsController --> C1 SaveProductOnImport   [N-1 guard, N-2 trigger]
                            |
                            +--(price OR taxgroup changed)--> C3 RecalculateUnclosedEventProduct  [N-4]
C2 SaveProduct  ------------+                                           |
                                                                        v
EventProducts.Save --> C4 refactorProductAmount  [N-3 - the defect]   event product amounts
                                                                        |
                                                              Finalize event
                                                                        v
                        C5 AddInventoryToOrderOnFinalPayment  [N-4] --> GF_OrderDetails
```

---

## 3. Communication patterns

| Edge | Pattern | Synchronous? | Failure behaviour |
|---|---|---|---|
| `ProductsController` → C1 | Direct method call, per import row | Yes | `Status = 0` becomes a `Failure` row; the batch continues |
| C1 / C2 → C3 | Direct method call after `SaveChanges()` | Yes | C3 swallows exceptions internally (`try/catch`) — **flagged below** |
| C3 / C4 / C5 → EF | Entity Framework over `GolflerDataModelEntities` | Yes | Standard EF exception propagation |

> **Observation for Construction, not a requirement**: `RecalculateUnclosedEventProduct` wraps its whole body in `try { } catch` . Under N-2 it will fire far more often, so a silent failure there would mean event products quietly stay stale — the exact symptom this ticket is fixing. Whether that catch should log is a Looper research question; changing it is not in the narrowed scope.

---

## 4. Data flow — the combo money path

```
GF_CourseFoodItemDetail (InventoryType = COMBO)
    SellingPrice .......................... 17.25   <- what import changes
        |
        +-- GF_InventoryCombo
                |
                +-- GF_InventoryComboDetail (non-deleted, ordered by Price asc)
                        Price      2.25  2.25  5.25  8.50   sum = 18.25
                        UnitPrice  (second column - NOT used after N-4)
                                |
                                v
                    allocation: divergence = 17.25 - 18.25 = -1.00
                    proportional by Price, last row absorbs remainder
                                |
                                v
                        2.13  2.13  4.96  8.03    sum = 17.25 exactly
                                |
              +-----------------+------------------+
              v                 v                  v
         C4 display        C3 re-cost         C5 finalize write
         tax on these      tax on these       GF_OrderDetails.UnitPrice
         [N-3 fixes]       [already ok]       GF_OrderLineItemTax
                                                      |
                                                      v
                                              Applied Amount
```

**The invariant** (NFR-1): the allocated amounts must sum to `combo price × quantity` exactly, at all three consumers, with zero residual.

---

## 5. Coupling assessment

| Concern | Assessment |
|---|---|
| **New coupling** | None. No new edges, no new classes, no new project references. |
| **Existing coupling exploited** | C1/C2 → C3 already exists, which is why point 2 costs one boolean rather than new plumbing. |
| **Logic duplication** | **Unresolved by choice.** C3, C4 and C5 each carry their own copy of the allocation rule. This design makes them agree; it does not make them *stay* agreeing. De-scoped at A-3 — recorded, not recommended against. |
| **Cross-repo coupling** | None exercised. `sgs-cts-angular` consumes the unchanged `{ Success, Failure }` contract; `golfler_pos_2` consumes unchanged server-computed amounts. |

---

## 6. Change isolation

| Property | Assessment |
|---|---|
| **Files touched** | 3 — `FoodBeverage.cs`, `EventProducts.cs`, `FoodOrder.cs` |
| **Repos touched** | 1 — `golfler_asp_2` |
| **Public contracts changed** | None |
| **Schema changes** | None |
| **Data migrations** | None |
| **Rollback** | Straight revert. No forward-only state is created. |

Well inside the Looper "stop if uncertain" thresholds (300 lines / 5 files). The one caution that applies regardless: this is money arithmetic, so AC-8 still gates sign-off.
