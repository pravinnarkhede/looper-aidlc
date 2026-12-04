---
description: 'Check workspace prerequisites and set up Jira/stable-codebase (Copilot adaptation of /looper-setup)'
mode: 'agent'
---

<!--
Adapted from .claude/commands/looper-setup.md. The original also installs Claude Code
commands/agents/hooks into .claude\ — that step is meaningless for Copilot and is skipped here.
For the full canonical flow see #file:../../.claude/commands/looper-setup.md.
-->

## What to check and set up

1. **Verify `looper-code\` exists** at the workspace root. If missing, tell the user to clone it first (see `SETUP.md`).
2. **Check prerequisites**: run `git --version`. Warn (don't block) if missing.
3. **Jira REST credentials** (`JIRA_EMAIL`, `JIRA_API_TOKEN`, `JIRA_DOMAIN`): check if already set as environment variables. If missing and the user wants Jira REST access from Copilot's terminal tools, ask for the values and set them as user-scope environment variables via the terminal, then verify with a `GET https://$JIRA_DOMAIN/rest/api/3/myself` call using `curl`/`Invoke-WebRequest`. This is optional — skip if the user only needs the Atlassian MCP connector for Jira access.
4. **Atlassian MCP connector**: if this Copilot session has Atlassian/Jira tools available, confirm they work with a simple read call. If not available, tell the user Jira operations will need to be manual, or done via a separate Claude Code session that has `jira-repit-updater`.
5. **Stable reference codebase** (optional): ask the user if they want to clone the platform repos at their release branches into `looper-code-artifacts\stable-codebase\`. If yes, parse `looper-code\artifacts\project-structure.md`'s repo table (name, release branch, clone URL) and clone/refresh each one sequentially via the terminal tool — this replaces the original's parallelized routine, since Copilot has no subagent dispatch. Report per-repo success/failure and a final summary table.

## Skip entirely

Do not attempt to copy files into `.claude\commands\`, `.claude\agents\`, or `.claude\hooks\`, or register a Stop hook in `.claude\settings.json` — none of that applies to Copilot Chat. If the user actually wants the Claude Code harness set up (e.g. to run alongside Copilot), point them at `/looper-setup` in Claude Code instead.
