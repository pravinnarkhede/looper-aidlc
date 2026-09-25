# Bridge Configuration

## Workspace Identity

| Field | Value |
|-------|-------|
| **AIDLC Rule Details** | `.aidlc-rule-details\` (local) |
| **Looper Version** | 0.7.2 |
| **Looper Harness** | `looper-code\` (local) |
| **Shared RE Artifacts** | `aidlc-docs\reverse-engineering\` |

---

## Reverse Engineering (Shared — Once Per Codebase)

| Status | Output Path | Date | Source |
|--------|-------------|------|--------|
| Complete | `aidlc-docs\reverse-engineering\` | 2026-06-10 | Live scan — `stable-codebase\` (5 repos: golfler_asp_2, golfler_pos_2, sgs-cts-angular, cc_api_manager, cc_membership_portal) |

---

## Features

Each feature has its own subfolder under `aidlc-docs\{feature-name}\` and its own set of Looper RePIT task workspaces.

---

### Feature: CCD-20-tax-inclusive-inventory

| Field | Value |
|-------|-------|
| **Created** | 2026-06-09 |
| **Description** | Setup Tax Inclusive Pricing for Inventory Items — wire TaxInclusive config into OnDemand order calculations (GolferWebAPI) and expose IsTaxInclusive bool in PosApi product DTOs |
| **Jira** | CCD-20 |
| **AIDLC Docs Path** | `aidlc-docs\CCD-20-tax-inclusive-inventory\` |
| **AIDLC Status** | Construction In Progress — Phase 1 + Phase 2 complete + release_5_4_43 merged; awaiting Postman verification + Build & Test |
| **Last Active** | 2026-06-10 |

#### AIDLC Inception Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | Complete | — |
| Reverse Engineering | Complete | `aidlc-docs\reverse-engineering\` (shared) |
| Requirements Analysis | Complete | `aidlc-docs\CCD-20-tax-inclusive-inventory\inception\requirements\` |
| User Stories | Skipped | N/A — technical server-side feature |
| Workflow Planning | Complete | `aidlc-docs\CCD-20-tax-inclusive-inventory\inception\plans\` |
| Application Design | Complete | `aidlc-docs\CCD-20-tax-inclusive-inventory\inception\application-design\` |
| Units Generation | Complete | `aidlc-docs\CCD-20-tax-inclusive-inventory\inception\units-generation\` |

#### Unit -> RePIT Mapping

| # | AIDLC Unit | RePIT Phase | Repos | Status | Branch(es) |
|---|-----------|------------|-------|--------|------------|
| 1 | GolferWebAPI OnDemand Tax-Inclusive Integration | Phase 1 | golfler_asp_2 | Complete | feature/tax-inclusive-inventory/phase-1 |
| 2 | PosApi Contract Additions (IsTaxInclusive DTOs) | Phase 2 | golfler_asp_2 | Complete | feature/tax-inclusive-inventory/phase-2 |

> **Note**: golfler_pos_2 (WPF PosApp) COMPLETE on branch `ccd-20-tax-inclusive-invenotry-3` — not included in AIDLC construction units.

---

### Feature: CCD-502-discount-schedule-register

| Field | Value |
|-------|-------|
| **Created** | 2026-09-17 |
| **Description** | Discount schedule not applying in Register — scheduled discounts remain available/applicable regardless of their schedule |
| **Jira** | CCD-502 (Bug, P2 - Urgent, labels: CCCritical, Discounts, Register) |
| **AIDLC Docs Path** | `aidlc-docs\CCD-502-discount-schedule-register\` |
| **AIDLC Status** | Inception In Progress — Requirements Analysis (awaiting answers) |
| **Last Active** | 2026-09-17 |

#### AIDLC Inception Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | Complete | — (brownfield; stable mirror re-provisioned, 5 repos) |
| Reverse Engineering | Skipped | `aidlc-docs\reverse-engineering\` (shared, 2026-06-10) |
| Requirements Analysis | Complete | `aidlc-docs\CCD-502-discount-schedule-register\inception\requirements\` |
| User Stories | Skipped | `aidlc-docs\CCD-502-discount-schedule-register\inception\user-stories\` |
| Workflow Planning | Complete | `aidlc-docs\CCD-502-discount-schedule-register\inception\plans\` |
| Application Design | Skipped | `aidlc-docs\CCD-502-discount-schedule-register\inception\application-design\` |
| Units Generation | Skipped | `aidlc-docs\CCD-502-discount-schedule-register\inception\units-generation\` |

#### Unit -> RePIT Mapping

| # | AIDLC Unit | RePIT Phase | Repos | Status | Branch(es) |
|---|-----------|------------|-------|--------|------------|
| — | *pending Units Generation* | — | — | — | — |

> **Candidate repos** (from root-cause analysis, pending scope confirmation): `golfler_asp_2`, `golfler_pos_2`, `sgs-cts-angular`.

---

### Feature: CCD-9-split-checks-option

| Field | Value |
|-------|-------|
| **Created** | 2026-09-18 |
| **Description** | Split Checks / fractional item quantity — split an item or tee/activity booking across multiple tabs. **Review-only engagement**: implementation is owned by another team (assignee Rajat gupta); this workspace holds code-review output against their branches. |
| **Jira** | CCD-9 (Story, P2 - Urgent, component F&B POS, status **QA In Progress**, 9 client labels incl. Arcis, Brown_Golf, lakeside) |
| **AIDLC Docs Path** | `aidlc-docs\CCD-9-split-checks-option\` |
| **AIDLC Status** | **Review Complete** — no Inception/Construction run for this feature |
| **Last Active** | 2026-09-18 |

#### AIDLC Inception Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | Complete | — (brownfield; stable mirror is shallow/single-branch `release_5_8` and cannot see the `fractional_release_*` branches, so a fresh clone was made into `AIDLC-CCD-9-split-checks-option\`) |
| Reverse Engineering | Skipped | `aidlc-docs\reverse-engineering\` (shared, 2026-06-10) |
| Requirements Analysis | N/A | Review-only session — see `aidlc-docs\CCD-9-split-checks-option\aidlc-state.md` *Session Intent* |
| User Stories | N/A | — |
| Workflow Planning | N/A | — |
| Application Design | N/A | — |
| Units Generation | N/A | — |

#### Unit -> RePIT Mapping

| # | AIDLC Unit | RePIT Phase | Repos | Status | Branch(es) |
|---|-----------|------------|-------|--------|------------|
| — | *n/a — review only, no construction units* | — | `golfler_asp_2`, `golfler_pos_2` | — | ASP `fractional_release_step28`, POS `fractional_release_step6` (reviewed, not authored here) |

#### Code Reviews

| Date | ASP branch | POS branch | Findings | Output |
|---|---|---|---|---|
| 2026-06-11 | `QuantitySystem_OrderDetails_S16` | `ccd9_int_to_fractionalquantity` | 10 (+7 supplemental) | Posted to Jira CCD-9 |
| 2026-09-18 | `fractional_release_step28` | `fractional_release_step6` | **19** — 3 Critical, 7 High, 5 Medium, 4 Low | `aidlc-docs\CCD-9-split-checks-option\review\fractional-quantity-review-2026-09-18.md` (**local only** — not posted to Jira, not pushed to shared repo) |

> **Top blockers from the 2026-09-18 review**: (C1) three live EF models still map `GF_OrderDetails.Quantity` as `int` against a `DECIMAL(18,2)` column; (C2) spec wants 3 decimal places, implementation is deliberately 2; (C3) the Split Items UI itself is absent — only enabling infrastructure landed. 13 of 18 June action items closed.

---

### Feature: CRB-11774-balance-discrepancy

| Field | Value |
|-------|-------|
| **Created** | 2026-09-21 |
| **Description** | Event balance discrepancy — combo item price (17.25) diverges from the sum of its component prices (18.25) because inventory bulk import updates the parent item price but never `GF_InventoryComboDetail`; event finalize then prorates against a stale basis |
| **Jira** | CRB-11774 (Bug, P3 - Important, label `Events`, status "Working on it", assignee Pravin Narkhede) |
| **AIDLC Docs Path** | `aidlc-docs\CRB-11774-balance-discrepancy\` |
| **AIDLC Status** | **Construction In Progress** — RePIT v1.0.0 created; awaiting approval to run /looper-implement |
| **Last Active** | 2026-09-21 |
| **Construction Path** | **Path B — Looper** (opted in). Task workspace `RePIT-AIDLC-CRB-11774-balance-discrepancy-E1\` |
| **Extensions** | Looper: Yes · Security Baseline: No · Property-Based Testing: No · Resiliency Baseline: No |

#### AIDLC Inception Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | Complete | — (brownfield; stable mirror present, 5 repos, `release_5_8`) |
| Reverse Engineering | Skipped | `aidlc-docs\reverse-engineering\` (shared, 2026-06-10) |
| Requirements Analysis | Complete | `aidlc-docs\CRB-11774-balance-discrepancy\inception\requirements\` (16 Qs answered) |
| User Stories | Skipped | N/A — bug fix, no new user-facing capability |
| Workflow Planning | Complete | `aidlc-docs\CRB-11774-balance-discrepancy\inception\plans\execution-plan.md` |
| Application Design | Complete | `aidlc-docs\CRB-11774-balance-discrepancy\inception\application-design\` (5 artifacts) |
| Units Generation | Skipped | `aidlc-docs\CRB-11774-balance-discrepancy\inception\units-generation\` |

#### Unit -> RePIT Mapping

| # | AIDLC Unit | RePIT Phase | Repos | Status | Branch(es) |
|---|-----------|------------|-------|--------|------------|
| 1 | U1 — Import rejection of divergent combo rows (N-1) | Phase 1 | golfler_asp_2 | Complete | `feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-1` @ `b672fdd` ✅ verified on origin 2026-09-25 |
| 2 | U2 — Re-cost unclosed events on price change (N-2) | Phase 2 | golfler_asp_2 | Planned | `feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-2` *(not yet created)* |
| 3 | U3 — Combo money correction (N-3 + N-4) | Phase 3 | golfler_asp_2 | Planned — **GATED** by hypothesis validation | `feature/RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/phase-3` *(not yet created)* |

> **Task workspace**: `RePIT-AIDLC-CRB-11774-balance-discrepancy-E1/` ✅ created · RePIT v1.0.0 · `golfler_asp_2` cloned on `release_5_8` (HEAD `6c6c564`) · **Repo**: `golfler_asp_2` only, base `release_5_8` · 3 files: `FoodBeverage.cs`, `EventProducts.cs`, `FoodOrder.cs`.
> **Release increments**: Phases 1-2 are releasable together (both rest on confirmed findings). Phase 3 is gated by **AC-8** — validation of the unverified $2.50 hypothesis against a reproduction of event #12518.
> **Non-unit deliverable**: `inception/units-generation/combo-integrity-detection.sql` — answers Adam Bailey's request for other affected combos; run against CC18 and post to Jira (AC-7).
> **`golfler_pos_2` / `sgs-cts-angular`**: expected to need no change — verification folded into Phase 3 done-criteria.
> **Base branches (Q10)**: golfler_asp_2 `release_5_8` · golfler_pos_2 `release_5_8` · sgs-cts-angular `release_v1_7`.
>
> **Confirmed root cause**: `SaveProductOnImport` (`PosApi/Models/FoodBeverage.cs:724`), the write path for both inventory import endpoints, never writes `GF_InventoryComboDetail`.
> **Unproven**: the residual $2.50 gap on event #12518 — hypothesis is `refactorProductAmount` (`PosApi/Models/EventProducts.cs:810-866`) taxing on the component-sum basis while totalling on the combo price.

---

### Feature: CCD-1406-duplicate-class-assignment

| Field | Value |
|-------|-------|
| **Created** | 2026-09-21 |
| **Description** | Duplicate `GF_CustomerClassType` rows for the same customer + class type. Both the POS client guard and the PosApi `AddClassTypes` overlap check validate against the client-supplied request payload instead of the database, so an already-persisted class re-sent with `ID: null` from a stale POS collection is inserted again |
| **Jira** | CCD-1406 (Task, P3 - Important, label `CCStability`, status "Dev in Progress", reporter/assignee Praful More) |
| **AIDLC Docs Path** | `aidlc-docs\CCD-1406-duplicate-class-assignment\` |
| **AIDLC Status** | **INCEPTION COMPLETE** (all stages approved 2026-09-21) — **CONSTRUCTION In Progress**: `/looper-plan` running (task workspace `RePIT-AIDLC-CCD-1406-duplicate-class-assignment-E1\`) |
| **Last Active** | 2026-09-21 |
| **Construction Path** | **Path B — Looper** (opted in, Q7 = A). Task workspace RePIT-AIDLC-CCD-1406-duplicate-class-assignment-E1 |
| **Extensions** | Looper: Yes · Security Baseline: No · Property-Based Testing: No · Resiliency Baseline: No |

#### AIDLC Inception Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | Complete | — (brownfield; stable mirror present, 5 repos, `release_5_8`) |
| Reverse Engineering | Skipped | `aidlc-docs\reverse-engineering\` (shared, 2026-06-10) |
| Requirements Analysis | Complete | `aidlc-docs\CCD-1406-duplicate-class-assignment\inception\requirements\` Complete — requirements.md generated |
| User Stories | Skipped | `aidlc-docs\CCD-1406-duplicate-class-assignment\inception\user-stories\` |
| Workflow Planning | Complete | `aidlc-docs\CCD-1406-duplicate-class-assignment\inception\plans\` |
| Application Design | Skipped | `aidlc-docs\CCD-1406-duplicate-class-assignment\inception\application-design\` |
| Units Generation | Skipped | `aidlc-docs\CCD-1406-duplicate-class-assignment\inception\units-generation\` |

#### Unit -> RePIT Mapping

| # | AIDLC Unit | RePIT Phase | Repos | Status | Branch(es) |
|---|-----------|------------|-------|--------|------------|
| 1 | DB-backed duplicate guard in `AddClassTypes` | Phase 1 (or Phase 2 if C2 = B) | golfler_asp_2 | Pending | *assigned at /looper-plan* |
| — | *(conditional)* CC16 build/branch verification | Phase 1 **if C2 = B** | golfler_asp_2 | Pending | *n/a — verification only* |

> **Units Generation skipped** — one AIDLC unit. RePIT phase count depends on clarification **C2** (FR-7 sequencing), still unanswered; recommendation on record is **C2 = B** (verification as Phase 1). Must be settled before `/looper-plan`.

> **Root cause established pre-requirements** — full trace at `aidlc-docs\CCD-1406-duplicate-class-assignment\inception\requirements\root-cause-analysis.md`.
> **Defect 1 (server)**: `golfler_asp_2/PosApi/Controllers/CustomerClassTypeController.cs:258` — validation set built from `request.CustomerClassTypes`, not `db.GF_CustomerClassType`. The CCD-1361 guard at `:244` covers only duplicates *within one request*; CCD-1406 is the cross-request case.
> **Defect 2 (POS client)**: `golfler_pos_2/.../MembershipClassSaleViewModel.cs:921` — `response.Record` discarded, leaving an `ID == null` phantom in `AssignedMemberClasses` that the next Save re-sends as new. `CustomerProfilePopupViewModel.cs:1852` shares the exposure; `AddCustomerPopupViewModel.cs:17393` reloads and is unaffected.
> **Evidence**: CC16 log 2026-09-14 (`D:\1-logs\duplicate class assignemnt\Untitled-2.txt`) + DB rows 62216/62217 (CustomerId 622185, ClassTypeId 1332), created 14 s apart.
> **Caveats**: analysed against `release_5_8` mirror while incident was CC16 2026-09-14; mirror git history too shallow to confirm the CCD-1361 guard was deployed then. Exact calling POS screen not fully pinned.
> **Scope locked (round 1)**: fix only, **server only**, golfler_asp_2 only. Duplicate = same CustomerId + ClassTypeId + same EffectiveDate (Q4 = C, verified sufficient: rows 62216/62217 share EffectiveDate 2026-09-14).
> **Knowingly deferred**: the POS client stale-ID defect stays unfixed (Q2 = A), so clients keep re-sending stale null-ID entries — the server must absorb that. Existing duplicate rows are **not** cleaned up (Q1 = A).
> **Superseded — repos originally flagged**: `golfler_asp_2` (certain) · `golfler_pos_2` (if client-side fix chosen, per Q2/Q5).

---

### Feature: CCD-10-vouchers-as-inventory

| Field | Value |
|-------|-------|
| **Created** | 2026-09-25 |
| **Description** | Vouchers as Inventory — allow Credit Book Holding Accounts and Gift Vouchers to be treated as inventory items (new "Voucher" Inventory Type + SubType) so they can be added to combos, menus, and Rack/Class Rate Management; On Demand sale of preset gift card amounts (Arcis ask) |
| **Jira** | CCD-10 (Story, P3 - Important, component Vouchers/Punchcards, label CCStrategicInitiatives, status "Dev in Progress", reporter Grant Wingate, assignee Saurabh Wadhwa) |
| **AIDLC Docs Path** | `aidlc-docs\CCD-10-vouchers-as-inventory\` |
| **AIDLC Status** | Inception In Progress — Requirements Analysis |
| **Last Active** | 2026-09-25 |

#### AIDLC Inception Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | Complete | — (brownfield; stable mirror present, 5 repos) |
| Reverse Engineering | Skipped | `aidlc-docs\reverse-engineering\` (shared, 2026-06-10) |
| Requirements Analysis | In Progress | `aidlc-docs\CCD-10-vouchers-as-inventory\inception\requirements\` |
| User Stories | — | `aidlc-docs\CCD-10-vouchers-as-inventory\inception\user-stories\` |
| Workflow Planning | — | `aidlc-docs\CCD-10-vouchers-as-inventory\inception\plans\` |
| Application Design | — | `aidlc-docs\CCD-10-vouchers-as-inventory\inception\application-design\` |
| Units Generation | — | `aidlc-docs\CCD-10-vouchers-as-inventory\inception\units-generation\` |

#### Unit -> RePIT Mapping

| # | AIDLC Unit | RePIT Phase | Repos | Status | Branch(es) |
|---|-----------|------------|-------|--------|------------|
| — | *pending Units Generation* | — | — | — | — |

---

### Feature: *(none yet)*

> Features are added here when you start an AIDLC session.
> Each feature gets a block like the one below.

---

<!--
FEATURE BLOCK TEMPLATE — copy this for each new feature:

### Feature: {feature-name}

| Field | Value |
|-------|-------|
| **Created** | {date} |
| **Description** | {one-line description} |
| **AIDLC Docs Path** | `aidlc-docs\{feature-name}\` |
| **AIDLC Status** | Inception In Progress / Inception Complete / Construction In Progress / Testing / Complete |
| **Last Active** | {date} |

#### AIDLC Inception Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | — | — |
| Reverse Engineering | Shared / Skipped | `aidlc-docs\reverse-engineering\` |
| Requirements Analysis | — | `aidlc-docs\{feature-name}\inception\requirements\` |
| User Stories | Skipped | `aidlc-docs\{feature-name}\inception\user-stories\` |
| Workflow Planning | Complete | `aidlc-docs\{feature-name}\inception\plans\` |
| Application Design | Skipped | `aidlc-docs\{feature-name}\inception\application-design\` |
| Units Generation | Skipped | `aidlc-docs\{feature-name}\inception\units-generation\` |

**Stage Status Values**: `—` · `In Progress` · `Complete` · `Skipped`

#### Unit → RePIT Mapping

| # | AIDLC Unit | RePIT Document | Task Workspace | Status | Branch(es) |
|---|-----------|----------------|----------------|--------|------------|
| — | — | — | — | — | — |

**Unit Status**: `Pending` · `In Progress` · `Complete` · `Blocked`
-->

---

## Active Extensions

| Extension | Type | Status |
|-----------|------|--------|
| Looper (Construction) | Opt-in | Presented at Requirements Analysis per feature |
| Security Baseline | Opt-in | Asked per feature at Requirements Analysis |
| Property-Based Testing | Opt-in | Asked per feature at Requirements Analysis |
| Resiliency Baseline | Opt-in | Asked per feature at Requirements Analysis |
