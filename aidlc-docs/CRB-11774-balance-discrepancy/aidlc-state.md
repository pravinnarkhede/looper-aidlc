# AI-DLC State Tracking — CRB-11774

## Project Information
- **Feature Name**: CRB-11774
- **Jira**: [CRB-11774](https://clubcaddie.atlassian.net/browse/CRB-11774) — Bug, P3 - Important, label `Events`, status "Working on it"
- **Title**: Please investigate a balance discrepancy on #12518 – Senior Mens Monthly Event
- **Project Type**: Brownfield
- **Start Date**: 2026-09-21T07:29:32Z
- **Current Stage**: INCEPTION COMPLETE — awaiting approval to enter CONSTRUCTION (Bridge Handoff Protocol, Path B)

## Workspace State
- **Existing Code**: Yes
- **Codebase Source**: `looper-code-artifacts\stable-codebase\` (read-only mirror, branch `release_5_8`)
- **Repos available**: golfler_asp_2, golfler_pos_2, sgs-cts-angular, cc_api_manager, cc_membership_portal
- **Reverse Engineering Needed**: No — shared artifacts exist at `aidlc-docs\reverse-engineering\` (2026-06-10)
- **Workspace Root**: *(re-resolved each session — never stored absolute)*

## Code Location Rules
- **Application Code**: per-feature clone folder at the workspace root
  (`RePIT-AIDLC-CRB-11774-balance-discrepancy-E1\` if Looper opted in, else `AIDLC-CRB-11774\`) — NEVER in `aidlc-docs\`
- **Documentation**: `aidlc-docs\CRB-11774-balance-discrepancy\` only
- **Stable mirror**: read-only reference, never edited or built on

## Stage Progress

### INCEPTION PHASE
- [x] Workspace Detection
- [x] Reverse Engineering — **Skipped** (shared artifacts current)
- [x] Requirements Analysis — **Complete** (16 answers: 14 initial + follow-up Q11=B, Q12=A)
- [ ] User Stories — **SKIP** (bug fix, clear reproduction, no new personas or journeys)
- [x] Workflow Planning — **Complete** (`inception/plans/execution-plan.md`)
- [x] Application Design — **Complete** (`inception/application-design/`, 5 artifacts; scope narrowed per user)
- [x] Units Generation — **Complete** (`inception/units-generation/`; 3 units in 2 increments + SQL deliverable)

### CONSTRUCTION PHASE
- [ ] **Path B — Looper (Bridge Handoff Protocol)**. Task workspace `RePIT-AIDLC-CRB-11774-balance-discrepancy-E1\`

## Extension Configuration
| Extension | Enabled | Decided At |
|---|---|---|
| Looper (Construction) | **Yes** | Requirements Analysis |
| Security Baseline | No | Requirements Analysis |
| Property-Based Testing | No | Requirements Analysis |
| Resiliency Baseline | No | Requirements Analysis |

## Intent Analysis
- **Request Type**: Bug Fix (with a likely preventative Enhancement component)
- **Request Clarity**: Clear symptom + a reporter-supplied, code-confirmed partial root cause; **incomplete** on remediation scope
- **Scope Estimate**: Multiple Components (inventory import, combo pricing model, event finalize/charge calculation) — repo count pending scope confirmation
- **Complexity Estimate**: Moderate — touches money calculations and existing production data

## Code Grounding (read-only research, 2026-09-21)
| Finding | Location | Confidence |
|---|---|---|
| Import write path never writes `GF_InventoryComboDetail` — only parent item selling price | `PosApi/Models/FoodBeverage.cs:724` (`SaveProductOnImport`), called from `PosApi/Controllers/InventoryManagement/ProductsController.cs:240` and `:674` | **Confirmed** |
| Event-finalize combo proration reproduces the reported 2.13/2.13/4.96/8.03 split | `PosApi/Models/EventProducts.cs:1437-1458` | **Confirmed** |
| That proration reconciles *exactly* to the combo price (last component absorbs remainder) — so it alone does not create a cent gap | `PosApi/Models/EventProducts.cs:1450-1458` | **Confirmed** |
| Residual $2.50 gap may originate in `refactorProductAmount`, which skips the adjustment when `UnitListPrice == UnitPrice`, leaving tax on the 18.25 basis while the total uses 17.25 | `PosApi/Models/EventProducts.cs:810-866` | **Hypothesis — unverified** |
| `Price` vs `UnitPrice` basis mismatch: denominator uses `Sum(UnitPrice)`, proration applies to `Price` | `PosApi/Models/EventProducts.cs:1442-1453` | **Confirmed as inconsistency**; impact unproven |

## Execution Plan Summary (Workflow Planning, 2026-09-21)
- **Risk Level**: **High** — production financial arithmetic with an unverified root cause. Rollback: **Easy**. Testing: **Complex**.
- **Stages to Execute**: Application Design, Units Generation, /looper-plan, /looper-implement, Build & Test
- **Stages to Skip**: User Stories, Functional Design, NFR Requirements, NFR Design, Infrastructure Design
- **Repo sequence**: `golfler_asp_2` (critical path) -> `sgs-cts-angular` -> `golfler_pos_2` (verify only)
- **Plan**: `inception/plans/execution-plan.md`

## Decisions Made (Requirements Analysis, 2026-09-21)
| # | Decision | Source |
|---|---|---|
| D1 | Scope is **code fix only** — no bulk data remediation ships | Q1 = B |
| D2 | Bulk import **blocks** rows that change combo pricing | Q2 = A |
| D3 | Combo price below component sum is a **legitimate, deliberate discount** | Q3 = B |
| D4 | Affected-combo list delivered as a **one-off SQL query**, not a shipped report | Q4 = A |
| D5 | Adopt the `refactorProductAmount` hypothesis as the design basis, **unverified** | Q5 = B |
| D6 | **No database access** — code reading only | Q6 = C |
| D7 | Divergence handled as an **event-level discount**; master data untouched | Q7 = X |
| D8 | Repos: `golfler_asp_2` (primary), `golfler_pos_2` (verify-only), `sgs-cts-angular` (UI) | Q8 = A,B,C |
| D9 | Keep existing allocation rule: proportional, last component absorbs remainder | Q9 = A |
| D10 | Base on each repo's Release Branch from `project-structure.md` | Q10 = A |
| D11 | **Looper opted IN** → Construction Path B | Construction Methodology = A |
| D12 | Security Baseline, Property-Based Testing, Resiliency Baseline all **declined** | Extension opt-ins = B |

## Follow-Ups Resolved
| # | Answer | Effect |
|---|---|---|
| Q11 | **B — block on divergence (state-based)** | FR-2 rewritten. Rejection tests combo state, not price delta. Overrode the delta-based assumption in the earlier draft. |
| Q12 | **A — leave already-finalized events alone** | No retroactive recalculation; blast radius stays unmeasured by choice. |

## Known Risks & Accepted Limitations
| # | Item |
|---|---|
| R1 | Assumption A1 (the $2.50 originates in `refactorProductAmount`) is **unverified** and cannot be verified pre-implementation because DB access was declined (D6). If wrong, the fix may not close the gap. Mitigation: AC-8 gates sign-off on reproducing event #12518 in QA/staging. |
| R2 | The inventory bulk-import entry point in `sgs-cts-angular` has **not been located** — no import screen found under `src/app/setting/inventory-center/`. Must be found during Looper research before FR-5.2 can be scoped. |
| L1 | **Accepted limitation** (Q11 = B, consequence stated before the decision): a deliberately discounted combo is permanently divergent, so under FR-2 it **can never be bulk-imported again** — every row for it fails, including unmodified round-trips and edits to unrelated fields. Operators must exclude such combos from import files. |
| L2 | **Accepted** (Q12 = A): events already finalized against a mismatched combo are not detected or corrected. Blast radius unknown. |

## Target Branches
| Repo | Release Branch |
|---|---|
| `golfler_asp_2` | `release_5_8` |
| `golfler_pos_2` | `release_5_8` |
| `sgs-cts-angular` | `release_v1_7` |

## Scope Narrowing (2026-09-21, user-directed)
User cut scope to two points: (1) reject combo price from import when the component sum does not match; (2) already-updated items must be adjusted correctly in event product and finalize event save.

**Key confirmed finding (F2)**: `RecalculateUnclosedEventProduct` (`EventProducts.cs:1385`) already re-costs open events and already handles combos, but both call sites (`FoodBeverage.cs:548`, `:1107`) are gated on `if (taxGroupUpdated)`. No price change has ever triggered it. This is the mechanism behind point 2 and does not depend on the unverified A1 hypothesis.

**Revised requirements**: N-1 import rejection · N-2 recalc on price change · N-3 fix `refactorProductAmount` · N-4 single column basis (`Price`).
**De-scoped**: shared allocation helper, combo editor changes, non-event combo investigation.
**Repos**: `golfler_asp_2` only (3 files). `golfler_pos_2` and `sgs-cts-angular` expected to need no change — verification only.

## Units (final)
| Unit | Requirement | Files | Risk | Increment | Gated by |
|---|---|---|---|---|---|
| U1 | N-1 import rejection | `FoodBeverage.cs` | Low | 1 | — |
| U2 | N-2 recalc on price change | `FoodBeverage.cs` (2 sites) | Low / Med runtime | 1 | — |
| U3 | N-3 + N-4 combo money | `EventProducts.cs`, `FoodOrder.cs` | **Medium** | 2 | **AC-8** |

Detection SQL delivered as `inception/units-generation/combo-integrity-detection.sql` (not a unit, per U-Q3 = B).

## Next Step
**CONSTRUCTION — Bridge Handoff Protocol (Path B)**: create task workspace `RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/`, clone `golfler_asp_2` at `release_5_8`, map U1/U2/U3 to RePIT Phases 1/2/3, then `/looper-plan`.
