---
title: Combo Inventory Item Pricing Model
tags: [combo-pricing, inventory, events, pos, CRB-11774]
source_features: [CRB-11774]
last_updated: 2026-09-25
related_files:
  - PosApi/Models/EventProducts.cs
  - PosApi/Models/FoodBeverage.cs
  - PosApi/Controllers/InventoryManagement/ProductsController.cs
  - aidlc-docs/CRB-11774-balance-discrepancy/inception/requirements/requirements.md
---
# Combo Inventory Item Pricing Model

## Overview

A COMBO is an inventory item (`GF_CourseFoodItemDetail.InventoryType == "COMBO"`) made up of several component items recorded in `GF_InventoryComboDetail`. The combo's own headline price is allowed to be lower than the sum of its components' individual prices — that gap is a deliberate, permanent combo discount, not a data-integrity defect. This domain model was made explicit as part of CRB-11774 (previously implicit/undocumented) and should be treated as the canonical understanding of combo pricing across all Club Caddie surfaces (PosApi, POS terminal, CCOnline).

## Rules

### Combo data model

- `GF_CourseFoodItemDetail` — the parent inventory item; `InventoryType == "COMBO"` marks it as a combo.
- `GF_InventoryComboDetail` — one row per component of a combo. Relevant columns:
  - `Price` — the component's standalone selling price.
  - `UnitPrice` — a second price-like column on the same row; as of `golfler_asp_2` @ `release_5_8` code in `EventProducts.cs` reads `Price` and `UnitPrice` from this table in ways that don't always agree with each other (see "Known code-health observation" below). Treat any future change to combo money logic as needing to pick one column and use it consistently, not assume `Price` and `UnitPrice` are interchangeable.
  - `Quantity` — quantity of that component within one unit of the combo.
  - `IsDeleted` — soft-delete flag; deleted component rows must be excluded when summing a combo's component total.

### Combo price may legitimately diverge from the component sum (deliberate discount)

**This is the core domain decision, not an assumption.** A combo priced below the sum of its components (e.g. sell $18.25 worth of individual food items as a $17.25 combo) is an intentional discount pattern, permanently valid, and not something the system should "correct" by rewriting master data. Components keep their own standalone prices in `GF_InventoryComboDetail`; only the combo's own headline price reflects the discount. Any code or process that treats this divergence as corrupt data and tries to force equality is working against the domain model, not fixing it.

**Enforcement at the import boundary**: as of CRB-11774 Phase 1, bulk inventory import now rejects any COMBO row whose price does not equal its current component sum, regardless of whether the import is trying to change that price — see `flows/inventory-bulk-import.md` for the full rule and implementation. This closes off import as a channel for creating *new* divergences; it does not change the domain rule above that an existing divergence can be a legitimate, intentional discount.

### Combo discount allocation (proration) rule

When a combo is priced below its component sum, the discount must be prorated across the components — not applied as a flat reduction to one component or left unallocated. The established rule (confirmed in code, adopted as the single rule to apply everywhere per CRB-11774):

- Order the components **ascending by price**.
- Prorate the combo's discount **proportionally to each component's price** (i.e. each component absorbs a share of the discount proportional to how much of the component-sum total it represents).
- The **last** component (in ascending-price order) absorbs whatever rounding remainder is left over, so that the allocated component amounts sum **exactly** to the combo price — zero residual cents, by construction.
- Rounding is `MidpointRounding.AwayFromZero` at 2 decimal places.
- Tax, service charge, and gratuity on a combo line should be computed on the **prorated** component amounts, not on the components' raw standalone prices — otherwise tax is computed on a different (higher) basis than the line total actually charged.

**Worked example** (the case that surfaced this rule): combo priced 17.25, four components priced 2.25 / 2.25 / 5.25 / 8.50 (component sum 18.25). Proration allocates: 2.25 → 2.13, 2.25 → 2.13, 5.25 → 4.96, 8.50 → 8.03. Sum of allocated amounts: 2.13 + 2.13 + 4.96 + 8.03 = 17.25 exactly.

Implemented (as of `golfler_asp_2` @ `release_5_8`) at `PosApi/Models/EventProducts.cs:1437-1458` (event-finalize combo proration path).

### Known code-health observation — two divergent combo money paths

`EventProducts.cs` contains **two structurally different** code paths that both compute combo money, and they do not currently agree:

- `refactorProductAmount` at `EventProducts.cs:810-866`.
- The event-finalize proration path at `EventProducts.cs:1437-1458` (the one implementing the allocation rule above).

Any future change to combo pricing logic in this file should check both paths, not just the one being modified, since a fix applied to only one will leave the other producing different component amounts/tax for the same combo.

### Known code-health observation — column-basis mix in the proration denominator

At `EventProducts.cs:1442-1453`, the event-finalize proration uses `Sum(UnitPrice)` across component rows as the **denominator** for the proportional split, but the **value actually being prorated** is `comboDetail.Price`. This only produces correct results while `Price` and `UnitPrice` agree on every component row of a given combo; if they ever diverge, the proration silently uses an inconsistent basis. Not confirmed to have caused an actual observed dollar error — recorded as a code-health risk, not a proven defect.

## Open Questions

- **Unverified hypothesis (CRB-11774, not confirmed against a database)**: a residual $2.50 discrepancy observed on one specific finalized event (internally referenced as event #12518, "Eagle Box Lunch" combo) is hypothesized to originate in `refactorProductAmount` (`EventProducts.cs:810-866`), which skips its adjustment block when `UnitListPrice == UnitPrice` but still computes tax by looping raw (un-prorated) component prices — taxing on the higher component-sum basis while the line total uses the lower combo price. This was adopted as a design basis for CRB-11774's fix **without database access to confirm it**; it should be treated as a hypothesis, not an established fact, until validated against real data. Do not cite the $2.50-via-`refactorProductAmount` claim as confirmed in future work without checking whether it was subsequently validated.
