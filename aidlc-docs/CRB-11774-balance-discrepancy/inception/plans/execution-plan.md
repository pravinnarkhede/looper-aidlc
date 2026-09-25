# Execution Plan — CRB-11774

**Feature**: CRB-11774 — Event balance discrepancy from combo price / component-sum divergence
**Created**: 2026-09-21T07:29:32Z
**Construction Path**: **Path B — Looper (Bridge Handoff Protocol)**

---

## 1. Detailed Analysis Summary

### 1.1 Transformation Scope (Brownfield)

| Aspect | Assessment |
|---|---|
| **Transformation Type** | **Single-component logic correction**, not an architectural transformation |
| **Primary Changes** | (a) unify combo discount allocation so every code path prorates identically, including tax; (b) add state-based import rejection for divergent combo rows |
| **Related Components** | `PosApi` inventory import pipeline, `PosApi` event product/finalize pipeline, CCOnline import error surfacing |
| **Infrastructure Changes** | None |
| **Deployment Model Changes** | None |

### 1.2 Change Impact Assessment

| Impact Area | Yes/No | Description |
|---|---|---|
| **User-facing changes** | **Yes (minor)** | Operators see a new import rejection message for divergent combo rows. No new screens or workflows. |
| **Structural changes** | **No** | No new services or architectural boundaries. A shared allocation helper may be extracted, which is a refactor within `PosApi`. |
| **Data model changes** | **No** | No schema change to `GF_InventoryCombo` / `GF_InventoryComboDetail` (NFR-3). Existing rows are not rewritten (FR-3.1). |
| **API changes** | **Yes (behavioural, non-breaking)** | Both import endpoints gain a new per-row rejection reason in the existing result payload. No contract shape change. |
| **NFR impact** | **Yes** | Financial exactness (NFR-1), rounding determinism (NFR-4), no-regression on matched combos (NFR-2). No performance, security, or scalability impact. |

### 1.3 Component Relationships

```
Primary Component
  golfler_asp_2 / PosApi
    +- Models/EventProducts.cs          <- combo money: TWO divergent paths, must converge
    |    +- refactorProductAmount            (:810-866)   [FR-1.3, FR-1.4]
    |    +- event finalize combo block       (:1437-1458) [FR-1.1, FR-1.5]
    +- Models/FoodBeverage.cs
    |    +- SaveProductOnImport              (:724)       [FR-2 - shared write path]
    +- Controllers/InventoryManagement/ProductsController.cs
         +- Import                           (:240)       [FR-2.2]
         +- ImportInventoryWithModifierV2    (:674)       [FR-2.2]

Shared Component
  golfler_asp_2 / GolflerDataModel
    +- Models/GF_InventoryComboDetail.cs     Price, UnitPrice  [FR-1.5 - basis inconsistency]

Dependent Components
  sgs-cts-angular    -> consumes import result payload; owns setup-combo editor  [FR-5.2]
  golfler_pos_2      -> consumes combo money from PosApi; no local proration     [FR-5.3]

Supporting Components
  none - no monitoring, logging or deployment changes
```

| Component | Change Type | Change Reason | Priority |
|---|---|---|---|
| `PosApi/Models/EventProducts.cs` | **Major** | Two combo money paths must be reconciled; tax basis corrected | **Critical** |
| `PosApi/Models/FoodBeverage.cs` | **Minor** | Add combo divergence guard to the shared import write path | **Critical** |
| `PosApi/Controllers/InventoryManagement/ProductsController.cs` | **Minor** | Surface per-row rejection from both endpoints | **Important** |
| `GolflerDataModel/Models/GF_InventoryComboDetail.cs` | **None expected** | Read-only; the `Price`/`UnitPrice` fix is in consumers, not the entity | — |
| `sgs-cts-angular` | **Minor / Configuration-only** | Display the new rejection; import entry point not yet located (R2) | **Important** |
| `golfler_pos_2` | **None expected** | Verification only — no local proration arithmetic found | **Optional** |

### 1.4 Risk Assessment

