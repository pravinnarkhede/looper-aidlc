---
description: 'AIDLC Functional Design stage, per unit (Copilot adaptation)'
mode: 'agent'
---

Unit: `${input:unitName:Unit name, from aidlc-docs\{feature}\inception\units-generation\unit-of-work.md}`

Follow #file:../../.aidlc-rule-details/construction/functional-design.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every `aidlc-docs/construction/{unit-name}/...` path in that file means `aidlc-docs\{feature-name}\construction\{unit-name}\...` here. `{feature-name}` is the active feature from `CLAUDE.md`'s Feature Context section.

This is Path A (AIDLC-native Construction) only — if the feature opted into Looper, this stage's content is instead produced as part of the RePIT via `/looper-plan`, not run standalone. Check `bridge-docs\bridge-config.md` for which path the feature is on before running this.

**Gate**: wait for explicit approval of the plan's `[Answer]:` questions before generating artifacts, and explicit approval of the generated functional design before marking the stage complete for this unit.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Describe architecture, not implementation-ready code (#file:../../bridge-docs/bridge-overrides/construction-guardrails.md section 2).
- Under the `full` profile, repeat the corner-checklist sweep here (#file:../../bridge-docs/bridge-overrides/requirements-corner-checklist.md).
