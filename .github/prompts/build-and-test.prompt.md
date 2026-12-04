---
description: 'AIDLC Build and Test stage, after all units (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/construction/build-and-test.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**Path substitution**: every `aidlc-docs/construction/build-and-test/...` path means `aidlc-docs\{feature-name}\construction\build-and-test\...` here. `{feature-name}` is the active feature from `CLAUDE.md`'s Feature Context section.

**Run this only after every unit's (Path A) or every phase's (Path B) code is complete.**

**Build verification (replaces the `build-checker` subagent)**: there is no subagent to delegate to. Run each affected repo's native build tool yourself via the terminal — MSBuild for .NET/WPF, `ng build` for Angular, `npm`/`tsc` for React Native, `php -l` for PHP, `gradlew` for Android — against the repos under `AIDLC-{feature-name}\` (Path A) or `RePIT-AIDLC-{feature-name}-E1\` (Path B). Include a pass/fail report per repo in the Build & Test output, matching the format `CLAUDE.md`'s Build & Test sections describe.

Set `bridge-docs\bridge-config.md`'s status to `Testing` before running the build check, and only flip it to `Complete` once every present repo reports ✅ PASS. If any repo fails, keep status at `Testing`, surface the failing repo(s) and error output to the user, and do not mark `Complete` until a re-run passes.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Scale the test-instruction files to the feature's profile (Minimal / Standard / Comprehensive, #file:../../bridge-docs/bridge-overrides/construction-guardrails.md section 1).
- Include `## Baseline Comparison` (re-run the baseline commands; a failure not in the baseline is a regression to fix or explicitly accept) and `## Rollback` per #file:../../bridge-docs/bridge-overrides/brownfield-safeguards.md.
