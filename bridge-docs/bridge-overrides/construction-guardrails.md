# Construction Guardrails

**Override location**: `bridge-docs\bridge-overrides\` — workspace customisation, survives vendor updates.

Adapted from the upstream AI-DLC Construction stages. Three guardrails: test depth by profile, a design-stage constraint, and Code Generation rules.

---

## 1. Test depth by profile (Build & Test)

`construction\build-and-test.md` generates a full set of test-instruction files. Scale it to the profile (soft guideline — add a test type at any level when the context demands it, for example a money or security change under `bugfix`).

| Profile | Test strategy | Files written in `{FEATURE_ROOT}\construction\build-and-test\` |
|---|---|---|
| `bugfix` | Minimal | `build-instructions.md`, the summary, and a regression note naming the test that reproduces the bug. No integration/performance/security files unless the change touches a shared contract, money, or security. |
| `standard` | Standard | The above, plus `integration-test-instructions.md` (key boundary and cross-unit/cross-repo interaction tests). |
| `full` | Comprehensive | The above, plus `performance-test-instructions.md` (if NFR performance requirements exist), `security-test-instructions.md` (if NFR security requirements exist), and contract tests for any cross-repo boundary. |

Unit tests are always generated per unit during Code Generation, never skipped. Every instruction file states: framework/setup, how to run (commands, flags, filters), expected coverage targets for the strategy level, and test-data/environment needs. The `## Baseline Comparison` and `## Rollback` sections (see `brownfield-safeguards.md`) are written at every level.

## 2. Design-stage constraint (Functional Design, NFR Requirements, NFR Design, Infrastructure Design)

These are **design** stages. Their artifacts describe business logic, domain models, rules, and structure at an architectural level, **not implementation-ready code**.
- Complete function bodies, class implementations, and framework-specific code belong in Code Generation.
- Limit code in design documents to short illustrative snippets or pseudocode.
- If a design document is turning into the implementation, stop and move that detail into the Code Generation plan instead.

## 3. Code Generation guardrails

1. **Never relax a defined target to make a step pass.** Measurable targets from NFR Requirements, NFR Design, and any test-coverage floor are inputs, not suggestions. Do not lower, disable, or work around a threshold in test or build configuration (coverage gates, warning-as-error flags, lint rules, timeouts). If a target cannot be met, surface the gap to the user at the plan or completion gate instead.
2. **Files this work did not create are the user's.** READMEs, licenses, docs, and configuration already in the repo stay as they are. Change one only when the user asks, or when the feature cannot be built without it (for brownfield, the code the feature modifies) — and name the change in the completion message. This work's own notes go in `{FEATURE_ROOT}\construction\{unit-name}\code\`.
3. **Source manifest.** At the end of each unit's Code Generation (before presenting completion), write `{FEATURE_ROOT}\construction\{unit-name}\code\source-manifest.md` (for a `bugfix` with no unit: `{FEATURE_ROOT}\construction\code\source-manifest.md`):

   | Repo | Path (relative to the repo) | Action (created / modified / deleted) | Why |
   |---|---|---|---|

   Include every application-source path the unit changed, including files written by scaffolding or code generators. Use relative paths only. The manifest is checked against `git diff` (per repo, `git -C <repo> diff --name-status <base>..HEAD`) before completion: a changed file missing from the manifest, or a listed file with no change, is fixed first. The manifest also feeds the `knowledge-base-builder`'s diff review and the Blast Radius check.

## Path B (Looper)

`looper-code\` is not edited. When invoking `/looper-plan`, add this file to the context and ask that: the RePIT's final test phase follows the test depth for the active profile; design content stays out of implementation tasks; no phase lowers a coverage or quality target; and each phase's changed-file list is recorded in the RePIT (no separate manifest file is created on Path B).
