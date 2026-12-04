---
description: 'AIDLC NFR Design stage, per unit (Copilot adaptation)'
mode: 'agent'
---

Unit: `${input:unitName:Unit name, from aidlc-docs\{feature}\inception\units-generation\unit-of-work.md}`

Follow #file:../../.aidlc-rule-details/construction/nfr-design.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every `aidlc-docs/construction/{unit-name}/...` path in that file means `aidlc-docs\{feature-name}\construction\{unit-name}\...` here. `{feature-name}` is the active feature from #file:../../CLAUDE.md's Feature Context section.

Prerequisite: NFR Requirements must already be complete and approved for this unit (`/nfr-requirements`).

**Gate**: wait for explicit approval of the generated NFR design before proceeding to Infrastructure Design or Code Generation.
