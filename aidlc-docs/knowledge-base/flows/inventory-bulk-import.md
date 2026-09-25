---
title: Inventory Bulk Import Flow (Combo Handling)
tags: [inventory, bulk-import, combo-pricing, pos, CRB-11774]
source_features: [CRB-11774]
last_updated: 2026-09-21
related_files:
  - PosApi/Models/FoodBeverage.cs
  - PosApi/Controllers/InventoryManagement/ProductsController.cs
  - aidlc-docs/CRB-11774-balance-discrepancy/inception/requirements/requirements.md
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

## Open Questions

None recorded here for this flow — the state-based-vs-delta-based tradeoff was a closed decision on CRB-11774 (see `decisions/CRB-11774-balance-discrepancy.md`), not an open item.