| Dimension | Rating | Reasoning |
|---|---|---|
| **Overall Risk Level** | **High** | Production-critical financial arithmetic, and the root cause is an adopted hypothesis rather than a verified fact (R1) |
| **Rollback Complexity** | **Easy** | Isolated code change on feature branches, no schema migration, no data rewrite — revert restores prior behaviour exactly |
| **Testing Complexity** | **Complex** | No database access (Q6 = C), so the defining scenario cannot be reproduced from production data; verification depends on a QA/staging reconstruction |

**What drives the High rating** is not the size of the change — it is small and reversible — but the verification gap. Two specific unknowns:

- **R1** — assumption A1 (the $2.50 originates in `refactorProductAmount`) is unverified and cannot be verified before implementation. If it is wrong, the delivered fix may not close the reported gap. **Mitigation**: AC-8 makes reproducing event #12518 in QA/staging a gate on sign-off, so a wrong hypothesis surfaces before release rather than after.
- **R2** — the inventory bulk-import entry point in `sgs-cts-angular` has not been located. **Mitigation**: first task of Looper research; if no Angular import screen exists, FR-5.2 reduces to confirming the API-level error reaches whatever surface does trigger imports.

---

## 2. Workflow Visualization

```mermaid
flowchart TD
    Start(["CRB-11774"])

    subgraph INCEPTION["INCEPTION PHASE"]
        WD["Workspace Detection<br/><b>COMPLETED</b>"]
        RE["Reverse Engineering<br/><b>SKIPPED - shared artifacts</b>"]
        RA["Requirements Analysis<br/><b>COMPLETED</b>"]
        US["User Stories<br/><b>SKIP</b>"]
        WP["Workflow Planning<br/><b>COMPLETED</b>"]
        AD["Application Design<br/><b>EXECUTE</b>"]
        UG["Units Generation<br/><b>EXECUTE</b>"]
    end

    subgraph CONSTRUCTION["CONSTRUCTION PHASE - Path B Looper"]
        FD["Functional Design<br/><b>SKIP - RePIT covers it</b>"]
        NFRA["NFR Requirements<br/><b>SKIP</b>"]
        NFRD["NFR Design<br/><b>SKIP</b>"]
        ID["Infrastructure Design<br/><b>SKIP</b>"]
        LP["looper-plan RePIT<br/><b>EXECUTE</b>"]
        LI["looper-implement<br/><b>EXECUTE</b>"]
        BT["Build and Test<br/><b>EXECUTE</b>"]
    end

    subgraph OPERATIONS["OPERATIONS PHASE"]
        OPS["Operations<br/><b>PLACEHOLDER</b>"]
    end

    Start --> WD
    WD --> RE
    RE --> RA
    RA --> US
    US --> WP
    WP --> AD
    AD --> UG
    UG --> LP
    LP --> LI
    LI --> BT
    BT --> OPS
    OPS --> Finish(["Complete"])

    style WD fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style RA fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style WP fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style LP fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style LI fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style BT fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style AD fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style UG fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style RE fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style US fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style FD fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style NFRA fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style NFRD fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style ID fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style OPS fill:#FFF59D,stroke:#F57F17,stroke-width:2px,color:#000
    style Start fill:#CE93D8,stroke:#6A1B9A,stroke-width:3px,color:#000
    style Finish fill:#CE93D8,stroke:#6A1B9A,stroke-width:3px,color:#000

    linkStyle default stroke:#333,stroke-width:2px
```

### Text alternative (always included)

```
CRB-11774
  INCEPTION
    Workspace Detection ....... COMPLETED
    Reverse Engineering ....... SKIPPED   (shared artifacts, 2026-06-10)
    Requirements Analysis ..... COMPLETED
    User Stories .............. SKIP
    Workflow Planning ......... COMPLETED
    Application Design ........ EXECUTE
    Units Generation .......... EXECUTE
  CONSTRUCTION (Path B - Looper)
    Functional Design ......... SKIP      (RePIT covers detailed design)
    NFR Requirements .......... SKIP
    NFR Design ................ SKIP
    Infrastructure Design ..... SKIP
    /looper-plan (RePIT) ...... EXECUTE   (replaces AIDLC Code Generation)
    /looper-implement ......... EXECUTE
    Build and Test ............ EXECUTE   (+ build-checker agent)
  OPERATIONS
    Operations ................ PLACEHOLDER
```

