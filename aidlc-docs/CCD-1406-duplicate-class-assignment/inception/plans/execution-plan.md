# CCD-1406 — Execution Plan

**Feature**: CCD-1406 — CC | Stability | Check if Duplicate Class assigned to Members
**Stage**: INCEPTION — Workflow Planning
**Generated**: 2026-09-21T14:30:00Z
**Construction Path**: **Path B — Looper RePIT** (Q7 = A)

---

## 1. Detailed Analysis Summary

### Transformation Scope (Brownfield)

| Aspect | Assessment |
|---|---|
| **Transformation type** | **Single component change** — not architectural, not infrastructure |
| **Primary change** | Replace payload-sourced duplicate validation with a database-sourced check in `PosApi.Controllers.CustomerClassTypeController.AddClassTypes` |
| **Related components** | None requiring change. All other callers benefit without modification. |
| **Deployment model** | Unchanged — existing IIS/ASP.NET deployment of `golfler_asp_2` |

### Change Impact Assessment

| Impact area | Y/N | Description |
|---|---|---|
| **User-facing changes** | **Yes (indirect)** | No UI change, but a new rejection path becomes reachable. Users saving twice on an unrefreshed POS screen will now see *"Membership already has the active class..."* where the screen previously appeared to succeed. This is the accepted trade-off from leaving the client unfixed. |
| **Structural changes** | No | No new classes, services, or component boundaries |
| **Data model changes** | No | No schema change, no migration, no new index (DB constraint explicitly out of scope per Q2 = A) |
| **API changes** | No | Request and response shapes unchanged. Rejection uses the existing `Response { Status, Message, Record }` envelope already returned by nine other guards in the same method. |
| **NFR impact** | Minor | One additional indexed read per request (see NFR-2). No latency regression expected on a path already issuing several queries per entry. |

### Component Relationships

- **Primary component**: `golfler_asp_2` → `PosApi/Controllers/CustomerClassTypeController.cs` (method `AddClassTypes`, line 103)
- **Data components** (read/write, unchanged structurally): `GF_CustomerClassType`, `GF_MembershipRecurringBillingItem`
- **Dependent components** (callers — benefit, no change required):
  - `golfler_pos_2` — WPF POS app (the client that triggered the incident)
  - `sgs-cts-angular` — web client
  - `cc_membership_portal` — member portal
- **Supporting components**: NLog request logging via `LogHttpRequestAttribute` (unchanged — this is how the bug was diagnosed and must remain usable for recurrence checks)

| Related component | Change type | Change reason | Priority |
|---|---|---|---|
| `golfler_asp_2` / `CustomerClassTypeController` | Minor | Direct — the defect lives here | **Critical** |
| `golfler_pos_2` | **None** | Stale-ID defect knowingly deferred (Q2 = A / Q5 = A) | Deferred to follow-up ticket |
| `sgs-cts-angular`, `cc_membership_portal` | **None** | Protected automatically by the server-side fix | — |

### Risk Assessment

| Dimension | Rating | Rationale |
|---|---|---|
| **Risk level** | **Medium** | The change itself is small and isolated, but it sits inside a ~500-line method carrying nine other validation rules and the full insert/billing/ledger path. The risk is regression in neighbouring logic, not in the new check. |
| **Rollback complexity** | **Easy** | Single-commit revert. No schema change, no data migration, no contract change. |
| **Testing complexity** | **Moderate** | The new rule is trivially testable via API replay (AC-1/AC-2), but AC-3 and AC-4 require exercising nine existing validations plus the legitimate re-assignment-after-expiry case to prove no regression. |

**Why not Low**: a false positive in the new check would block legitimate membership sales at the point of sale — a revenue-path failure. AC-3 exists specifically to guard this.

---

## 2. Workflow Visualization

```mermaid
flowchart TD
    Start(["User Request"])

    subgraph INCEPTION["INCEPTION PHASE"]
        WD["Workspace Detection<br/><b>COMPLETED</b>"]
        RE["Reverse Engineering<br/><b>SKIPPED</b>"]
        RA["Requirements Analysis<br/><b>COMPLETED</b>"]
        US["User Stories<br/><b>SKIP</b>"]
        WP["Workflow Planning<br/><b>IN PROGRESS</b>"]
        AD["Application Design<br/><b>SKIP</b>"]
        UG["Units Generation<br/><b>SKIP</b>"]
    end

    subgraph CONSTRUCTION["CONSTRUCTION PHASE - Path B Looper"]
        FD["Functional Design<br/><b>SKIP</b>"]
        NFRA["NFR Requirements<br/><b>SKIP</b>"]
        NFRD["NFR Design<br/><b>SKIP</b>"]
        ID["Infrastructure Design<br/><b>SKIP</b>"]
        LP["Looper Plan RePIT<br/><b>EXECUTE</b>"]
        LI["Looper Implement<br/><b>EXECUTE</b>"]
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
    OPS --> End(["Complete"])

    style WD fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style RA fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style WP fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style LP fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style LI fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style BT fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style RE fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style US fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style AD fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style UG fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style FD fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style NFRA fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style NFRD fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style ID fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style OPS fill:#FFF59D,stroke:#F57F17,stroke-width:2px,color:#000
    style Start fill:#CE93D8,stroke:#6A1B9A,stroke-width:3px,color:#000
    style End fill:#CE93D8,stroke:#6A1B9A,stroke-width:3px,color:#000

    linkStyle default stroke:#333,stroke-width:2px
```

