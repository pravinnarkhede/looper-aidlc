---
description: 'Draft a RePIT implementation plan (Copilot adaptation of /looper-plan)'
mode: 'agent'
---

<!--
Adapted from .claude/commands/looper-plan.md (looper-code's "Rule: Generating a Research Plan
Implement Test document") for GitHub Copilot Chat agent mode.

⚠️ This is a CONDENSED adaptation. The canonical file is 800+ lines and choreographs multiple
parallel Claude subagents (codebase-locator, codebase-analyzer, jira-repit-updater, per-repo
clone agents) plus a ToolSearch-driven MCP flow. Copilot Chat has no subagents and no parallel
Task dispatch — every step below that says "spawn an agent" in the original means "do this
yourself, one step at a time" here. For full fidelity on any specific step (exact RePIT template
sections, exact repo classification table, exact Jira comment ADF structure), open and follow
#file:../../.claude/commands/looper-plan.md directly — this prompt is a practical entry point,
not a replacement for it.
-->

Input: `${input:planInput:Plain-text feature description, or a Jira issue key/URL, or an existing RePIT filename to continue}`

## Step 0 — Resolve the workspace root and task folder

Determine the workspace root from the actual folder structure (the parent of the `looper-code\` folder you can see in this workspace) — do not guess or reuse a path from a previous session. State the resolved root explicitly.

Determine the RePIT folder/file name: `RePIT-[JIRA-KEY]-[short-description]-E{N}` (or `RePIT-NOJIRA-[short-description]-E{N}` if no ticket). Check the workspace root for existing `RePIT-<key-or-desc>-*-E*/` folders — if found, ask the user whether to continue that endeavour or start a new one (E = N+1). If continuing, read the existing RePIT file fully before doing anything else.

Create the task folder `<workspace_root>\<repit-name>\` if starting fresh.

## Step 1 — Provision repos

Read `looper-code\artifacts\project-structure.md`'s `## Repository Overview` table for the repo list, clone URLs, and Release Branch per repo. Present the full repo table to the user and ask them to classify each as **Change** (will be modified — clone into the task folder and check out the release branch) / **Reference** (read-only — use `looper-code-artifacts\stable-codebase\{repo}\` if it exists, else clone) / **Out-of-scope** (ignore). `golfler_asp_2` must always be at least Reference — never fully out of scope.

Clone/checkout each Change and Reference-fallback repo yourself via the terminal tool, sequentially (no parallel subagents available). Report success/failure per repo before continuing.

## Step 2 — Research

Instead of spawning `codebase-locator`/`codebase-analyzer` subagents, search the cloned repos and the stable mirror yourself (grep/glob/read tools). Focus on: files related to the ticket/feature, existing patterns to follow, and integration points. Read everything you find fully before drawing conclusions. If a Jira ticket was given and Atlassian MCP tools are available in this session, call them directly to fetch ticket details — do not fabricate a ticket-updater agent call.

Present findings and open design questions to the user; if no answer within a reasonable time, record the assumption in the RePIT's Open Questions section and proceed with your best judgment.

## Step 3 — Write the RePIT

Follow the structure in `looper-code\artifacts\RePIT-TEMPLATE.md` exactly. Create the file at `<workspace_root>\<repit-name>\<repit-name>.md` with `TBD` placeholders, then fill in Overview, Problem Statement, Goals/Non-Goals, Functional/Non-Functional Requirements, Design Considerations, Dependencies, Repos & Projects Affected, and Open Questions as you go — do not leave it empty until the end.

## Step 4 — Task list

Once the user approves the RePIT content, generate the full phase/task breakdown in one step (parent tasks + sub-tasks together — do not wait for a second "Go"). Each phase's first task per repo subsection is `0.0 Create feature branch` (chained: phase 1 branches off the release branch, phase 2+ branches off the previous phase's branch). Each repo subsection's last task is commit + push. Label every sub-task `[Human]` or `[Agent]` per the guidance in the canonical file.

## Step 5 — Jira (optional)

If a Jira ticket is involved and Atlassian MCP tools are available in this session, offer to post a comment + attach the RePIT file directly using those tools. If MCP tools aren't available, tell the user to do it manually or run it through Claude Code's `jira-repit-updater` agent instead — do not attempt to call Jira REST endpoints yourself without credentials.

## Constraints (same as the canonical rule)

- Do not start implementing the RePIT in this prompt — planning only.
- Never write to the stable-codebase mirror — it's read-only reference.
- If a change looks like it'll exceed 300 lines or 5 files, or touches payments, flag it rather than plan around it silently.

## Bridge rules for this stage

Workspace rules in #file:../../CLAUDE.md override the rule file above where they differ. For this stage:
- Pass #file:../../bridge-docs/bridge-overrides/brownfield-safeguards.md and #file:../../bridge-docs/bridge-overrides/construction-guardrails.md as context: the RePIT includes a blast-radius analysis in research, a baseline task at the start of Phase 1, a baseline comparison in the final test phase, test depth per the feature's profile, and no phase lowers a coverage or quality target.
