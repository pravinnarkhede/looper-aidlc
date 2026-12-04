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

Argument (if provided): `${input:featureArg:Optional profile (bugfix / standard / full) then ticket ID or feature description; blank lists features}`

## What to do

1. **No argument** — list the subdirectories of `aidlc-docs\` (exclude `reverse-engineering\` and `knowledge-base\`). For each, open its `aidlc-state.md` to read status/last-updated. Present a numbered picker exactly as `CLAUDE.md`'s Feature Context Step 2a describes, and wait for the user's selection.
2. **Argument matches an existing `aidlc-docs\{name}\` folder** (case-insensitive) — resume that feature using its `aidlc-state.md`.
3. **Argument doesn't match anything existing** — treat it as a new feature: detect whether it's a ticket ID (e.g. `CCD-1234`) or a plain description, derive the feature name per Feature Context Step 2b, and confirm the name with the user before creating `aidlc-docs\{feature-name}\`.
   - **Workflow profile (Step 3b)**: if the first word of the argument is `bugfix`, `standard`, or `full`, treat it as a pre-selected profile and strip it before deriving the name. Otherwise read `bridge-docs\bridge-overrides\workflow-profiles.md` and propose one profile using its "How a profile is proposed" table. Show the profile on its own line in the same confirmation message as the feature name, so the user confirms both at once:
     ```
     Feature name: `{feature-name}`
     Docs will be saved to: aidlc-docs\{feature-name}\
     Workflow profile: {bugfix | standard | full} — proposed because {one-line reason}

     Confirm? (yes / change name to: ... / change profile to: ...)
     ```
   - Record the confirmed profile as `Workflow Profile` in the feature's `bridge-docs\bridge-config.md` block now, and in `{FEATURE_ROOT}\aidlc-state.md` and `audit.md` once Workspace Detection creates them (no hook does this for you).
   - The profile sets the **default** run/skip of each stage; every stage that runs keeps its approval gate. A resumed feature keeps its recorded profile, and a feature with no recorded profile is `standard`.
4. Once resolved, walk the Inception stages from `CLAUDE.md` in order — Workspace Detection → Reverse Engineering (if brownfield and not already done) → Requirements Analysis → User Stories → Workflow Planning → Application Design → Units Generation — loading each stage's rule file from `.aidlc-rule-details\inception\` before executing it. Apply the active profile's defaults from `workflow-profiles.md` when deciding which stages run (under `bugfix`, Workflow Planning is a short one-page plan presented together with Requirements for one approval). Open the matching override file yourself at each stage (Copilot has no auto-loader): `reverse-engineering-freshness.md` before reusing reverse-engineering, `requirements-corner-checklist.md` at Requirements Analysis Step 5, `design-decision-records.md` at Application Design. **Wait for explicit user approval after each stage** before moving to the next; there is no gating mechanism enforcing this, so treat it as a hard personal rule.
5. After each stage is approved: update `{FEATURE_ROOT}\aidlc-state.md` and `bridge-docs\bridge-config.md` yourself (no hook does this). If you have git tool access, also handle the Plan Publishing steps in `CLAUDE.md` (commit/push `aidlc-docs\{feature-name}\`) — confirm with the user before any push.
6. There is no `knowledge-base-builder` subagent. After each approved stage, optionally run `/knowledge-base-update` (see that prompt file) to draft the knowledge-base merge yourself.

## Constraints

- Do not skip the approval-gate discipline just because there's no tool enforcing it.
- Never write absolute paths into any `.md` state file — see `CLAUDE.md`'s Workspace Root Resolution section.
- If Jira lookup is needed (ticket subject, etc.) and Atlassian MCP tools are available in this session, use them directly; otherwise ask the user for the info.
