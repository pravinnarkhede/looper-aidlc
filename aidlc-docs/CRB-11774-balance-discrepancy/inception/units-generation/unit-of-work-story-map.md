# Requirement → Unit Map — CRB-11774

**Note on this document**: the User Stories stage was skipped at Workflow Planning (bug fix, no new user-facing capability), so there are no stories to map. This document maps **requirements and acceptance criteria** to units instead, serving the same traceability purpose.

---

## 1. Requirements → Units

| Requirement | Description | Unit | Component |
|---|---|---|---|
| **N-1** | Reject bulk-import rows for a COMBO whose price ≠ component sum | **U1** | C1 |
| **N-2** | Re-cost unclosed event products when **price** changes, not only tax group | **U2** | C1, C2 → C3 |
| **N-3** | Event product save must prorate and tax on the prorated amounts | **U3** | C4 |
| **N-4** | Single column basis (`Price`) across the event money paths | **U3** | C3, C5 |
| **FR-4** | One-off detection SQL listing mismatched combos | *deliverable* | — |

Every narrowed requirement is assigned to exactly one owning unit.

---

## 2. Acceptance criteria → Units

| AC | Criterion | Owning unit | Gating? |
|---|---|---|---|
| **AC-1** | Component amounts sum to exactly `combo price × quantity`; charge, receipt and applied amount agree | U3 | — |
| **AC-2** | Tax computed on the prorated basis (17.25), not raw components (18.25) | U3 | — |
| **AC-3** | All three combo money paths agree for identical inputs | U3 | — |
| **AC-4** | Divergent combo import row rejected; batch continues | U1 | — |
| **AC-5** | Matching combo row imports normally | U1 | — |
| **AC-5b** | Limitation L1 demonstrated and documented | U1 | — |
| **AC-6** | No regression — matched combos produce byte-identical order details | U3 | — |
| **AC-7** | Detection SQL posted to CRB-11774 with results | *deliverable* | — |
| **AC-8** | **Hypothesis A1/F3 validated against a reproduction of event #12518** | U3 | **BLOCKING** |
| **AC-9** *(new)* | A price change re-costs event products on unclosed events; an unrelated field change does not; closed events unaffected | U2 | — |

AC-9 is added here because N-2 emerged after the acceptance criteria were written (amendment A-3) and had no criterion of its own.

---

## 3. NFRs → Units

| NFR | Requirement | Units | How it is satisfied |
|---|---|---|---|
| **NFR-1** | Financial exactness — zero residual | U1, U3 | Exact `decimal` comparison in U1; last-component remainder absorption in U3 |
| **NFR-2** | No regression on matched combos | U3 | N-4 is a **no-op** wherever `Price` and `UnitPrice` agree |
| **NFR-3** | No schema change, no row rewriting | all | No migrations; no unit writes `GF_InventoryComboDetail` |
| **NFR-4** | Rounding determinism | U3 | `MidpointRounding.AwayFromZero` at 2 dp preserved unchanged |
| **NFR-5** | Import resilience — batch continues past a bad row | U1 | Existing per-row `continue` and `Failure` contract reused |
| **NFR-6** | Auditability of rejections | U1 | Existing `{ LineNumber, Line, Error }` shape |
| **NFR-7** | Testability of the allocation rule | U3 | Tests target the ticket's exact case directly |

---

## 4. Open items → Units

Carried onto their owning unit so they become RePIT tasks rather than loose notes.

| # | Item | Unit | Type |
|---|---|---|---|
| **R1** | Hypothesis A1/F3 unverified — no database access | **U3** | **Blocking (AC-8)** |
| **R2** | `sgs-cts-angular` inventory import entry point not located | U3 | Verification |
| **P1** | N-2 makes re-costing fire on every price change, incl. every bulk-import row — needs measurement | U2 | Performance |
| **P2** | `refactorProductAmount` `DiscountAmount` now surfaces on every divergent combo — check for double-counting | U3 | Correctness |
| **P3** | `RecalculateUnclosedEventProduct` swallows exceptions; runs far more often under N-2 | U2 | Observability |
| **D3-empirical** | Do `Price` and `UnitPrice` ever actually differ? Settles the column decision with evidence | U2 | Pre-merge check |

---

## 5. Accepted limitations → Units

| # | Limitation | Unit | Verification |
|---|---|---|---|
| **L1** | A deliberately discounted combo can never be bulk-imported again — every row for it fails, including unmodified round-trips and edits to unrelated fields | U1 | **AC-5b** — demonstrated, not discovered |
| **L2** | Events already finalized against a mismatched combo are not detected or corrected; blast radius unmeasured | none | Out of scope by Q12 = A |

---

## 6. Coverage check

| Check | Result |
|---|---|
| Every requirement (N-1…N-4, FR-4) assigned to exactly one owner | ✅ |
| Every acceptance criterion (AC-1…AC-9) assigned | ✅ |
| Every NFR traced to the units that satisfy it | ✅ |
| Every open item (R1, R2, P1, P2, P3, D3-empirical) carried onto a unit | ✅ |
| Every accepted limitation has a verification path or an explicit out-of-scope reason | ✅ |
| No unit crosses a repo boundary | ✅ — all `golfler_asp_2` |
| No orphaned work | ✅ |
