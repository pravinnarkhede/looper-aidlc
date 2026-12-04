---
description: 'AIDLC Workflow Planning stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/workflow-planning.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here (e.g. `aidlc-docs/inception/plans/execution-plan.md` → `aidlc-docs\{feature-name}\inception\plans\execution-plan.md`). `{feature-name}` is the active feature from #file:../../CLAUDE.md's Feature Context section.

**Validate Mermaid content** before writing the file, per #file:../../CLAUDE.md's Inception Phase section for this stage.

**Gate**: present the execution plan (Step 9) and wait for explicit approval before proceeding to whichever stage the plan recommends next.
