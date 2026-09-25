# Application Design Plan — CRB-11774

**Stage**: Inception → Application Design (Part 1: Plan + Questions)
**Created**: 2026-09-21T07:29:32Z
**Input**: `inception/requirements/requirements.md` (Final, incl. §11 amendments), `inception/plans/execution-plan.md`

> **Answer the questions in §2 below** by filling each `[Answer]:` tag, then tell me it is ready. `defer` is fine on any question — I will decide and record the assumption. Once answered, §1's checklist executes and produces the design artifacts.

---

## 0. What research changed since Requirements were approved

Two findings, both recorded as amendments in `requirements.md` §11:

**A-1 — there are three combo money paths, not two.** The third is the one that actually writes financial records.

| # | Path | Role | Prorates? | Tax basis |
|---|---|---|---|---|
| **P1** | `EventProducts.cs:810-866` — `refactorProductAmount`, called from `:669` | Event product **display / read** | **Only when `UnitListPrice != UnitPrice`** | Raw component `Price` (18.25 basis) |
| **P2** | `EventProducts.cs:1437-1458` | Event charge **preview / aggregate** | Always | Prorated (17.25 basis) — correct |
| **P3** | `FoodOrder.cs:7551-7578` in `AddInventoryToOrderOnFinalPayment` (`:7472`) | Event finalize **writer** — creates `GF_OrderDetails` + `GF_OrderLineItemTax` | Always | Prorated (17.25 basis) — correct |

P2 and P3 are near-verbatim copies of each other and agree. **P1 is the structural outlier** and is the only one that can tax on 18.25 while totalling on 17.25 — which strengthens hypothesis A1.

**A-2 — the import error contract already exists.** `ProductsController.Import` already returns `Record = { Success, Failure }` with each failure shaped `{ LineNumber, Line, Error }`, and already `continue`s past bad rows. FR-2.1 and NFR-5 are therefore satisfied by existing infrastructure; the work is one more validation case plus its message.

---

## 1. Design Plan (executes after questions are answered)

### 1.1 Analyse context
- [ ] Re-read `requirements.md` FR-1…FR-5, NFR-1…NFR-7, AC-1…AC-8, limitation L1
- [ ] Re-read `execution-plan.md` component relationships and repo sequence
- [ ] Load shared RE context from `aidlc-docs/reverse-engineering/` (architecture, component inventory)
- [ ] Confirm the P1/P2/P3 line ranges against the checked-out release branches (stable mirror is read-only reference; line numbers may drift)

### 1.2 Mandatory artifacts
- [ ] Generate `application-design/components.md` — component definitions and high-level responsibilities
- [ ] Generate `application-design/component-methods.md` — method signatures, inputs/outputs (business rules deferred to the RePIT)
- [ ] Generate `application-design/services.md` — service definitions and orchestration patterns
- [ ] Generate `application-design/component-dependency.md` — dependency matrix, communication patterns, data flow
- [ ] Generate `application-design/application-design.md` — consolidated view of the four documents above
- [ ] Validate design completeness and consistency against every FR and NFR

### 1.3 Design-specific work items
- [ ] Define the **combo allocation component** — the single implementation of the FR-1.1 rule, with its exact contract
- [ ] Specify how P1, P2 and P3 each consume it, and what each stops doing
- [ ] Resolve the FR-1.5 column question (`Price` vs `UnitPrice`) into one stated rule, applied to P2 **and** P3
- [ ] Define the **combo divergence validation component** used by the import path, and where it sits
- [ ] Specify the FR-2.4 error message text
- [ ] Specify the FR-4 detection SQL query shape
- [ ] Map each design element to the FR/AC it satisfies (traceability table)
- [ ] State explicitly which components are *not* changing, and why

### 1.4 Validation
- [ ] Every FR-1…FR-5 traces to at least one component or method
- [ ] Every AC-1…AC-8 traces to something testable in the design
- [ ] NFR-2 (no regression) and NFR-4 (rounding determinism) are structurally guaranteed, not merely intended
- [ ] All Mermaid/ASCII content validated per `common/content-validation.md`

---

## 2. Design Questions — RESOLVED without a second round

The user narrowed the scope and asked for this not to be complex, so D1-D8 were decided rather than sent back. Recorded in `application-design/application-design.md` §6.

| Q | Decision |
|---|---|
| D1 where the allocation rule lives | **No shared component** — de-scoped |
| D2 how far to converge | **Fix C4; align C3/C5 column basis** — minimum that satisfies point 2 |
| D3 `Price` or `UnitPrice` | **`Price`** — preserves observed output exactly |
| D4 where the import guard lives | **Inside `SaveProductOnImport`** — covers both endpoints, reuses existing `Failure` contract |
| D5 component sum definition | **`SUM(Price)`, unweighted** — matches existing proration and the ticket arithmetic |
| D6 combo editor | **No change** — divergence is legitimate and authored there |
| D7 tolerance | **Exact decimal equality** — NFR-1 |
| D8 combos outside events | **Out of scope** |

---

## 3. Finding that reshaped the design

`RecalculateUnclosedEventProduct` (`EventProducts.cs:1385`) already re-costs event products on unclosed events and already handles combos. Both call sites (`FoodBeverage.cs:548` in `SaveProduct`, `:1107` in `SaveProductOnImport`) are gated on `if (taxGroupUpdated)`, and `taxGroupUpdated` is set only on tax-group change (`:503`, `:1077`).

**No price change - by import or by ordinary UI edit - has ever caused unclosed event products to be re-costed.**

That is the confirmed mechanism behind the user's point 2, it does not depend on the unverified A1 hypothesis, and it reduces point 2 to extending one boolean condition in two places.

---

## 4. Artifacts generated

- `application-design/components.md` - C1-C5, plus what is explicitly not changing
- `application-design/component-methods.md` - contracts, guard logic, error text, N-4 column table, traceability
- `application-design/services.md` - existing service arrangement, two orchestration sequences, coordination and the one performance question
- `application-design/component-dependency.md` - dependency matrix, diagrams, data flow, coupling and change isolation
- `application-design/application-design.md` - consolidated view, decisions, open items, proposed units
