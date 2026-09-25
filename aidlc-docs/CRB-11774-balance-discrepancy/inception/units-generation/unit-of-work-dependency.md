# Unit Dependencies — CRB-11774

---

## 1. Dependency matrix

| Unit | Hard depends on | Soft / ordering only | Blocks |
|---|---|---|---|
| **U1** | — | — | — |
| **U2** | — | Shares `FoodBeverage.cs` with U1 — merge ordering only, not a functional dependency | — |
| **U3** | — | — | — |

**There are no hard dependencies between the three units.** Each corrects a distinct defect and can be built, tested and reverted on its own. The ordering below is about risk and merge mechanics, not about one unit needing another.

---

## 2. Dependency graph

```mermaid
flowchart LR
    U1["U1 - Import rejection<br/>FoodBeverage.cs<br/>Low risk"]
    U2["U2 - Recalc on price change<br/>FoodBeverage.cs<br/>Low risk"]
    U3["U3 - Combo money correction<br/>EventProducts.cs, FoodOrder.cs<br/>Medium risk"]
    G{{"AC-8 gate<br/>hypothesis A1 validated"}}
    I1["Increment 1 - releasable"]
    I2["Increment 2"]

    U1 -->|same file, merge order| U2
    U1 --> I1
    U2 --> I1
    G --> U3
    U3 --> I2

    style U1 fill:#4CAF50,stroke:#1B5E20,stroke-width:2px,color:#fff
    style U2 fill:#4CAF50,stroke:#1B5E20,stroke-width:2px,color:#fff
    style U3 fill:#FFA726,stroke:#E65100,stroke-width:2px,color:#000
    style G fill:#EF5350,stroke:#B71C1C,stroke-width:2px,color:#fff
    style I1 fill:#BBDEFB,stroke:#0D47A1,stroke-width:2px,color:#000
    style I2 fill:#BBDEFB,stroke:#0D47A1,stroke-width:2px,color:#000
```

**Text alternative**

```
U1 (import rejection) ---- same file, merge order ----> U2 (recalc trigger)
     |                                                        |
     +---------------------> Increment 1 <--------------------+
                             (releasable, nothing gates it)

AC-8 gate (hypothesis A1 validated) --> U3 (combo money) --> Increment 2

No hard dependencies. Ordering is risk and merge mechanics only.
```

---

## 3. Build and test ordering

| Order | Unit | RePIT phase | Branch base | Why this position |
|---|---|---|---|---|
| 1 | **U1** | Phase 1 | `release_5_8` | Lowest risk, self-contained, no gate |
| 2 | **U2** | Phase 2 | Phase 1 branch | Same file as U1 — sequencing avoids a merge conflict in `SaveProductOnImport`, where U1 adds a guard and U2 adds a trigger |
| 3 | **U3** | Phase 3 | Phase 2 branch | Gated by AC-8; different files, so it could physically run earlier, but it should not ship until the hypothesis holds |

Looper chains each phase off the previous phase's branch, which matches this ordering naturally.

### The one real coupling

U1 and U2 both edit `SaveProductOnImport`. U1 adds a guard near the top; U2 adds a `priceUpdated` flag and extends the recalculation condition near the bottom (`:1107`). Different regions of the same method — a conflict is unlikely but sequencing removes the question entirely.

---

## 4. Shared resources

| Resource | Used by | Contention |
|---|---|---|
| `PosApi/Models/FoodBeverage.cs` | U1, U2 | Same method, different regions — resolved by sequencing |
| `PosApi/Models/EventProducts.cs` | U3 only | None |
| `PosApi/Models/FoodOrder.cs` | U3 only | None |
| `RecalculateUnclosedEventProduct` | U2 calls it; U3 modifies its combo block | **Cross-unit interaction — see below** |

### U2 ↔ U3 interaction (worth knowing, not a blocker)

U2 makes `RecalculateUnclosedEventProduct` run far more often. U3 changes the column basis inside that method's combo block.

If **U2 ships first** (Increment 1, as planned), re-costing starts firing on price changes while still using the `Sum(UnitPrice)` denominator. That is the **current** behaviour, unchanged — and it is correct wherever the two columns agree, which is the expected case. So Increment 1 is safe on its own.

If the columns *do* differ somewhere, U2 alone would propagate the existing basis inconsistency to more event products than before. This is the single reason to check, during U2, whether `Price` and `UnitPrice` ever actually differ in real data — which is also what would settle design question D3 empirically.

> **Action for U2**: before merging, run the detection SQL's column-comparison clause to confirm whether any combo has `Price != UnitPrice`. If none do, Increment 1 is unambiguously safe. If some do, raise it before shipping U2 ahead of U3.

---

## 5. Rollback

| Unit | Rollback | Forward-only state created? |
|---|---|---|
| U1 | Straight revert | No |
| U2 | Straight revert | **Partially** — event products already re-costed stay re-costed. That is a *correction*, not damage, and matches what a tax-group change would have done. |
| U3 | Straight revert | No |

No schema changes, no data migrations, no ordering constraint on reverts.

---

## 6. Parallelisation

Not recommended, despite the absence of hard dependencies:

- U1 and U2 share a file and a method.
- U3 is gated by AC-8, and that gate is a human/QA activity, not a code dependency — starting U3 early would produce work that cannot be signed off.
- Total scope is 3 files; the coordination cost of parallelising exceeds the saving.

**Recommended**: strictly sequential, U1 → U2 → (AC-8 gate) → U3.
