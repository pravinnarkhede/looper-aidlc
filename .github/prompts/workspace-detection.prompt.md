---
description: 'AIDLC Workspace Detection stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/workspace-detection.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here — see #file:../../CLAUDE.md's "MANDATORY: Feature Context" section for how `{feature-name}` is determined (from a ticket ID, or from the user's description) and confirmed with the user before creating anything.

This stage requires no approval gate — it's informational and proceeds automatically to Requirements Analysis (or Reverse Engineering, if brownfield with no current RE artifacts) per the rule file's Step 6.
