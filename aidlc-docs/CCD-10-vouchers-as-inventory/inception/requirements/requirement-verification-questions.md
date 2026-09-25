# CCD-10 — Requirements Clarification Questions

**Feature**: Vouchers as Inventory
**Jira**: [CCD-10](https://clubcaddie.atlassian.net/browse/CCD-10)

Please answer each question by filling in the letter choice after the `[Answer]:` tag. If none of the options match, choose the last option (Other) and describe your preference. Let me know when you're done.

---

## Background (from codebase research — for your context, not a question)

- **Inventory Type** today is a plain string (`INVENTORY`, `SERV`, `COMBO`) hardcoded in both admin UIs. The server-side enum (`FoodBeverage.cs`) already anticipates more values (`PART`, `COMPTAX`, `OTHC`) not yet exposed in either UI — adding `VOUCHER` follows a precedented pattern.
- **"Rack Rate as Inventory"** is an existing, shipped mechanism this feature's design now mirrors: `GF_RACKRate.CourseFoodItemId` (nullable FK) links a Rack Rate to an Inventory item, set either by linking an existing item or auto-creating one (`RACKRateController.cs:551-587`, via `FoodBeverage.SaveProduct`). A per-course setting (`RackRateAsInventory`) controls whether linkage is *mandatory*, not which path is taken. A delete guard in `FoodBeverage.DeleteProduct` blocks archiving a linked item.
- **`GF_ClubVoucherType`** (today's "Gift Voucher Type"/"Credit Book" catalog, distinguished by its `VoucherType` column) has both an Angular screen (`club-voucher-type.component.ts`) and a WPF screen (`ClubVoucherTypeSettingsView.xaml`), both structured as an inline-edit grid with per-row action popups (Expiration Strategy, Department, Voucher Amount) — a new "Inventory Item" popup fits this existing convention.

## Decisions recorded (from your direction — not questions, stated here for traceability)

- **D1 — Voucher ↔ Combo**: no relation. Voucher-type inventory items are not combo-eligible; no bridge exists today between combo pricing and voucher issuance, and none will be built.
- **D2 — Mapping mechanism mirrors Rack Rate as Inventory**: new nullable FK `GF_ClubVoucherType.CourseFoodItemId` → `GF_CourseFoodItemDetail.Id` (mirrors `GF_RACKRate.CourseFoodItemId` exactly — FK lives on the Club Voucher Type record, not on the Inventory item). One `GF_ClubVoucherType` row ↔ at most one Inventory item.
- **D3 — Where each piece happens**: the Voucher-type Inventory item is created normally via **Inventory Center** (plain Name field, `InventoryType = VOUCHER`, no Name-field-replaced-by-dropdown UX). The **mapping/link** to a specific `GF_ClubVoucherType` row is done from the **Club Voucher Type section** (new "Inventory Item" action popup, mirroring the existing Expiration Strategy/Department/Voucher Amount popups), offering link-existing or create-new — same as Rack Rate's picker pattern.
- **D4 — Not in scope**: Rack/Class Rate Management screens are NOT modified to accept Voucher-type items — that was a misreading of the ticket's literal wording; only the link/create-inventory-item *mechanism* is reused, applied to Club Voucher Type instead.

---

## Question 1 — Mandatory-linkage setting

Rack Rate as Inventory has a per-course setting (`RackRateAsInventory`) making inventory linkage mandatory. Should Club Voucher Type get an equivalent setting?

A) Yes — add an equivalent per-course/per-club setting (e.g. "Voucher As Inventory") that can make the Inventory-item link mandatory for Club Voucher Types

B) No — linkage is always optional; a `GF_ClubVoucherType` row can exist with or without a linked Inventory item, no setting needed

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question 2 — Is a Voucher SubType still needed?

The ticket originally asked for a SubType ("Gift Voucher" / "Credit Book") on the Inventory item. But `GF_ClubVoucherType.VoucherType` already distinguishes "Gift Card" vs "Credit books" on the linked record. Does the Inventory item itself still need its own SubType, or does it just inherit the distinction from whichever `GF_ClubVoucherType` it's linked to?

