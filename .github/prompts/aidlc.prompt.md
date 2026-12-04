---
description: 'Enter or resume AIDLC Inception for a feature (Copilot adaptation of /aidlc)'
mode: 'agent'
---

<!--
Adapted from .claude/commands/aidlc.md for GitHub Copilot Chat, which has no subagents,
hooks, or automatic per-stage rule loading. Read #file:../../CLAUDE.md in full before acting —
it remains authoritative; this prompt only changes how you get triggered and what you must do
by hand in place of Claude Code's automation.
-->

You are entering the AIDLC Inception workflow for this workspace. Read #file:../../CLAUDE.md now, specifically the "MANDATORY: Feature Context" and "INCEPTION PHASE" sections.

Argument (if provided): `${input:featureArg:Ticket ID, feature description, or leave blank to list features}`

## What to do

1. **No argument** — list the subdirectories of `aidlc-docs\` (exclude `reverse-engineering\` and `knowledge-base\`). For each, open its `aidlc-state.md` to read status/last-updated. Present a numbered picker exactly as `CLAUDE.md`'s Feature Context Step 2a describes, and wait for the user's selection.
2. **Argument matches an existing `aidlc-docs\{name}\` folder** (case-insensitive) — resume that feature using its `aidlc-state.md`.
3. **Argument doesn't match anything existing** — treat it as a new feature: detect whether it's a ticket ID (e.g. `CCD-1234`) or a plain description, derive the feature name per Feature Context Step 2b, and confirm the name with the user before creating `aidlc-docs\{feature-name}\`.
4. Once resolved, walk the Inception stages from `CLAUDE.md` in order — Workspace Detection → Reverse Engineering (if brownfield and not already done) → Requirements Analysis → User Stories → Workflow Planning → Application Design → Units Generation — loading each stage's rule file from `.aidlc-rule-details\inception\` before executing it. **Wait for explicit user approval after each stage** before moving to the next; there is no gating mechanism enforcing this, so treat it as a hard personal rule.
5. After each stage is approved: update `{FEATURE_ROOT}\aidlc-state.md` and `bridge-docs\bridge-config.md` yourself (no hook does this). If you have git tool access, also handle the Plan Publishing steps in `CLAUDE.md` (commit/push `aidlc-docs\{feature-name}\`) — confirm with the user before any push.
6. There is no `knowledge-base-builder` subagent. After each approved stage, optionally run `/knowledge-base-update` (see that prompt file) to draft the knowledge-base merge yourself.

## Constraints

- Do not skip the approval-gate discipline just because there's no tool enforcing it.
- Never write absolute paths into any `.md` state file — see `CLAUDE.md`'s Workspace Root Resolution section.
- If Jira lookup is needed (ticket subject, etc.) and Atlassian MCP tools are available in this session, use them directly; otherwise ask the user for the info.