### Text Alternative (always included per content-validation rules)

```
INCEPTION PHASE
  Workspace Detection ........ COMPLETED
  Reverse Engineering ........ SKIPPED  (shared artifacts exist, 2026-06-10)
  Requirements Analysis ...... COMPLETED (approved 2026-09-21)
  User Stories ............... SKIP
  Workflow Planning .......... IN PROGRESS
  Application Design ......... SKIP
  Units Generation ........... SKIP

CONSTRUCTION PHASE  (Path B - Looper replaces AIDLC Code Generation)
  Functional Design .......... SKIP
  NFR Requirements ........... SKIP
  NFR Design ................. SKIP
  Infrastructure Design ...... SKIP
  /looper-plan  (RePIT) ...... EXECUTE
  /looper-implement .......... EXECUTE
  Build and Test ............. EXECUTE

OPERATIONS PHASE
  Operations ................. PLACEHOLDER
```

---

## 3. Phases to Execute

### INCEPTION PHASE

- [x] **Workspace Detection** — COMPLETED
- [x] **Reverse Engineering** — SKIPPED
  - **Rationale**: Shared artifacts already exist at `aidlc-docs\reverse-engineering\` (2026-06-10, 9 documents) and are current for this codebase. Per the shared-RE rule they are loaded as context rather than regenerated.
- [x] **Requirements Analysis** — COMPLETED (approved)
- [x] **User Stories** — **SKIP**
  - **Rationale**: Workflow Planning rule 3.1 explicitly lists *"Bug fix with clear reproduction"* as a skip condition. There is no new user-facing capability, no new persona, and no acceptance criteria that stories would add beyond AC-1..AC-7 already in `requirements.md`. The one user-visible consequence (the new repeating error) is already documented as an accepted trade-off.
- [x] **Workflow Planning** — IN PROGRESS (this document)
- [ ] **Application Design** — **SKIP**
  - **Rationale**: Rule 3.2 skip conditions all apply — the change is entirely within an existing component boundary, introduces no new components, services, or methods, and the business rule is already fully specified in FR-2 (same `CustomerId` + `ClassTypeId` + `EffectiveDate`, row active). There is no design decision left to make.
- [ ] **Units Generation** — **SKIP**
  - **Rationale**: Rule 3.3 skip conditions apply — simple logic change, one repo, one method, no new data models, no API changes, no state management, no IaC. Rule 3.3's execute conditions (multiple packages, new endpoints, complex algorithms) are all absent.
  - **Path B consequence**: with Units Generation skipped, the feature maps to a **single AIDLC unit**, which becomes the RePIT's phase structure. See §5.

### CONSTRUCTION PHASE — Path B (Looper)

- [ ] **Functional Design** — **SKIP**
  - **Rationale**: `requirements.md` already specifies the change at line-number precision (FR-1 names the exact faulty line; FR-5 enumerates all nine rules that must not regress). No further component specification would add information.
- [ ] **NFR Requirements** — **SKIP**
  - **Rationale**: NFR-1..NFR-6 are already captured in `requirements.md`. No new performance, security, or scalability requirement is introduced. Security, Resiliency and PBT extensions were all opted out (Q8/Q9/Q10).
- [ ] **NFR Design** — **SKIP**
  - **Rationale**: No NFR requiring an implementation design. NFR-2 (query cost) is a one-line implementation note, not a design problem.
- [ ] **Infrastructure Design** — **SKIP**
  - **Rationale**: No deployment, environment, or infrastructure change. Existing `golfler_asp_2` deployment is unchanged.
- [ ] **`/looper-plan` (RePIT creation)** — **EXECUTE**
  - **Rationale**: Path B replaces AIDLC Code Generation. The RePIT becomes the authoritative implementation plan, with AIDLC artifacts passed as context to reduce its research step.
- [ ] **`/looper-implement`** — **EXECUTE**
  - **Rationale**: Executes the RePIT phase by phase with git branching, commits and push per phase.
- [ ] **Build and Test** — **EXECUTE (ALWAYS)**
  - **Rationale**: Verify `golfler_asp_2` compiles via the `build-checker` agent, and execute AC-1..AC-7. AC-3 and AC-4 (no regression) carry the real testing weight here.

### OPERATIONS PHASE

- [ ] **Operations** — PLACEHOLDER
  - **Rationale**: Future deployment and monitoring workflows; not implemented in this bridge.

---

## 4. Module Coordination

**Not applicable.** Single module (`golfler_asp_2`), single method. No update sequencing, no cross-package version coordination, no parallelisation opportunity.

The three client repos are **Reference / out-of-scope** — they are not modified, and need no coordinated release because the API contract is unchanged (NFR-3).

---

## 5. Proposed RePIT Phase Structure (Path B)

Units Generation is skipped, so the feature is one AIDLC unit. The RePIT phase split is driven instead by **FR-7 (verify the deployed CC16 build)**, whose sequencing is clarification question **C2 — still unanswered**.

| If C2 = | RePIT structure |
|---|---|
| **A** — blocking gate | Verification happens **before** `/looper-plan`. RePIT is then a **single phase**: the fix. |
| **B** — first task in Construction | RePIT has **two phases**: Phase 1 verify build/branch and confirm line references; Phase 2 implement the fix. |
| **C** — informational | RePIT is a **single phase**: the fix, proceeding against `release_5_8`. |

**Recommendation: C2 = B.** It honours the "verify first" intent of Q6 = A without stalling the workflow, and makes the verification an auditable RePIT task with a recorded outcome rather than an informal side-check. It also naturally gates the fix behind confirmation that the line references in `requirements.md` hold on the branch actually being patched.

**This must be settled before `/looper-plan` runs**, since it determines the RePIT's phase count.

---

## 6. Estimated Timeline

| Stage | Estimate |
|---|---|
| Workflow Planning approval | — (now) |
| `/looper-plan` (RePIT creation) | Short — AIDLC artifacts supply most of the research |
| `/looper-implement` — verification phase (if C2 = B) | Short |
| `/looper-implement` — fix phase | Short — single method, targeted change |
| Build and Test (AC-1..AC-7) | **Longest step** — regression coverage of nine existing rules dominates |

- **Total Inception stages remaining**: 0 (Application Design and Units Generation both skipped)
- **Total Construction stages**: 3 (`/looper-plan`, `/looper-implement`, Build and Test)

> Durations are deliberately given as relative effort, not hours — the effort is dominated by regression testing, which depends on available test data and environment access rather than on implementation size.

---

## 7. Success Criteria

**Primary goal**: `POST /CustomerClassType/AddClassTypes` can no longer create a duplicate
`GF_CustomerClassType` row for the same customer, class type and effective date — regardless of
which client sends the request or how stale its local state is.

### Key Deliverables

1. Modified `CustomerClassTypeController.AddClassTypes` with database-sourced duplicate detection (FR-1, FR-2)
2. Rejection via the existing `Response` envelope, naming the class (FR-3, FR-4)
3. Confirmation of the deployed CC16 branch/build (FR-7)
4. RePIT document recording the implementation, published per the Plan Publishing rule
5. Build & Test report including the `build-checker` result for `golfler_asp_2`

### Quality Gates

| Gate | Criterion |
|---|---|
| **G1** | AC-1 — second identical request rejected, no second row |
| **G2** | AC-2 — the original logged incident payloads no longer reproduce |
| **G3** | **AC-3 — legitimate assignments still succeed**, including re-assignment after expiry. *The highest-risk gate: a false positive here blocks membership sales at the point of sale.* |
| **G4** | AC-4 — all nine existing validation rules still fire with their exact current messages |
| **G5** | AC-5 — update path (`ID != null`) unaffected |
| **G6** | AC-6 — rejection verifiable by direct HTTP call, no POS client involved |
| **G7** | `build-checker` reports `golfler_asp_2` ✅ PASS |

### Integration Testing

Because the API contract is unchanged (NFR-3), no client-side integration work is required. Verification is at the API layer (G6), which also proves FR-6 — that all three client applications are protected without a release.

### Operational Readiness

Existing NLog request logging via `LogHttpRequestAttribute` is retained unchanged (NFR-5), so any recurrence remains diagnosable from logs alone — the same method by which this bug was originally traced.

---

## 8. Known Open Item Carried Into Construction

**C2 (FR-7 sequencing) is unanswered.** It does not block Workflow Planning or any Inception stage,
but it determines the RePIT phase count (§5) and therefore must be settled before `/looper-plan`.
