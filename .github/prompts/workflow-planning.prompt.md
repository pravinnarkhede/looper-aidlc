---
description: 'AIDLC Workflow Planning stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/workflow-planning.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here (e.g. `aidlc-docs/inception/plans/execution-plan.md` → `aidlc-docs\{feature-name}\inception\plans\execution-plan.md`). `{feature-name}` is the active feature from `CLAUDE.md`'s Feature Context section.

**Validate Mermaid content** before writing the file, per `CLAUDE.md`'s Inception Phase section for this stage.

**Gate**: present the execution plan (Step 9) and wait for explicit approval before proceeding to whichever stage the plan recommends next.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Apply the feature's profile defaults from #file:../../bridge-docs/bridge-overrides/workflow-profiles.md when deciding which stages run. Under `bugfix`, produce the short one-page plan and present it with Requirements for a single approval.