A) No separate SubType needed — the Inventory item is just `InventoryType = VOUCHER`; Gift Card vs. Credit Book distinction comes entirely from the linked `GF_ClubVoucherType.VoucherType`

B) Keep a SubType on the Inventory item too (e.g. `GIFT VOUCHER` / `CREDIT BOOK`), set to match the linked type, for filtering/reporting convenience independent of the link

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question 3 — Point-of-sale / online-sale behavior when a Voucher-type item is sold

When a VOUCHER-type inventory item is sold (POS register or On Demand online), what should happen?

A) Selling it should actually issue/deposit into the linked voucher or holding account — i.e., create/update a `GF_CreditVoucher` record tied to the linked `GF_ClubVoucherType` (via the new `CourseFoodItemId` link), same as today's existing Gift Voucher / Credit Book sale flows

B) This ticket is scoped to the Inventory Center + Club Voucher Type linking UI only — actual sale/issuance logic is a separate/future ticket

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question 4 — Platform scope for the UI changes

Both Inventory Center and Club Voucher Type management have live Angular (`sgs-cts-angular`) and WPF (`golfler_pos_2`) implementations today. Which should be in scope for this feature?

A) Both — Angular admin UI and WPF POS admin UI

B) Angular only (web admin) — WPF UI deferred to a follow-up

C) WPF only (POS admin) — Angular UI deferred to a follow-up

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question 5 — On Demand preset amounts

The ticket's "sell preset gift card amounts on the website" ask appears to already be covered by the existing `GF_ClubVoucherType`-level `GF_VoucherTypePredeterminedAmountsForOnlineSale` mechanism. With the new link in place, how should a linked Voucher inventory item's On Demand sale get its amount(s)?

A) Reuse existing — On Demand sale of a linked Voucher inventory item uses the preset amounts already configured on its linked `GF_ClubVoucherType` (no new amount config on the Inventory item)

B) New — the Inventory item needs its own preset-amount/price configuration, separate from the existing Club Voucher Type mechanism

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question 6 — Existing items / migration

Is this purely forward-looking, or does existing data need migration?

A) Forward-looking only — no migration of existing inventory items or existing `GF_ClubVoucherType` rows needed; admins link/create going forward as needed

B) Migration needed — some existing Club Voucher Types should get an auto-created/linked Inventory item as part of rollout

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question: Construction Methodology

Should Looper be used for the Construction phase of this feature?

A) Yes — use Looper's RePIT process (Research→Plan→Implement→Test): structured research, living plan document, automatic git branching and commits per unit. Recommended for production features touching multiple repos.

B) No — use AIDLC's native Code Generation: plan + generate code directly, no separate harness. Suitable for smaller features or when direct code generation is preferred.

[Answer]: 

---

## Question: Security Extensions

Should security extension rules be enforced for this project?

A) Yes — enforce all SECURITY rules as blocking constraints (recommended for production-grade applications)

B) No — skip all SECURITY rules (suitable for PoCs, prototypes, and experimental projects)

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question: Property-Based Testing Extension

Should property-based testing (PBT) rules be enforced for this project?

A) Yes — enforce all PBT rules as blocking constraints (recommended for projects with business logic, data transformations, serialization, or stateful components)

B) Partial — enforce PBT rules only for pure functions and serialization round-trips (suitable for projects with limited algorithmic complexity)

C) No — skip all PBT rules (suitable for simple CRUD applications, UI-only projects, or thin integration layers with no significant business logic)

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question: Resiliency Extensions

Should the resiliency baseline be applied to this project?

**What this extension is.** Enabling it applies a set of **directional, design-time best practices** for building resilient systems, derived from the **AWS Well-Architected Framework (Reliability Pillar)** and resilience-review guidance.

**What this extension is NOT.** Enabling it does **not** make your workload production-ready, nor does it certify or guarantee any availability, RTO, or RPO target.

A) Yes — apply the resiliency baseline as directional best practices and design-time guidance (recommended for business-critical workloads)

B) No — skip the resiliency baseline (suitable for PoCs, prototypes, and experimental projects where rapid iteration matters more than reliability)

X) Other (please describe after [Answer]: tag below)

[Answer]: 