---

## 3. Phases to Execute

### INCEPTION PHASE

- [x] **Workspace Detection** — COMPLETED
- [x] **Reverse Engineering** — SKIPPED
  - **Rationale**: shared artifacts at `aidlc-docs\reverse-engineering\` (2026-06-10) are current for this codebase; no re-scan warranted for a localised bug fix.
- [x] **Requirements Analysis** — COMPLETED
  - 16 questions answered (14 initial + follow-up Q11, Q12). Output: `inception\requirements\requirements.md`.
- [ ] **User Stories** — **SKIP**
  - **Rationale**: bug fix with a clear reproduction and no new user-facing capability. Single actor (course operator), no new personas, no new journeys. The only UX delta is one import error message, already specified as FR-2.1/FR-2.4. Acceptance criteria are captured directly in `requirements.md` §9.
- [x] **Workflow Planning** — COMPLETED (this document)
- [ ] **Application Design** — **EXECUTE**
  - **Rationale**: the core of this fix is deciding *where the single combo allocation rule lives* and making two currently divergent code paths consume it. That is a component/method design decision, not a mechanical edit. Also needs to specify the import validation component and its error contract. Meets the "component methods and business rules need definition" trigger.
- [ ] **Units Generation** — **EXECUTE**
  - **Rationale**: three repos, two distinct concerns (allocation correction vs import guard) that are separately testable and separately shippable, plus a documentation/SQL deliverable. Meets the "multiple packages require changes" and "complex business logic" triggers. Units map 1:1 to Looper RePIT phases.

### CONSTRUCTION PHASE — Path B (Looper)

- [ ] **Functional Design** — **SKIP**
  - **Rationale**: Looper is opted in. The RePIT document produced by `/looper-plan` is the authoritative detailed design, and duplicating it as an AIDLC functional-design artifact would create two sources of truth for the same decisions.
- [ ] **NFR Requirements** — **SKIP**
  - **Rationale**: NFRs are already enumerated in `requirements.md` §5 and are constraints on existing behaviour (exactness, determinism, no regression) rather than new NFR capabilities needing their own assessment.
- [ ] **NFR Design** — **SKIP**
  - **Rationale**: no new performance, security, scalability or observability design is introduced. All three NFR-bearing extensions were declined.
- [ ] **Infrastructure Design** — **SKIP**
  - **Rationale**: no deployment, environment or infrastructure change. Code-only fix on existing release branches.
- [ ] **`/looper-plan` → RePIT** — **EXECUTE** (replaces AIDLC Code Generation)
  - **Rationale**: Looper opted in at Requirements Analysis. AIDLC design artifacts are passed as context to compress Looper's research step.
- [ ] **`/looper-implement`** — **EXECUTE**
  - **Rationale**: phase-by-phase implementation, one AIDLC unit per RePIT phase, commit + push per phase.
- [ ] **Build and Test** — **EXECUTE** (always)
  - **Rationale**: cross-unit integration test instructions, plus the `build-checker` agent against `RePIT-AIDLC-CRB-11774-balance-discrepancy-E1\` to confirm every touched repo compiles before status moves to Complete.

### OPERATIONS PHASE

- [ ] **Operations** — PLACEHOLDER

---

## 4. Module Update Strategy (Multi-Repo Coordination)

### 4.1 Dependency analysis

| Repo | Depends on | Depended on by | Build/runtime coupling |
|---|---|---|---|
| `golfler_asp_2` (PosApi) | — | `sgs-cts-angular`, `golfler_pos_2` | Runtime only, via PosApi HTTP contract |
| `sgs-cts-angular` | PosApi contract | — | Runtime; consumes import result payload |
| `golfler_pos_2` | PosApi contract | — | Runtime; consumes combo money server-side |

No build-time coupling exists between the three repos — each builds independently. Coordination is therefore about **contract ordering**, not build ordering.

### 4.2 Strategy

- **Update Approach**: **Sequential** (backend first), with the two clients able to proceed in parallel once the contract is fixed.
- **Critical Path**: `golfler_asp_2`. Both the allocation correction and the import rejection contract originate there; neither client can be finished before the payload shape is settled.
- **Coordination Points**: the per-row import rejection field in the import result payload — the single shared contract touched by this change.
- **Testing Checkpoints**: (1) allocation unit tests green in `golfler_asp_2` before any client work; (2) import rejection reproducible via API before Angular work; (3) `build-checker` across all present repos before Build & Test closes.
- **Rollback Strategy**: each phase is its own branch and its own push. Reverting is per-repo and per-phase with no ordering constraint, because no schema or data migration is involved. If the backend phase is reverted, the Angular change degrades to displaying an error that simply never arrives.

### 4.3 Recommended sequence

| Order | Repo | Change scope | Reason |
|---|---|---|---|
| 1 | `golfler_asp_2` | **Minor** (behavioural, non-breaking) | Critical path — owns both the defect and the new contract |
| 2 | `sgs-cts-angular` | **Patch / Configuration-only** | Depends on the payload settled in step 1; entry point must be located first (R2) |
| 3 | `golfler_pos_2` | **None expected** | Verification only; drops out of scope if research confirms no local proration |

---

## 5. Estimated Timeline

| Metric | Value |
|---|---|
| **Inception stages remaining** | 2 (Application Design, Units Generation) |
| **Construction phases** | 2–3, depending on whether `golfler_pos_2` needs a change |
| **Total remaining stages** | 5–6 |
| **Estimated duration** | **Inception**: same session. **Construction**: 2–4 working days of implementation, dominated by the QA/staging reconstruction required by AC-8 rather than by coding. |

The AC-8 verification step is the schedule driver, not the code. Because there is no database access, someone must build a reproduction of the 17.25 / 18.25 combo against a real event before the fix can be signed off.

---

## 6. Success Criteria

**Primary Goal**: Event charges, event charge receipts and applied amounts agree to the cent for events containing combo items, and bulk import can no longer introduce a combo pricing divergence silently.

**Key Deliverables**

1. Single combo discount allocation rule, used by every combo money path in `PosApi`, with tax computed on prorated amounts (FR-1).
2. State-based import rejection of divergent combo rows, on both import endpoints, with an actionable message (FR-2).
3. One-off SQL query identifying mismatched combos, posted to CRB-11774 with results for Adam Bailey (FR-4).
4. Unit tests covering the ticket's exact case (17.25 combo / 2.25 + 2.25 + 5.25 + 8.50 components) and the no-divergence regression case.
5. A written record of limitation L1 and the AC-8 verification outcome.

**Quality Gates**

| Gate | Requirement |
|---|---|
| G1 | All 9 acceptance criteria in `requirements.md` §9 pass |
| G2 | `build-checker` reports PASS for every present repo under `RePIT-AIDLC-CRB-11774-balance-discrepancy-E1\` |
| G3 | **AC-8** — assumption A1 validated against a reproduction of event #12518. If A1 is disproved, requirements are revisited; the fix is **not** declared complete on a disproved hypothesis. |
| G4 | NFR-2 — combos with price equal to component sum produce byte-identical order details before and after |
| G5 | Integration testing — combo sale verified end-to-end across PosApi and at least one client surface |

---

## 7. Deviations From Default AIDLC Flow

Recorded so they are visible rather than implicit:

| Deviation | Reason |
|---|---|
| User Stories skipped | Bug fix, no new user-facing capability |
| All four Construction design stages skipped | Looper opted in; the RePIT is the authoritative detailed design |
| Code Generation replaced by `/looper-plan` + `/looper-implement` | Bridge Handoff Protocol, Path B |
| No property-based tests despite a money-allocation invariant | User declined the extension after the invariant was described |
| Root cause adopted rather than verified | Database access declined (Q6 = C); carried as R1 and gated by AC-8 |
