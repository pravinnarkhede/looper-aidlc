---
description: 'AIDLC Requirements Analysis stage (Copilot adaptation)'
mode: 'agent'
---

Follow #file:../../.aidlc-rule-details/inception/requirements-analysis.md exactly as written — it is portable, tool-agnostic content-generation guidance with no Claude-specific mechanics.

**One substitution required**: every bare `aidlc-docs/...` path in that file means `aidlc-docs\{feature-name}\...` here (e.g. `aidlc-docs/inception/requirements/requirements.md` → `aidlc-docs\{feature-name}\inception\requirements\requirements.md`). `{feature-name}` is the active feature from #file:../../CLAUDE.md's Feature Context section.

**Extension opt-in (Step 5.1)**: when scanning for `*.opt-in.md` files, remember Looper's opt-in file lives at `bridge-docs\bridge-overrides\looper-opt-in.md` (workspace override — authoritative), not `.aidlc-rule-details\extensions\looper\`. Other extensions' opt-in files are at `.aidlc-rule-details\extensions\{name}\{name}.opt-in.md` as usual.

**Gate**: Do not proceed past Step 6 until `requirement-verification-questions.md` is fully answered, and do not proceed past Step 9 until the user explicitly approves the requirements document.
