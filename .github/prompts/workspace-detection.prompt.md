---
description: 'AIDLC Workspace Detection stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/workspace-detection.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here — see `CLAUDE.md`'s "MANDATORY: Feature Context" section for how `{feature-name}` is determined (from a ticket ID, or from the user's description) and confirmed with the user before creating anything.

This stage requires no approval gate — it's informational and proceeds automatically to Requirements Analysis (or Reverse Engineering, if brownfield with no current RE artifacts) per the rule file's Step 6.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Record the feature's confirmed workflow profile (`bugfix` / `standard` / `full`, see #file:../../bridge-docs/bridge-overrides/workflow-profiles.md) in the new `aidlc-state.md` and `audit.md`.
- In `aidlc-state.md`, never write an absolute path: write `Workspace Root` as `.` (the workspace root, relative), and `Application Code` as `AIDLC-{feature-name}\` (Path A) or `RePIT-AIDLC-{feature-name}-E1\` (Path B, decided at Requirements Analysis).
- If `aidlc-docs\reverse-engineering\` already exists, run the freshness check in #file:../../bridge-docs/bridge-overrides/reverse-engineering-freshness.md before deciding to reuse it.
