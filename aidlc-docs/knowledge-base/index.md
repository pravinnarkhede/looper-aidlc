---
title: Knowledge Base Index
tags: [index]
source_features: [CCD-502, CRB-11774, CCD-1406]
last_updated: 2026-09-25
related_files: []
---
# Knowledge Base Index

This is the shared, cross-feature knowledge base for durable business rules, domain concepts, workflows, and key decisions. It is built and maintained by the `knowledge-base-builder` agent and merged into over time as features move through Inception and Construction — it is not a per-feature document.

## Business Logic

| File | Domain | Contributing Features |
|---|---|---|
| [business-logic/discounts.md](business-logic/discounts.md) | Discount rules and scheduling (data model, availability semantics, known defects) | CCD-502 |
| [business-logic/combo-pricing.md](business-logic/combo-pricing.md) | Combo inventory item pricing model — data model, legitimate discount semantics, discount allocation/proration rule, known code-health observations | CRB-11774 |
| [business-logic/membership.md](business-logic/membership.md) | Membership class assignment rules on `PosApi`'s shared `AddClassTypes` endpoint — effective/expiry overlap rule (verbatim message), payload-vs-database validation source, insert/update and duplicate-within-request conventions, plus confirmed verbatim validation rules for dues-blocked deletion, sub-member purchase eligibility, MCO one-membership-per-company, mandatory signup contact fields, membership Id uniqueness, and per-club class assignment limit. Also carries a code-health/regression-risk note on `AddClassTypes` as a large multi-concern method, and the revenue-path sensitivity that motivates keeping validation changes there narrowly scoped | CCD-1406 |

## Flows

| File | Flow | Contributing Features |
|---|---|---|
| [flows/discount-availability.md](flows/discount-availability.md) | How the Register (WPF POS) and CCOnline (Angular) each obtain and evaluate discount availability | CCD-502 |
| [flows/inventory-bulk-import.md](flows/inventory-bulk-import.md) | How PosApi's bulk inventory import endpoints write inventory, why that can silently diverge a combo's price from its components, and the state-based rejection rule that guards against it | CRB-11774 |
| [flows/customer-class-assignment.md](flows/customer-class-assignment.md) | How a membership class is assigned to a customer from POS/web clients through PosApi's shared `AddClassTypes` endpoint to the paired `GF_CustomerClassType` / `GF_MembershipRecurringBillingItem` rows. Includes the canonical replay-twice verification pattern for testing payload-vs-database duplicate-validation defects on this endpoint | CCD-1406 |

## Decisions

| File | Feature | Summary |
|---|---|---|
| [decisions/CRB-11774-balance-discrepancy.md](decisions/CRB-11774-balance-discrepancy.md) | CRB-11774 | Combo price/component-sum divergence is a legitimate discount, not corrupt data; bulk import rejection is state-based (accepted limitation: discounted combos can never be bulk-imported again); no retroactive correction of finalized events; detection delivered as one-off SQL, not a shipped report; Phase 1 import guard shipped (`golfler_asp_2` `b672fdd`), guard placement moved to top-of-branch for EF dirty-entity safety |
| [decisions/CCD-1406-duplicate-class-assignment.md](decisions/CCD-1406-duplicate-class-assignment.md) | CCD-1406 | Root-cause findings: CCD-1361 and CCD-1406 are the same request-scoped-validation defect at single-request vs. cross-request scope; stale-client-ID after save is a recurring POS ViewModel hazard. Approved fix scope: server-only fix in `AddClassTypes` (`golfler_asp_2` only); duplicate = same CustomerId+ClassTypeId+EffectiveDate on an active row; reject whole request via existing `Response` envelope; explicitly excludes data cleanup, a recurring report, the POS client stale-ID fix, and any DB unique constraint; accepted trade-off is a repeating client-side error for double-saves on stale screens; residual concurrent-race risk accepted (observed incident was sequential, 14s apart) |

## Glossary

