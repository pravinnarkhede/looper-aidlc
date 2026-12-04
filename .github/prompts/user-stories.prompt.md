---
description: 'AIDLC User Stories stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/user-stories.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here (e.g. `aidlc-docs/inception/user-stories/stories.md` → `aidlc-docs\{feature-name}\inception\user-stories\stories.md`). `{feature-name}` is the active feature from `CLAUDE.md`'s Feature Context section.

**Two-part stage** — do not collapse the gates:
1. Part 1 (Planning): produce `story-generation-plan.md` with embedded `[Answer]:` questions, wait for answers, analyze them for ambiguity, get explicit plan approval.
2. Part 2 (Generation): only after plan approval, execute the plan to produce `stories.md` + `personas.md`, then wait for explicit approval of the generated stories before marking the stage complete.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Whether this stage runs by default depends on the feature's profile (#file:../../bridge-docs/bridge-overrides/workflow-profiles.md); the user can still add or drop it.
