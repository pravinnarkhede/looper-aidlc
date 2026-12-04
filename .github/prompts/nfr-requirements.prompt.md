---
description: 'AIDLC NFR Requirements stage, per unit (Copilot adaptation)'
mode: 'agent'
---

Unit: `${input:unitName:Unit name, from aidlc-docs\{feature}\inception\units-generation\unit-of-work.md}`

Follow #file:../../.aidlc-rule-details/construction/nfr-requirements.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every `aidlc-docs/construction/{unit-name}/...` path in that file means `aidlc-docs\{feature-name}\construction\{unit-name}\...` here. `{feature-name}` is the active feature from #file:../../CLAUDE.md's Feature Context section.

If the "Resiliency Baseline" or other "all phases" extension was opted into during Requirements Analysis, its full rules file still applies here — don't treat this stage as exempt just because it precedes Looper's RePIT phases (if Looper is used).

**Gate**: wait for explicit approval of the generated NFR requirements before proceeding to NFR Design.
