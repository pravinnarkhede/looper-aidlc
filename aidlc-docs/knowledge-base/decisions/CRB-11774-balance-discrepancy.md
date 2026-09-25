---
title: Decisions — CRB-11774 (Event Balance Discrepancy from Combo Price / Component-Sum Divergence)
tags: [combo-pricing, inventory, events, CRB-11774]
source_features: [CRB-11774]
last_updated: 2026-09-25
related_files:
  - aidlc-docs/CRB-11774-balance-discrepancy/inception/requirements/requirements.md
  - aidlc-docs/CRB-11774-balance-discrepancy/inception/requirements/requirement-verification-questions.md
  - aidlc-docs/CRB-11774-balance-discrepancy/inception/requirements/requirement-verification-followup-questions.md
  - PosApi/Models/EventProducts.cs
  - PosApi/Models/FoodBeverage.cs
  - RePIT-AIDLC-CRB-11774-E1/RePIT-AIDLC-CRB-11774-E1.md
---
# Decisions — CRB-11774

## Overview

CRB-11774 started as a reported $2.50 balance discrepancy on a single finalized event, traced to a combo item whose price was lower than its component sum. Investigating it required settling a domain-modeling question (is this divergence ever legitimate?) that has consequences beyond this one ticket. This file records the decisions and their rationale; the resulting durable domain knowledge itself lives in `business-logic/combo-pricing.md` and `flows/inventory-bulk-import.md`.

## Rules

### Decision — combo divergence is a legitimate discount, not corrupt data

**Decision**: A combo priced below the sum of its components is treated as an intentional, permanent discount. Components retain their standalone prices; the gap is prorated at sale/finalize time, not eliminated by forcing the combo price and component sum to match.

**Rationale**: This reframes the reported defect. The actual bug is not that the combo's price and component sum disagree — that's an intended pricing pattern — it's that the codebase has more than one way of handling the disagreement, and those ways don't agree with each other, which leaks cents into event balances. Treating divergence itself as the bug would have led to "fixing" legitimate discounts.

**Alternative considered and rejected**: enforce price == component-sum equality at every write point, treating any divergence as corrupt data. Rejected because it would break an intentional, existing pricing pattern (selling a bundle of items below their combined standalone price).

### Decision — bulk import rejection is state-based, not delta-based

**Decision**: Bulk inventory import rejects any row for a COMBO item whose price does not equal the sum of its non-deleted component prices, evaluated on the combo's current state — irrespective of whether the import file is actually attempting to change that price.

**Rationale**: An earlier answer had import "block" divergent rows without specifying state-based vs. delta-based, which conflicted with the "divergence is legitimate" decision above (a delta-based rule would have been the more literal reading, since it lets an already-discounted combo round-trip cleanly). The state-based rule was chosen anyway, deliberately, favoring "make it impossible for import to author a silent divergence" over "let intentional discounts survive re-import."

**Alternatives considered**:
- *Delta-based* (reject only when the import file's price differs from the combo's currently-stored price) — would have let legitimately discounted combos round-trip through export/import, but would not have fully closed off import as a channel for creating new unintended divergences on combos that happen to already match today.
- *Ignore the price column for COMBO rows entirely* — silently skip price updates for combos during import, no error surfaced. Rejected as less transparent than an explicit validation error.

**Accepted limitation (L1)**: because a legitimate combo discount is permanently in the "divergent" state by definition, a deliberately discounted combo can **never again be successfully bulk-imported** — every future row for it fails, including an unmodified round-trip of its own export, and including edits to unrelated fields (description, SKU, barcode) on that row. This consequence was identified and accepted explicitly, not discovered later. Operators must exclude such combos from import files; the combo editor UI remains unrestricted for setting combo prices.

### Decision — no retroactive correction of already-finalized events

