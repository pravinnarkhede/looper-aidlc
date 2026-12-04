---
description: 'AIDLC Units Generation stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/units-generation.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here (e.g. `aidlc-docs/inception/application-design/unit-of-work.md` → `aidlc-docs\{feature-name}\inception\units-generation\unit-of-work.md` — note `CLAUDE.md` states this stage's output path as `{FEATURE_ROOT}\inception\units-generation\`, which is authoritative over the bare path the vendor rule file itself mentions).

**Two-part stage** — do not collapse the gates: Part 1 (Planning, ending in explicit plan approval at Step 9) then Part 2 (Generation, ending in explicit approval of the generated units at Step 17).

**This stage's output feeds directly into the Bridge Handoff Protocol** if Looper was opted in — each unit here becomes one RePIT phase (see `/looper-plan`'s prompt file and `CLAUDE.md`'s "Bridge Handoff Protocol" section).

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Whether this stage runs by default depends on the feature's profile (#file:../../bridge-docs/bridge-overrides/workflow-profiles.md).
