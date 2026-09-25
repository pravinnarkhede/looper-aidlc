# Unit of Work Plan — CRB-11774

**Stage**: Inception → Units Generation (Part 1: Planning)
**Created**: 2026-09-21T07:29:32Z
**Input**: `inception/application-design/` (5 artifacts), `requirements.md` (incl. §11 A-3 narrowing)
**Output path**: `inception/units-generation/` (per CLAUDE.md, which is authoritative over the rule file's bare path)

> **STATUS: Part 1 COMPLETE.** User replied *"go with recommendations"* on 2026-09-21 — all four recommendations accepted: **U-Q1 = A**, **U-Q2 = B**, **U-Q3 = B**, **U-Q4 = B**. Part 2 generation executed; artifacts listed in §4.

---

## 0. Context

Scope is one repo (`golfler_asp_2`), three files, no new classes, no schema change. This is a **monolith module decomposition**, not a service decomposition — units here are *work packages that map to Looper RePIT phases*, not independently deployable services.

No User Stories stage was run (skipped at Workflow Planning), so `unit-of-work-story-map.md` maps **requirements N-1…N-4 and acceptance criteria** to units instead of stories.

### Candidate units carried from Application Design §9

| Unit | Content | File(s) | Risk |
|---|---|---|---|
| **U1** | N-1 — reject divergent combo rows on import | `FoodBeverage.cs` | Low |
| **U2** | N-2 — re-cost open events on price change (2 call sites) | `FoodBeverage.cs` | Low |
| **U3** | N-3 + N-4 — combo money correction | `EventProducts.cs`, `FoodOrder.cs` | **Medium — carries nearly all the risk** |
| **U4** | FR-4 — detection SQL + Jira comment | none (deliverable) | None |

---

## 1. Plan (executes after answers)

### 1.1 Analyse context
- [x] Re-read `application-design/application-design.md` §3 (components), §5 (behaviour changes), §7 (open items), §9 (proposed units)
- [x] Re-read `requirements.md` §11 A-3 (narrowed requirement set N-1…N-4) and §9 (acceptance criteria)
- [x] Confirm no unit crosses a repo boundary (expected: all in `golfler_asp_2`)

### 1.2 Mandatory unit artifacts
- [x] Generate `inception/units-generation/unit-of-work.md` — unit definitions, responsibilities, files touched, done-criteria
- [x] Generate `inception/units-generation/unit-of-work-dependency.md` — dependency matrix and build/test ordering
- [x] Generate `inception/units-generation/unit-of-work-story-map.md` — requirement → unit → acceptance criterion traceability (no stories exist; requirements substitute)
- [x] Validate unit boundaries and dependencies
- [x] Confirm every requirement N-1…N-4 and every AC-1…AC-8 is assigned to exactly one owning unit

*Greenfield code-organization strategy: **not applicable** — brownfield, existing structure unchanged.*

### 1.3 Bridge-specific
- [x] Map each unit to a Looper RePIT phase and record it in `bridge-docs/bridge-config.md`
- [x] Record the base branch per unit (`golfler_asp_2` → `release_5_8`)
- [x] Carry open items R1, R2, P1, P2, P3 onto their owning units so they become RePIT tasks, not loose notes

---

## 2. Decomposition Questions

### Question U-Q1 — Unit granularity
U1 and U2 both change `FoodBeverage.cs`, and U2 touches two call sites, one of which is inside the same method U1 modifies.

A) **Keep U1 and U2 separate** — they are independently valuable and independently testable. U2 alone fixes point 2 for existing mismatched combos; U1 alone prevents new ones. Two RePIT phases touching one file sequentially is fine since phases chain off each other's branches.

B) **Merge into one unit** — one file, one phase, one review. Fewer moving parts, but couples a preventative guard to a re-costing trigger that have different risk profiles and different verification needs.

C) **Split differently** — U2's two call sites separated (import vs UI save), since the UI-save half is arguably a separate latent bug rather than part of this ticket.

> **Recommendation: A.** They fail independently, they verify independently, and U2 has standalone customer value even if U1 or U3 slip.


---

### Question U-Q2 — Ordering and independent release
U3 carries the unverified hypothesis (A1/F3) and is gated by AC-8, which needs a QA/staging reproduction. U1 and U2 are not gated by anything.

A) **Sequential, U1 → U2 → U3 → U4, one release** — everything ships together once AC-8 passes. Simplest to track; the whole fix waits on the slowest, riskiest part.

B) **U1 + U2 first as a releasable increment, U3 behind AC-8** — gets the confirmed fixes to customers without waiting on hypothesis validation. U2 alone corrects every already-mismatched combo on an open event.

C) **U3 first** — tackle the riskiest part while attention is on it, ship everything together.

> **Recommendation: B.** U2 rests on a *confirmed* finding (F2) and fixes the reported problem class on its own. U3 rests on an *unverified* one. Coupling them means a wrong hypothesis delays a fix that was never in doubt.


---

### Question U-Q3 — Is U4 (detection SQL) a unit?
U4 ships no code — it is a query plus a Jira comment answering Adam Bailey.

A) **Keep it as a unit / RePIT phase** — it has a deliverable and an acceptance criterion (AC-7), so tracking it as a phase means it does not get forgotten.

B) **Not a unit — do it now, outside the RePIT** — Adam is waiting, it needs no branch, no build and no review. Treating it as a construction phase adds ceremony to a one-line deliverable.

> **Recommendation: B**, with the query produced as part of this Inception output so it is available immediately. AC-7 still tracks it.


---

### Question U-Q4 — Verification-only repos
`golfler_pos_2` and `sgs-cts-angular` are expected to need no change.

A) **One verification unit covering both** — a explicit phase that confirms no change is needed and records the evidence, so "we think it's fine" becomes "we checked".

B) **Fold verification into U3's done-criteria** — no separate unit; U3 is not done until both clients are confirmed unaffected.

C) **Drop them entirely** — accept the Inception finding (E5, A-2) and do not re-verify.

> **Recommendation: B.** It needs doing — R2 is still open and the Angular import entry point was never located — but it does not need its own phase.


---

## 3. After answers

1. Analyse answers for ambiguity; raise follow-ups only if something is genuinely unresolved.
2. Execute §1 and generate the three unit artifacts.
3. Present for approval → then **Bridge Handoff Protocol** (Path B) and `/looper-plan`.


---

## 4. Part 2 — Generation complete

| Artifact | Path |
|---|---|
| Unit definitions | `inception/units-generation/unit-of-work.md` |
| Dependency matrix | `inception/units-generation/unit-of-work-dependency.md` |
| Requirement -> unit map | `inception/units-generation/unit-of-work-story-map.md` |
| Detection SQL (U-Q3 = B deliverable) | `inception/units-generation/combo-integrity-detection.sql` |

**Result**: 3 units (U1, U2, U3) in 2 release increments, plus 1 non-unit deliverable. All in `golfler_asp_2`, 3 files.
