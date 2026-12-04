---
description: 'AIDLC NFR Requirements stage, per unit (Copilot adaptation)'
mode: 'agent'
---

Unit: `${input:unitName:Unit name, from aidlc-docs\{feature}\inception\units-generation\unit-of-work.md}`

Follow #file:../../.aidlc-rule-details/construction/nfr-requirements.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every `aidlc-docs/construction/{unit-name}/...` path in that file means `aidlc-docs\{feature-name}\construction\{unit-name}\...` here. `{feature-name}` is the active feature from `CLAUDE.md`'s Feature Context section.

Security Baseline, Property-Based Testing and Resiliency Baseline are permanently opted out in this workspace — do not load or apply their rules here.

**Gate**: wait for explicit approval of the generated NFR requirements before proceeding to NFR Design.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Describe requirements and architecture, not implementation-ready code (#file:../../bridge-docs/bridge-overrides/construction-guardrails.md section 2).
