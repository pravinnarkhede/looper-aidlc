---
description: 'AIDLC Application Design stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/application-design.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here (e.g. `aidlc-docs/inception/application-design/components.md` → `aidlc-docs\{feature-name}\inception\application-design\components.md`). `{feature-name}` is the active feature from `CLAUDE.md`'s Feature Context section.

**Gate**: wait for explicit approval of the design plan's `[Answer]:` questions before generating artifacts, and explicit approval of the generated design before marking the stage complete.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Record significant design choices as ADRs in `decisions.md` per #file:../../bridge-docs/bridge-overrides/design-decision-records.md (options block with pros / cons / reversibility; Alternatives Rejected is mandatory), or state "No significant decision" with the reason.