**Decision**: Events already finalized against a mismatched combo are left as posted. No bulk migration, automatic rebalance, or retroactive recalculation ships as part of this fix. If a specific event is reported as affected, it is data-fixed individually by support (as was already done for the event that triggered this ticket), not by an automated process.

**Rationale**: Automated retroactive recalculation of financial records that have already been charged/receipted carries real risk (customer-facing balance changes after the fact) disproportionate to a code-level pricing consistency fix. Per-report manual correction was judged the safer approach.

**Accepted limitation (L2)**: the "blast radius" of this issue — how many other already-finalized events might carry the same silent error — is deliberately left unmeasured. The detection query delivered under this ticket (see below) lists currently-mismatched *combos*, not events that were already mis-posted while a combo was mismatched. Other affected events, if any, will only surface if independently reported.

### Decision — no shipped combo-integrity report, one-off SQL only

**Decision**: A list of currently-divergent combos for a given course is delivered as a one-off SQL query (run on request, results pasted into the ticket), not as a shipped admin report or endpoint.

**Rationale**: Scope discipline — this ticket is a pricing-consistency bug fix, not a request for a new self-service reporting feature. A reusable "combo price integrity" report remains a candidate for a future, separately-scoped ticket if operators need recurring visibility into this.

### Decision — Phase 1 (import guard) shipped; guard placement moved to top-of-branch for EF safety, not as originally sketched

**Decision**: Phase 1 of the construction plan (reject divergent combo rows on import — see decisions above) is implemented and merged in `golfler_asp_2`, commit `b672fdd` on `feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1`. During implementation, the guard's code placement was moved from immediately-before-the-price-assignment (as originally planned) to the very top of `SaveProductOnImport`'s update branch, before any field assignment at all.

**Rationale**: `SaveProductOnImport`'s update branch mutates an EF-tracked entity in place across roughly 15 field assignments before reaching the price assignment. Rejecting partway through (as originally planned) would leave those already-assigned fields dirty on the tracked entity even though the row is never saved — currently harmless only because the controller constructs a fresh entity per row inside its import loop, but a future refactor that hoists that construction out of the loop would silently turn this into real data corruption on rejected rows. Placing the guard first removes the hazard by construction, with identical externally-observable behavior.

**Alternative considered and rejected**: keep the guard immediately before the price assignment, as literally specified in the plan. Rejected once the EF-tracked-entity risk was identified during implementation — an example of business/plan intent staying the same while implementation detail correctly diverged from the letter of the plan for a durable safety reason.

## Open Questions

- **Phase 1 L1 demonstration not recorded**: Phase 1's verification checklist required a human to demonstrate accepted limitation L1 (a legitimately-discounted combo, re-imported unmodified, is rejected by design) and record the outcome in the RePIT. The checklist step was marked complete but the specific outcome/observations were not written into the RePIT — flag for human review before treating L1 as field-confirmed rather than merely planned.
- **Unverified hypothesis carried into implementation**: the specific $2.50 discrepancy that triggered this ticket is hypothesized (not confirmed — no database access was available during Inception) to originate in `refactorProductAmount` (`EventProducts.cs:810-866`), a second combo-money code path that computes tax on raw, un-prorated component prices in some conditions. This was adopted as the design basis for the fix, but implementation/QA should validate it against a reproduction of the original event before treating the fix as closing the reported gap. See `business-logic/combo-pricing.md` for the full statement of this hypothesis. Flag for human review if the fix ships without that validation having occurred.
- **Code-health items surfaced but not necessarily fixed by this ticket's scope**: two divergent combo-money code paths in `EventProducts.cs` (`refactorProductAmount` vs. the event-finalize proration path), and a column-basis mix (`Sum(UnitPrice)` as denominator, `Price` as the value prorated) at `EventProducts.cs:1442-1453`. Recorded in `business-logic/combo-pricing.md`; whether CRB-11774's implementation actually unifies these paths is a Construction-phase outcome not yet known at the time this knowledge was extracted (Requirements Analysis stage only).
