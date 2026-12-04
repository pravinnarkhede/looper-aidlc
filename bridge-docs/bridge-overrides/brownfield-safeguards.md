# Brownfield Safeguards

**Override location**: `bridge-docs\bridge-overrides\` — workspace customisation, survives vendor updates.

Applies to **every** feature that modifies existing code (all profiles). Adapted from the upstream AI-DLC brownfield safeguards, extended for this workspace's multi-repo layout and legacy code.

| Safeguard | When | Where it is recorded |
|---|---|---|
| Blast radius | Code Generation, Part 1 (Planning) | A `## Blast Radius` section inside the unit's code generation plan |
| Test baseline | Before the first code change in each repo | `{FEATURE_ROOT}\construction\{unit-name}\code\test-baseline.md` (for a `bugfix` with no unit, `{FEATURE_ROOT}\construction\code\test-baseline.md`) |
| Post-change validation | Build & Test | A `## Baseline Comparison` section in the build-and-test summary |
| Rollback note | Build & Test | A `## Rollback` section in the build-and-test summary |

---

## 1. Blast radius (planning)

Add a `## Blast Radius` section to the unit code generation plan **before** it is presented for approval. For every file the plan will change:

| File | Repo | Consumers / callers | Test files | Config / schema references | Impact |
|---|---|---|---|---|---|

- **Consumers must include other repos.** Check cross-repo consumers: `golfler_asp_2` ↔ `cc_api_manager` ↔ `cc_membership_portal` ↔ `sgs-cts-angular` ↔ `golfler_pos_2` (shared APIs, DTOs, stored procedures, tables, config keys). Use the read-only stable mirror at `looper-code-artifacts\stable-codebase\` or `aidlc-docs\reverse-engineering\` for the search; never edit the mirror.
- **Impact**: `low` = isolated, no other consumers; `medium` = 2–3 dependents; `high` = cross-cutting, cross-repo, shared contract, or money/ledger path.
- Any `high` row is called out in the plan-approval message so the user sees it before approving. Under profile `bugfix`, a `high` row is also an escalation signal (see `workflow-profiles.md` rule 4).
- State what could **not** be checked (for example a repo not in the stable mirror) instead of implying full coverage.

## 2. Test baseline (before changing code)

Before the first generation step touches a repo, record that repo's current state in `test-baseline.md`:

1. **Build baseline** — run the repo's native build check (same checks the `build-checker` agent uses). Record pass/fail and any pre-existing errors verbatim. Pre-existing failures are recorded, not fixed.
2. **Test baseline** — if the repo has a runnable automated test suite, run it and record: total, passed, failed, skipped, and the command used.
3. **No runnable suite** — if there is none (common in parts of the legacy .NET / WPF / PHP code), write `No runnable automated tests` and rely on the build baseline. Never invent test numbers.
4. **Do not run unbounded or long suites silently.** If a suite is large or needs a database/environment that is not available, say so and ask the user before running or skipping it.

Record the repo, branch, and commit hash the baseline was taken on (relative paths only — never an absolute workspace path).

## 3. Post-change validation (Build & Test)

Re-run the same build and test commands used for the baseline and add a `## Baseline Comparison` section:

| Repo | Baseline (build / tests) | After change | New failures |
|---|---|---|---|

- A failure that was **not** in the baseline is a regression. Fix it, or ask the user to explicitly accept it and record the acceptance in `audit.md`.
- A failure present in the baseline is reported as pre-existing and is not a regression.
- The `build-checker` pass required before marking Build & Test complete is unchanged; this comparison is added to its report.

## 4. Rollback note (Build & Test)

Add a short `## Rollback` section to the build-and-test summary:

- Branch(es) and the commit(s) to revert, per repo.
- Whether any schema, stored procedure, data, or configuration change is reversible, and how.
- Anything that cannot be rolled back by reverting commits (data fixes, external configuration) — stated explicitly.

## Path B (Looper)

Looper's `/looper-plan` and `/looper-implement` are not edited. When invoking `/looper-plan`, pass this file as additional context (same mechanism as AIDLC design artifacts, Bridge Handoff Step 4a) and ask that the RePIT include: the blast-radius analysis in research, a baseline task at the start of Phase 1, and a baseline comparison in the final test phase. The plan owner (the user) approves these like any other RePIT content.
