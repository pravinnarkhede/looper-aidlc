---
description: 'Implement a RePIT phase by phase (Copilot adaptation of /looper-implement)'
mode: 'agent'
---

<!--
Adapted from .claude/commands/looper-implement.md for GitHub Copilot Chat agent mode.
⚠️ Condensed. For exact Jira ADF comment structure and edge cases, see
#file:../../.claude/commands/looper-implement.md — this is the practical entry point, not a
full replacement.
-->

Input: `${input:repitRef:RePIT filename, Jira issue key, or task workspace path}`

## Step 0 — Locate the RePIT and task workspace

Resolve the task workspace from the input (folder matching `RePIT-<key-or-desc>-*-E*\` at the workspace root). If it cannot be found, stop and ask the user rather than guessing or searching outside the workspace root. Read the RePIT `.md` file fully.

## Step 1 — Resumption summary

Before touching anything, show: active phase, next pending task, and per-repo state (cloned + branch, or "reference — stable mirror", or "missing — will clone"). Wait for the user to say "go" or make corrections.

## Step 2 — Provision repos per classification

For each repo with `## Implementation` tasks (Change): ensure it's cloned in the task workspace on the correct branch — clone/checkout now if missing. Never leave a Change repo resolving to the read-only stable mirror.
For Reference-only repos: read from `looper-code-artifacts\stable-codebase\{repo}\`, no clone, unless the mirror is missing (then clone read-only with a warning).

## Step 3 — Execute tasks

Work through unchecked (`- [ ]`) tasks in order, one repo at a time within a phase:
- `[Agent]` tasks: implement directly. Make surgical changes only, following existing code patterns. Check the box `- [x]` immediately after each one, in the RePIT file.
- `[Human]` tasks: stop, clearly state what manual action is needed, and wait for the user to confirm before continuing. Never skip these.
- At the start of each repo's work in a phase: create/checkout the `0.0` feature branch exactly as the RePIT task specifies.
- At the end of each repo's work in a phase: stage the specific changed files (never `git add .`), commit as `fix(JIRA-KEY): <description>`, push, and report the commit hash + branch URL.

## Step 4 — Phase completion

After all tasks in a phase are checked off: bump the RePIT's version `I` counter, append a Changelog row, and append a Sessions-table row (best-effort token/cost estimate). If a Jira ticket is involved and Atlassian MCP tools are available, offer to post the phase-complete update directly via those tools; otherwise tell the user to do it manually or via Claude Code.

## Stopping conditions (do not silently proceed past these)

- A task is ambiguous or contradicts what's actually in the code.
- A change looks larger than expected (>300 lines or >5 files).
- Anything touches payments, shared/multi-tenant code, or a DB schema change.
- A task targets a repo that only exists as the read-only stable mirror — clone it into the task workspace first (promotion clone) rather than editing the mirror.

## Constraints

- Do not implement anything not written in the RePIT.
- Do not refactor beyond what the task requires.
- Always keep the RePIT file's checkboxes in sync with actual progress — it's the single source of truth for resuming, especially important here since Copilot has no session-continuity file of its own.
