# Services — CRB-11774

**No new services. No new orchestration. No service-layer refactor.**

The narrowed scope (§11 A-3) is a defect correction inside existing model classes. `PosApi` organises logic in `Models/*.cs` classes invoked directly from controllers; this design keeps that arrangement untouched.

This document records the **existing** service arrangement the change operates within, and the two orchestration sequences that matter.

---

## 1. Existing services in scope

| Service class | File | Role in this change |
|---|---|---|
| `FoodBeverage` | `PosApi/Models/FoodBeverage.cs` | Inventory item persistence — both UI and import entry points. Owns C1 and C2. |
| `EventProducts` | `PosApi/Models/EventProducts.cs` | Event product lifecycle — save, delete, recalculate. Owns C3 and C4. |
| `FoodOrder` | `PosApi/Models/FoodOrder.cs` | Order creation, including event finalization. Owns C5. |

`FoodBeverage` already depends on `EventProducts` (it constructs one to call `RecalculateUnclosedEventProduct`). No new dependency edge is introduced by this design.

---

## 2. Orchestration — inventory price change

The sequence that is broken today and that **N-1** and **N-2** repair.

```mermaid
sequenceDiagram
    participant Op as Operator
    participant Ctl as ProductsController
    participant FB as FoodBeverage
    participant EP as EventProducts
    participant DB as Database

    Op->>Ctl: Import file (or UI save)
    Ctl->>FB: SaveProductOnImport / SaveProduct
    FB->>DB: Load existing item
    alt COMBO and price != component sum
        FB-->>Ctl: Status 0 + divergence message
        Ctl-->>Op: Failure row LineNumber Line Error
        Note over Ctl,Op: N-1 - row rejected, batch continues
    else price matches, or not a combo
        FB->>DB: Persist item
        alt taxGroup changed OR price changed
            FB->>EP: RecalculateUnclosedEventProduct(itemId)
            EP->>DB: Select event products on unclosed events
            EP->>DB: Re-cost each, combos prorated
            Note over EP,DB: N-2 - price now triggers this
        end
        FB-->>Ctl: Status 1
        Ctl-->>Op: Success row
    end
```

**Text alternative**

```
Operator -> ProductsController -> FoodBeverage.SaveProductOnImport
  IF InventoryType == COMBO AND price != sum(component Price)
      -> return Status 0 with divergence message        [N-1]
      -> controller appends { LineNumber, Line, Error } to Failure
      -> batch continues with the next row
  ELSE
      -> persist item
      -> IF taxGroupUpdated OR priceUpdated              [N-2 - price is new]
             -> EventProducts.RecalculateUnclosedEventProduct(itemId)
                 -> select event products on events where RevenuePosted == false
                 -> re-cost each; combo components prorated against combo price
      -> return Status 1
```

**What changes**: the `price != component sum` branch is new (N-1), and `priceUpdated` is new in the recalculation guard (N-2). Everything else already exists.

---

## 3. Orchestration — event lifecycle

Where a combo's money is computed, and which component owns each step.

```mermaid
flowchart TD
    A["Operator adds combo to event"] --> B["EventProducts.Save"]
    B --> C["refactorProductAmount<br/>C4 - N-3"]
    C --> D["Event product stored<br/>display amounts"]

    E["Inventory price changes"] --> F["RecalculateUnclosedEventProduct<br/>C3 - N-4"]
    F --> D

    D --> G["Operator finalizes event"]
    G --> H["FoodOrder.AddInventoryToOrderOnFinalPayment<br/>C5 - N-4"]
    H --> I["GF_OrderDetails rows<br/>one per combo component"]
    H --> J["GF_OrderLineItemTax rows"]
    I --> K["Applied Amount"]
    J --> K
```

**Text alternative**

```
Add combo to event   -> EventProducts.Save -> refactorProductAmount  [C4, N-3]
                                                    |
Inventory price change -> RecalculateUnclosedEventProduct [C3, N-4]  |
                                                    |                |
                                                    v                v
                                            stored event product amounts
                                                    |
                                        Finalize event
                                                    |
                        FoodOrder.AddInventoryToOrderOnFinalPayment   [C5, N-4]
                                                    |
                          GF_OrderDetails + GF_OrderLineItemTax -> Applied Amount
```

These are the three entry points the user named as "event product" and "finalize event item in save". All three must produce the same component amounts for the same combo — that is the whole of **N-3** and **N-4**.

---

## 4. Coordination requirements

| Concern | Resolution |
|---|---|
| **Transaction boundaries** | Unchanged. C1/C2 already `SaveChanges()` before invoking the re-coster; extending the guard does not alter that ordering. |
| **Recalculation volume** | `RecalculateUnclosedEventProduct` now fires on price changes, which are far more frequent than tax-group changes. It is scoped to `RevenuePosted == false` events only, so the working set is bounded by open events for one item. **Flagged for Looper research**: confirm the query performs acceptably during a large bulk import, where it would fire once per changed row. |
| **Import batch semantics** | Unchanged. Per-row `continue` on failure already exists (NFR-5). |
| **Idempotency** | Re-running an import that is fully rejected changes nothing. Re-running a successful import re-triggers recalculation, which is idempotent because it recomputes from current stored state rather than adjusting incrementally. |
| **Closed events** | Out of reach by design — the re-coster filters on `RevenuePosted == false`. Consistent with Q12 = A (no retroactive correction). |

---

## 5. The one performance question this design raises

N-2 changes recalculation from rare (tax-group edits) to routine (every price change, including every row of a bulk import that alters a price). The re-coster runs a database query plus per-event-product work.

This is the only non-trivial risk the narrowed scope introduces, and it is not a reason to avoid N-2 — without it, point 2 is not fixed at all. It is carried into Construction as a research task rather than resolved here, because measuring it needs a realistic import file and a populated database, neither of which is available during Inception.