| Term | Meaning |
|---|---|
| **Discount Schedule** (`GF_DiscountSchedule`) | Zero-or-more rows attached to a `GF_Discount` that restrict when it may apply, via a nullable date range, a time-of-day window, and a day-of-week mask. Rows are OR'd — a discount is available if any one row matches. |
| **Unscheduled discount** | A `GF_Discount` with no `GF_DiscountSchedule` rows — always available regardless of date/time/day. |
| **Club-local time** | The current date/time as observed at the club's own time zone, resolved server-side via `CommonFunctions.GetCurrentDateTimeOfClub(clubId)`. The authoritative clock for schedule evaluation — distinct from device-local time or server/UTC time. |
| **`GetDiscounts`** | Backend endpoint (`DiscountController`) returning all non-deleted discounts for a club, scalar fields only — does not include schedule data. Not schedule-aware. |
| **`GetCurrentDiscounts`** | Backend endpoint (`DiscountController`) returning only discounts currently available per club-local time and schedule rules — the schedule-correct endpoint. |
| **Register** | The point-of-sale order-entry screen where discounts are applied; exists as two separate client implementations — WPF POS (`golfler_pos_2`) and Angular CCOnline (`sgs-cts-angular`, `register.component.ts`) — which currently diverge in how (and whether) they fetch and evaluate discount schedules. |
| **COMBO item** | An inventory item (`GF_CourseFoodItemDetail.InventoryType == "COMBO"`) composed of multiple component items recorded in `GF_InventoryComboDetail`. See `business-logic/combo-pricing.md`. |
| **Combo discount** | The gap between a combo's headline price and the sum of its components' standalone prices, when the combo is priced lower. A legitimate, intentional, permanent pricing pattern — not corrupt data. |
| **Combo discount allocation / proration** | The rule for spreading a combo's discount across its components: proportional to component price, components ordered ascending by price, last component absorbs the rounding remainder so allocated amounts sum exactly to the combo price. `MidpointRounding.AwayFromZero` at 2 dp. |
| **State-based vs. delta-based validation** | Two strategies for rejecting an import row: state-based rejects based on the record's *current* condition regardless of what the import is trying to do; delta-based rejects only when the import is *attempting to change* a value. CRB-11774 chose state-based for combo price/component-sum divergence during bulk import. |
| **Dirty-tracked-entity leak hazard** | A hazard pattern in EF-tracked update flows: if a method assigns several fields onto a tracked entity before a validation check that can reject the row, a rejected row can leave "dirty" (unsaved but assigned-in-memory) field values on the tracked entity. Safe only if the entity instance is guaranteed to be discarded/re-created per operation; unsafe the moment that lifetime assumption changes (e.g. an entity gets hoisted out of a loop and reused). Mitigation: place validation/rejection checks before any field assignment on the tracked entity, not interspersed with them. Identified in `PosApi/Models/FoodBeverage.cs`'s `SaveProductOnImport` during CRB-11774 Phase 1 — see `flows/inventory-bulk-import.md`. |
| **`GF_CustomerClassType`** | The database table holding a customer's membership class assignments (`CustomerId`, `ClassTypeId`, status, effective/expiry dates). Written by `PosApi`'s `AddClassTypes` endpoint. |
| **`GF_MembershipRecurringBillingItem`** | The recurring billing line paired 1:1 with a `GF_CustomerClassType` insert — created together, so a duplicate class assignment also produces a duplicate billing item. |
| **`AddClassTypes` (`CustomerClassType/AddClassTypes`)** | Shared `PosApi` endpoint (`golfler_asp_2`) for assigning/updating a customer's membership classes. Reachable from the WPF POS app (`golfler_pos_2`), `sgs-cts-angular`, and `cc_membership_portal` — a validation gap here affects every calling client, not just one. |
| **Payload-sourced vs. database-sourced validation** | Two ways an endpoint can build the "existing records" set it validates a new submission against: from the client-supplied request payload only, or from the persisted database state. `AddClassTypes` (as of `release_5_8`) validates duplicate/overlapping class assignments from the payload only, which is blind to already-persisted rows the current payload doesn't happen to include — see `business-logic/membership.md`. |
| **Stale-client-ID hazard** | A POS client pattern where a screen caches server records in memory, does not reconcile server-assigned IDs back into that cache after a successful save, and does not reliably reload/close afterward — leaving a phantom `ID == null` entry that a second save re-submits as a new insert. See `decisions/CCD-1406-duplicate-class-assignment.md`. |
| **MCO (Management Company Organization)** | A grouping of clubs under a common management company. `AddClassTypes` enforces one membership per MCO — a customer already holding a membership at one club cannot also opt into membership at another club belonging to the same MCO. See `business-logic/membership.md`. |
| **Primary member / sub-member** | Membership role distinction on a customer's account. Only a new customer or an existing primary member may purchase membership classes via `AddClassTypes`; a sub-member is rejected. See `business-logic/membership.md`. |
