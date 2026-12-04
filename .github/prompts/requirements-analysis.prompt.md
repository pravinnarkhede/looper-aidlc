---
description: 'AIDLC Requirements Analysis stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/requirements-analysis.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here (e.g. `aidlc-docs/inception/requirements/requirements.md` → `aidlc-docs\{feature-name}\inception\requirements\requirements.md`). `{feature-name}` is the active feature from `CLAUDE.md`'s Feature Context section.

**Extension opt-in (Step 5.1)**: when scanning for `*.opt-in.md` files, remember Looper's opt-in file lives at `bridge-docs\bridge-overrides\looper-opt-in.md` (workspace override — authoritative), not `.aidlc-rule-details\extensions\looper\`. **Looper is the only extension offered.** Security Baseline, Property-Based Testing and Resiliency Baseline are permanently opted out in this workspace (overriding the rule file's "scan all `*.opt-in.md` files"): do not load their opt-in files, do not ask about them, and record them in `aidlc-state.md` as `Opted Out (workspace default)`.

**Gate**: Do not proceed past Step 6 until `requirement-verification-questions.md` is fully answered, and do not proceed past Step 9 until the user explicitly approves the requirements document.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- In the completeness analysis (Step 5), sweep the request with #file:../../bridge-docs/bridge-overrides/requirements-corner-checklist.md at the depth the feature's profile sets: every applicable condition ends as a requirement, an assumption with a reason, or an out-of-scope item.
- Under the `bugfix` profile, present Requirements together with the short Workflow Planning plan for one approval (#file:../../bridge-docs/bridge-overrides/workflow-profiles.md).
