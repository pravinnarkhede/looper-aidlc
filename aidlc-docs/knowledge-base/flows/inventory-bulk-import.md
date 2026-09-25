---
title: Inventory Bulk Import Flow (Combo Handling)
tags: [inventory, bulk-import, combo-pricing, pos, CRB-11774]
source_features: [CRB-11774]
last_updated: 2026-09-25
related_files:
  - PosApi/Models/FoodBeverage.cs
  - PosApi/Controllers/InventoryManagement/ProductsController.cs
  - aidlc-docs/CRB-11774-balance-discrepancy/inception/requirements/requirements.md
  - RePIT-AIDLC-CRB-11774-E1/RePIT-AIDLC-CRB-11774-E1.md
---
# Inventory Bulk Import Flow (Combo Handling)

## Overview

Golfler's PosApi exposes two bulk inventory import endpoints that both write inventory through one shared save method. That shared method updates an item's selling price but never touches a COMBO item's component pricing, which is the mechanism by which bulk import can silently create (or widen) a divergence between a combo's headline price and its component sum. CRB-11774 established the domain model for that divergence (see `business-logic/combo-pricing.md`) and defined how import must react to it going forward.

## Steps

### 1. Two import endpoints share one write path

`PosApi/Controllers/InventoryManagement/ProductsController.cs` exposes:
- `Import`
- `ImportInventoryWithModifierV2`

Both endpoints route their actual writes through the same shared method, `SaveProductOnImport` (`PosApi/Models/FoodBeverage.cs`). There is no separate combo-aware code path for either endpoint — whatever `SaveProductOnImport` does (or doesn't do) applies to both.

### 2. The shared save path updates the parent item's price only

`SaveProductOnImport` updates the parent inventory item's (`GF_CourseFoodItemDetail`) selling price from the import file. It does **not** write to `GF_InventoryComboDetail` at all. For a COMBO item, this means an import row can change the combo's headline price while every component's standalone price in `GF_InventoryComboDetail` stays exactly as it was.

### 3. This is the mechanism, not the root business problem

Per the domain model in `business-logic/combo-pricing.md`, a combo price below its component sum is not inherently wrong — it can be an intentional discount. The risk this flow creates is specifically that import can move a combo's price **silently**, without the person running the import necessarily intending to create or change a discount at all — the divergence becomes an unintended side effect of an unrelated price update rather than a deliberate pricing decision made in the combo editor.

### 4. CRB-11774 decision — reject on divergence state, not on price delta

CRB-11774 evaluated two possible import-validation strategies and chose the stricter one:

- **Delta-based** (rejected as the final rule): block a row only if the *imported* price differs from the combo's *currently stored* price — i.e. only block actual attempted changes. Under this rule, a combo that is already a legitimate, intentional discount would round-trip cleanly through export/import.
- **State-based** (the rule actually adopted): reject any import row for a COMBO item whose price does not equal the sum of its non-deleted component prices, **regardless of whether the import file is trying to change that price or not**. This test looks at the combo's condition, not at what the file is attempting to do.

The state-based rule was adopted deliberately, with its consequence accepted in advance: because a legitimate combo discount is *permanently* in a divergent state by definition, a combo carrying an intentional discount can **never again be bulk-imported successfully** — not as a price change, not as an unmodified round-trip export/import, and not even when the import row only touches an unrelated field (description, SKU, barcode). Operators must exclude such rows from import files going forward; combo pricing remains fully editable through the combo editor UI, which this rule does not restrict.

### 5. Import behavior around the rejection

- Other rows in the same import file continue to import normally — a rejected combo row does not abort the batch.
- The rejection is surfaced in the import result payload, naming the combo, the attempted price, and the component sum, so the operator can act on it (remove the row, or fix the combo in the editor first).
- The rejection applies uniformly to both `Import` and `ImportInventoryWithModifierV2`, since both share `SaveProductOnImport`.

```mermaid
flowchart TD
    A[Import file row: COMBO item] --> B{SaveProductOnImport}
    B --> C[Sum non-deleted component prices<br/>from GF_InventoryComboDetail]
    C --> D{Combo price == component sum?}
    D -- Yes --> E[Row imports normally<br/>parent price updated]
    D -- No --> F[Row rejected<br/>error names combo, attempted price, component sum]
    F --> G[Other rows in file continue importing]
```

### 6. What this flow deliberately does not cover

- No retroactive correction of combos or events already affected by a price/component divergence created before this rule existed — already-finalized events are left as posted; individual data fixes are a support task, not an automated process.
- No shipped "combo price integrity" report or admin endpoint — detecting already-divergent combos for a given course is a one-off SQL query delivered per-request, not a product feature.

### 7. Implementation (shipped in `golfler_asp_2`, Phase 1 of CRB-11774)

The state-based guard described above is now implemented, in `SaveProductOnImport` (`PosApi/Models/FoodBeverage.cs`), commit `b672fdd` on branch `feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1`:

- Guard fires only when `courseProduct.InventoryType == "COMBO"` and the import row supplies a non-null `SellingPrice`.
- Loads the combo's non-deleted `GF_InventoryCombo` row for the item, then its non-deleted `GF_InventoryComboDetail` rows.
- A combo with **zero** non-deleted component rows skips the guard entirely (treated as a pre-existing data condition, not something import validation should block on) — it is not the same case as "component sum happens to equal price".
- Comparison is exact `decimal` equality between the incoming price and the unweighted component-price sum (`Sum(Price ?? 0)`, not multiplied by `Quantity`) — no tolerance.
- On mismatch, returns `Status = 0` **before any field on the tracked entity is assigned**, so a rejected row leaves the EF-tracked `courseProduct` completely untouched. This placement (top of the `else //updating` branch, not immediately before the price assignment as originally sketched) was a deliberate implementation choice: the update branch mutates an EF-tracked entity in place across ~15 field assignments, so rejecting after some of those had already run would leave the entity dirty even though nothing was saved. It is currently harmless only because the row's owning object is re-created fresh inside the controller's per-row loop — but placing the guard first removes the hazard regardless of that loop detail ever changing later. See the "dirty-tracked-entity leak" pattern in the index glossary.
- The rejection message is built with `ToString("0.00")`, not the `:C` currency formatter — `:C` renders a locale-dependent currency symbol, which is undesirable for a deterministic data-integrity message.
- The guard applies **only** to the bulk-import save path (`SaveProductOnImport`), not to the inventory editor's save path (`SaveProduct`). The combo editor remains the intended place to author a combo discount; import is not.
- Verified applying uniformly to both `ProductsController.Import` and `ProductsController.ImportInventoryWithModifierV2`, since both already route `Status = 0` responses into a per-row `Failure` entry and continue the batch — no controller change was needed.

## Open Questions

- The state-based-vs-delta-based tradeoff itself was a closed decision on CRB-11774 (see `decisions/CRB-11774-balance-discrepancy.md`), not an open item.
- **L1 demonstration outcome not recorded**: the RePIT's Phase 1 verification checklist required a human tester to demonstrate limitation L1 (export a deliberately discounted combo, re-import unmodified, confirm rejection with the correct guidance message) and record the outcome in the RePIT. The checklist item was marked complete, but no per-test observations were captured in the RePIT text — only a generic "confirmed complete" note. Flag for human review: confirm L1 was actually exercised as intended, not just checked off, before relying on this behavior being field-verified.
