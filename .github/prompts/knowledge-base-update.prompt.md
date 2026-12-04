---
description: 'Draft knowledge-base updates from AIDLC/Looper artifacts (Copilot adaptation of /knowledge-base-update)'
mode: 'agent'
---

<!--
Adapted from .claude/commands/knowledge-base-update.md. The original delegates to the
knowledge-base-builder subagent; here you do the extraction yourself in the same chat.
-->

Scope: `${input:kbScope:all features, one feature name, or one feature + stage/unit/phase}`

## What to do

1. Resolve scope to a set of source paths:
   - `aidlc-docs\{feature-name}\inception\**`
   - `aidlc-docs\{feature-name}\construction\**`
   - `RePIT-AIDLC-{feature-name}-E1\RePIT-AIDLC-{feature-name}-E1.md` (if Looper was used for that feature)
   - Any repo clones under `RePIT-AIDLC-{feature-name}-E1\{repo}\` or `AIDLC-{feature-name}\{repo}\` present locally — if present, look at `git diff`/`git log` for that unit's/phase's commits, since business logic sometimes lands in code without the plan doc capturing it. Skip and note if the repos aren't cloned locally.
2. Read the source files in full. Extract durable business logic, flows, and domain knowledge — not raw copies of the docs.
3. Merge (never overwrite or duplicate) into Markdown files under `aidlc-docs\knowledge-base\`:
   - `index.md` — top-level glossary/pointer index
   - `business-logic\{domain}.md`
   - `flows\{flow-name}.md`
   - `decisions\{feature-name}.md`
   Give each file/section frontmatter metadata consistent with what's already there (read existing files first to match the schema).
4. Never write application code, and never modify anything under `aidlc-docs\{feature-name}\`, `RePIT-AIDLC-*`, or `aidlc-docs\reverse-engineering\` — this command only reads those and writes to `aidlc-docs\knowledge-base\`.
5. Report what was created/updated, any new glossary terms, and any conflicts you had to reconcile between two features' accounts of the same logic.
6. If you have git tool access: commit `aidlc-docs\knowledge-base\` in this workspace repo, on the current feature's branch (`aidlc-docs/{feature-name}`), per `CLAUDE.md`'s Plan Publishing section. If a merge conflicts in a knowledge-base file, keep both sides' sections — never discard one. Never force-push, and confirm with the user before pushing.
