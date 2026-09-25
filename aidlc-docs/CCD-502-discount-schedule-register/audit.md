# Audit Trail — CCD-502

Feature: **CCD-502 — Discount schedule not applying in Register**
All timestamps ISO 8601 (UTC). Append-only — never overwrite.

---

## Session Start — Feature Resolution

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: `/aidlc https://clubcaddie.atlassian.net/browse/CCD-502`
**AI Response**: "Ticket ID CCD-502 detected in argument. Per Feature Context Step 2b, feature named after ticket. No existing `aidlc-docs\CCD-502-discount-schedule-register\` folder — new feature. Presented welcome message, ticket summary, feature-name confirmation, and codebase blocker."
**Context**: Existing features scanned: `tax-inclusive-inventory` only. `reverse-engineering\` and `knowledge-base\` excluded per rules.

---

## Workspace Detection

**Timestamp**: 2026-09-17T00:00:00Z
**AI Response**: "Brownfield project detected. Initial scan found `looper-code-artifacts\stable-codebase\` empty and no repos cloned under workspace root. Paused and instructed user to run /looper-setup with repo selection 1,2,3,6,7 per bridge-docs\bridge-overrides\workspace-repos.md."
**Context**: Blocked pending codebase availability.

---

## Workspace Detection — Resumed

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "looper setup is done continue / let me ko if anything missing in setup"
**AI Response**: "Verified all 5 repos cloned at `looper-code-artifacts\stable-codebase\` on correct release branches (golfler_asp_2 release_5_8, golfler_pos_2 release_5_8, sgs-cts-angular release_v1_7, cc_api_manager release, cc_membership_portal release). Nothing missing. Noted mirror is at release_5_8 while existing RE artifacts were scanned at release_5_7 era — live code read preferred over RE for version-sensitive detail."
**Context**: Workspace Detection complete. Project Type: Brownfield.

---

## Reverse Engineering — Skipped

**Timestamp**: 2026-09-17T00:00:00Z
**AI Response**: "Reverse Engineering skipped — `aidlc-docs\reverse-engineering\` already exists from 2026-06-10 live scan of 5 repos (shared across all features per bridge rules). Loaded as context."
**Context**: Per CLAUDE.md, RE is codebase-level and shared, not per-feature.

---

## Requirements Analysis — Root Cause Investigation

**Timestamp**: 2026-09-17T00:00:00Z
**AI Response**: "Performed live code investigation across golfler_asp_2, golfler_pos_2, sgs-cts-angular to ground requirements. Identified three distinct defects on the discount-schedule enforcement path — see requirements/root-cause-analysis.md. Created requirement-verification-questions.md with 9 questions including 4 extension opt-in prompts."
**Context**: Requirements Analysis Step 6 gate — awaiting user answers.

---
## Requirements Analysis — Answers Received

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "all answer hasbeen given" — all 11 questions answered in requirement-verification-questions.md
**Answers**: Q1=A (both clients), Q2=C (defence in depth), Q3=A (server validates on apply), Q4=A (applied discount persists for order life), Q5=A (fix Finding 3 fully), Q6=A (club-local time authoritative), Q7=C (manual + automated backend & Angular tests), Q8=A (Looper), Q9=B (skip Security), Q10=B (PBT Partial), Q11=B (skip Resiliency)
**AI Response**: "Validated answers for contradictions per question-format-guide.md. Found 1 contradiction and 2 ambiguities. Created requirements-clarification-questions.md with 3 questions. Requirements document NOT generated — Step 6 gate re-opened."
**Context**: Contradiction: Q3=A (validate on apply) vs Q4=A (applied discount persists) — conflict at order save/pay re-validation. Ambiguity: offline order sync under server-side validation. Ambiguity: Q2=C (client-side re-check) vs Q6=A (device clock not authoritative) — client needs a club-local clock source.

---

## Extension Configuration Recorded

**Timestamp**: 2026-09-17T00:00:00Z
**AI Response**: "Recorded extension opt-in decisions in aidlc-state.md. Construction path set to Path B (Bridge Handoff Protocol / Looper). Loaded full rules for Looper and Property-Based Testing (Partial mode: PBT-02/03/07/08/09 blocking only). Did not load Security Baseline or Resiliency Baseline rules — opted out."
**Context**: Per requirements-analysis.md Step 5.1 deferred rule loading.

---

## Knowledge Base Trigger — Deferred (with rationale)

**Timestamp**: 2026-09-17T00:00:00Z
**AI Response**: "knowledge-base-reminder-hook fired on bridge-config.md and aidlc-state.md edits. Deferred the knowledge-base-builder invocation: per CLAUDE.md the trigger is an *approved* Inception stage, and Requirements Analysis is still at the clarification gate. The only new material is unapproved answers and open contradictions — writing those into the shared cross-feature knowledge base would be premature. Will invoke on Requirements Analysis approval."
**Context**: Earlier KB run (first run in workspace) already captured the code-verified discount-scheduling domain knowledge.

---
## Requirements Analysis — Clarifications Received

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "continue" — all 3 clarification questions answered
**Answers**: C1=C (validate at attach-time only, never re-validate on save/pay), C2=B (offline orders bypass schedule validation, reconciled by reporting), C3=A (server sends club IANA timezone once per session)
**AI Response**: "Re-validated for contradictions — all answers now mutually consistent. C1=C honours Q4=A (applied discount persists). C2=B consistent with C1=C. C3=A satisfies Q2=C local re-check under Q6=A club-local authority. No further clarification needed. Generated requirements.md."
**Context**: Additional code verification during drafting established two constraints not previously known: (1) GF_CourseInfo.TimeZoneId stores a WINDOWS timezone id, not IANA — Angular requires IANA, and .NET Framework 4.x has no native conversion (FR-25); (2) Discount/GetDiscounts is consumed by four POS configuration screens plus Angular settings — filtering it would break discount administration (FR-11); (3) PromoCodeController contains a third independent copy of schedule-evaluation logic (Risk R-3).

---

## Requirements Analysis — Document Generated

**Timestamp**: 2026-09-17T00:00:00Z
**AI Response**: "Created requirements.md — 26 functional requirements, 8 non-functional requirements, 13 acceptance criteria, 6 accepted risks, full traceability to root-cause findings. One decision made on the user's behalf and flagged for approval: FR-05 time-window convention proposed as [StartTime inclusive, EndTime exclusive) with rationale."
**Context**: Requirements Analysis Step 7 complete. Awaiting explicit user approval before proceeding to Workflow Planning. User Stories stage assessed as SKIP — technical defect fix with no new user-facing feature or persona work.

---
## Requirements Analysis — Amendment (Order Reopen / Applied Discount Persistence)

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "when i attach the discount to order and after some time the discount is not valid due to schedule then i save the order then it reopen in register the same discount is need to be attached to order with it's rules if any / the selected discount should be returned from the reopen / save response api"
**AI Response**: "Verified against code and confirmed this is a regression the schedule fix would otherwise introduce. GF_Order stores only PredefinedDiscountId (bare ID); order APIs return only that ID (PosApi/Models/FoodOrder.cs:11346); WPF resolves it by lookup into the availability list (OrderViewModel.cs:26706 — DiscountList.Where(x => x.Id == ...).FirstOrDefault()). Once that list is schedule-filtered per FR-17, the lookup returns null and a reopened order silently loses its discount and changes total. Added section 4.7 with FR-27..FR-33, acceptance criteria AC-14..AC-17, traceability row, and summary paragraph."
**Context**: Core principle recorded: a discount's AVAILABILITY FOR SELECTION and a discount ALREADY ATTACHED to an order are different concerns and must not share a data source. Endpoints identified for update: Order/Order, Order/Get, Order/Get2, Order/ReOpen, Order/ReOpen2, Order/GetOrderWithSeatsReOpenIntention, Order/OrdersForReOpen, plus order save. Exact endpoint set to be confirmed during Application Design.

---
## Requirements Analysis — Amendment 2 (Per-Line-Item Discount Eligibility)

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "is it possible when i add discount to order that time the item in it are getting the discount then the discount is invalid after 17 PM then the item getting added will not get the discount because it got added after the time boundary / we can check the discount schedule and the item created date is possible" + "so some item in order has discount and some not" + "GF_OrderLineItem table is deprecated it's not in use"
**AI Response**: "Confirmed feasible and adopted. Added section 4.8 (FR-34..FR-43) — discount eligibility evaluated PER LINE ITEM against that line's creation time in club-local, superseding whole-order application. Corrected table reference from GF_OrderLineItem (deprecated, per product owner) to GF_OrderDetails. Added AC-18..AC-23 and risks R-7..R-10."
**Context**: Code verification established two gaps that make this more than a rule change:
  - GAP 1: GF_OrderDetails.CreatedAt is DATETIME NULL with no default constraint (GolflerDB/dbo/Tables/GF_OrderDetails.sql:13) and the main POS creation path (PosApi/Models/FoodOrder.cs:10113) does NOT set it. The timestamp the approach depends on is not populated today. Addressed by FR-36a; legacy rows cannot be retro-evaluated (R-8).
  - GAP 2: DiscountAmount is client-supplied (DiscountAmount = item.DiscountAmount at the same site); the server stores it unverified. Per-line enforcement requires server-side computation/validation. Addressed by FR-36b.
  - R-9: at least one creation site uses DateTime.Now rather than DateTime.UtcNow (FoodOrder.cs:2413) — inconsistent UTC handling would misplace a line relative to a club-local boundary.
**Scope impact**: R-7 records that 4.8 turns the ticket from "filter a list" into "server owns per-line discount computation" on the order-write path. Recommendation surfaced to user: consider shipping 4.1-4.7 as the urgent P2 fix and taking 4.8 as a separate phase or follow-up.

---
## Requirements Analysis — Amendment 3 (CreatedAt stamped at add-time, preserved on Save3)

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "set the created at while adding the item in register because user can save the order after some time / and if the created at is not null then set in save 3"
**AI Response**: "Adopted and amended FR-36a. Register now stamps line-item CreatedAt in UTC at ADD time (not save time); Order/Save3 preserves a non-null incoming CreatedAt and only sets server UTC when null (FR-36c). Added FR-36d bounds guard and risk R-11. Added AC-21, AC-21a/b/c."
**Context**: Rationale confirmed — a cashier may add items at 16:50 and save at 17:30; a server-side stamp at save would record 17:30 for all lines and wrongly strip the discount from qualifying items.
**Endpoint identified**: "save 3" = `Order/Save3` (RestConfig.cs:1033, CreatePOSOrder).
**Contract finding (verified)**: server DTO `GolflerDataModel.Models.OrderDetails2` INHERITS from `GF_OrderDetails` (OrderDetails.cs:1107), so the API already exposes CreatedAt on the wire — no breaking contract change needed. The POS client model `CreateOrderRequestBody.cs` does NOT carry CreatedAt and must have it added. Change is additive (NFR-08).
**Trade-off recorded**: FR-36a is a deliberate relaxation of D-7 (server/club-local authority). A money-bearing timestamp now originates at the terminal (R-11) because the server cannot know when an item was added minutes before save or while offline. Mitigated by FR-36d (reject/clamp future-dated, pre-order-creation, or excessively old values; fall back to server time; log per NFR-07).

---
## Requirements Analysis — Amendment 4 (FR-43 resolved: quantity increase splits the line)

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "if we increase the qty it check the item is discount and the discount id valid then increase the quantity else add another line item if discount is not applicable"
**AI Response**: "FR-43 resolved in favour of the STRICTER option, superseding my earlier assumption. On quantity increase: evaluate discount validity at that moment; if still valid, increment the existing line; if not, create a NEW separate line item for the added quantity with its own CreatedAt and no discount. Added FR-43a (symmetry: increasing an undiscounted line during a valid window creates a new DISCOUNTED line), FR-43b (same menu item may appear on multiple lines with different discount states -- must be supported in both Registers, receipts, reporting and the refund path), FR-43c (decrease targets the edited line; no ambiguity since eligibility differences are now separate lines). Added AC-24..AC-27."
**Context**: This resolves one of the three items left open at the previous approval gate. Still open: (1) split vs single delivery -- recommendation is ship sections 4.1-4.7 as the urgent P2 fix and take 4.8 (per-line eligibility) as a separate phase/ticket per R-7; (2) FR-05 time-boundary convention -- proposed [StartTime inclusive, EndTime exclusive).

---
## Requirements Analysis — Risk Decisions File Created

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "write a short risk-decisions.md"
**AI Response**: "Created inception/requirements/risk-decisions.md with the 5 decidable risks (R-7 delivery split, R-1 bypass paths, R-2 offline orders, R-3 promo codes, R-4 mobile POS apps) plus the 2 items actually blocking approval (FR-05 time boundary, and free-text notes). Excluded R-6/R-8/R-9/R-10 as non-decisions (inherent to domain or facts about the codebase) and R-5/R-11 as removable only by reversing deliberate prior choices, both already mitigated. Each risk question carries its current default so an unanswered question preserves the recorded behaviour."
**Context**: Noted in the file that if 4.8 ships, FR-36b (server-side per-line discount computation) largely dissolves R-1 as a side effect, and that FR-36a/FR-36d make R-2 option B (validate against offline timestamp) more feasible than when it was first declined.

---
## Requirements Analysis — Risk Decisions Answered

**Timestamp**: 2026-09-17T00:00:00Z
**User Input**: "answered" — all 6 questions in risk-decisions.md
**Answers**: R-7=A (SPLIT delivery), R-1=A (accept attach-time-only as-is), R-2=A (keep offline bypass), R-3=A (promo codes = separate follow-up ticket), R-4=A (mobile POS = separate audit ticket), FR-05=A (end EXCLUSIVE, [start,end))
**AI Response**: "Recorded as D-12..D-17 and restructured requirements.md accordingly. CCD-502 scope reduced to sections 4.1-4.7 with acceptance AC-01..AC-17. Section 4.8 (FR-34..FR-43c, AC-18..AC-27) marked DEFERRED TO FOLLOW-UP and retained as agreed specification. R-7 marked RESOLVED. R-8/R-9/R-10/R-11 noted as deferred with 4.8. R-1 annotated: its intended closure (FR-36b) is deferred with 4.8, so the bypass gap persists until the follow-up ships -- deliberately accepted. FR-05 marked DECIDED with the consequence that the Angular filter changes from inclusive to exclusive at the boundary minute (user-visible change, covered by AC-13)."
**Context**: CCD-502 live risk register is now R-1, R-2, R-3, R-4, R-5, R-6 -- all explicitly accepted with mitigations. Noted R-9 (DateTime.Now at FoodOrder.cs:2413) is a one-line correctness fix rather than a design decision and is worth pulling forward if the follow-up is delayed. Requirements Analysis complete; awaiting explicit approval before Workflow Planning.

---
