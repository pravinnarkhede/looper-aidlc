---
description: 'Create a Jira Epic + Stories from AIDLC user stories (Copilot adaptation of /bridge-jira-sync)'
mode: 'agent'
---

<!--
Adapted from .claude/commands/bridge-jira-sync.md. Requires Atlassian/Jira MCP tools to be
available in this Copilot session — if they aren't, tell the user this command can't run here
and point them to Claude Code (which has the same MCP tools) or manual Jira entry.
-->

## Step 1 — Identify the feature

List `aidlc-docs\` subfolders (exclude `reverse-engineering\` and `knowledge-base\`). If more than one, ask the user which to sync.

## Step 2 — Validate story files exist

Check for both:
- `aidlc-docs\{feature-name}\inception\user-stories\stories.md`
- `aidlc-docs\{feature-name}\inception\user-stories\personas.md`

If either is missing, stop and tell the user to run AIDLC's User Stories stage first.

## Step 3 — Collect Jira parameters

Ask the user for: Jira project key, Epic title (default: feature name in Title Case), optional labels, optional assignee.

## Step 4 — Parse stories

Read `stories.md` fully. Extract each story's title ("As a X, I want Y"), full description, and acceptance criteria. Read `personas.md` for Epic-description context.

## Step 5 — Confirm before creating

Present the Epic title and the full list of stories to be created, and wait for explicit "yes"/"cancel" before creating anything in Jira.

## Step 6 — Create in Jira

Using the Atlassian MCP tools available in this session, create the Epic first, then each Story linked to it, applying labels/assignee as given. Report each created issue key as it's created.

## Step 7 — Update bridge-docs\bridge-config.md

Add a row for the feature recording the Epic key, Story keys, and sync date.

## If Atlassian MCP tools are not available in this session

Stop after Step 4 (parsing) and tell the user: "Jira creation requires the Atlassian MCP connector, which isn't available in this Copilot session. You can either enable it in your Copilot MCP configuration, or run this sync from Claude Code, which already has it configured." Do not attempt raw REST calls without credentials.
