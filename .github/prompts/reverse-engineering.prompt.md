---
description: 'AIDLC Reverse Engineering stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/reverse-engineering.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**Path note**: this stage's output is **shared across all features**, not feature-scoped — write to `aidlc-docs\reverse-engineering\` exactly as the rule file states, not under any `{feature-name}\` folder. See `CLAUDE.md`'s "Reverse Engineering (CONDITIONAL — Brownfield only, shared across all features)" section.

**Gate**: Do not proceed to Requirements Analysis until the user explicitly approves the reverse-engineering artifacts (Step 13 of the rule file). Log the approval in `aidlc-docs\reverse-engineering\` per the rule file, and update `aidlc-docs\{feature-name}\aidlc-state.md` for the active feature.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- When `aidlc-docs\reverse-engineering\` already exists, follow #file:../../bridge-docs/bridge-overrides/reverse-engineering-freshness.md (per-repo HEAD check: CURRENT / BEHIND / NEW, then the user chooses reuse or refresh). It overrides the rule file's own staleness rule.
- Read-only git only; never change `looper-code-artifacts\stable-codebase\`.
