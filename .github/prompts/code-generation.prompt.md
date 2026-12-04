---
description: 'AIDLC Code Generation stage (Path A), per unit (Copilot adaptation)'
mode: 'agent'
---

Unit: `${input:unitName:Unit name, from aidlc-docs\{feature}\inception\units-generation\unit-of-work.md}`

Follow #file:../../.aidlc-rule-details/construction/code-generation.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**Only run this if the feature is on Path A** (Looper not opted in) — check `bridge-docs\bridge-config.md`. If Looper is opted in for this feature, code generation happens via `/looper-plan` + `/looper-implement` instead; do not run this prompt for that feature.

**Path substitution**: documentation output paths `aidlc-docs/construction/{unit-name}/code/...` mean `aidlc-docs\{feature-name}\construction\{unit-name}\code\...` here. **Application code** goes to `AIDLC-{feature-name}\{repo}\` per #file:../../CLAUDE.md's Repo Setup section — never into `aidlc-docs\`.

**Before this stage can run**: Repo Setup must be complete for the feature (repos cloned into `AIDLC-{feature-name}\`, on the correct release branch — see `CLAUDE.md`'s "Repo Setup (ALWAYS — before Code Generation)"). If that hasn't happened yet, do it first.

**Two-part stage** — do not collapse the gates: Part 1 (Planning, ending in explicit approval of the unit code generation plan) then Part 2 (Generation, executing the plan step by step with checkboxes, ending in explicit approval of the generated code).

**After this unit's code generation is approved**: update `bridge-docs\bridge-config.md`'s unit status, and optionally run `/knowledge-base-update` for this unit (there's no automatic trigger in Copilot).
