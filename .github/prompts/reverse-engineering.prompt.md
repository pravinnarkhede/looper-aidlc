---
description: 'AIDLC Reverse Engineering stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/reverse-engineering.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**Path note**: this stage's output is **shared across all features**, not feature-scoped — write to `aidlc-docs\reverse-engineering\` exactly as the rule file states, not under any `{feature-name}\` folder. See #file:../../CLAUDE.md's "Reverse Engineering (CONDITIONAL — Brownfield only, shared across all features)" section.

**Gate**: Do not proceed to Requirements Analysis until the user explicitly approves the reverse-engineering artifacts (Step 13 of the rule file). Log the approval in `aidlc-docs\reverse-engineering\` per the rule file, and update `aidlc-docs\{feature-name}\aidlc-state.md` for the active feature.
