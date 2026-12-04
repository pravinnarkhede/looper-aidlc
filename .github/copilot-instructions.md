# Bridge Workspace (AIDLC + Looper) — Copilot Instructions

> **Scope note**: This workspace's full workflow (`CLAUDE.md`) is designed for Claude Code's
> slash commands, subagents, and hooks. GitHub Copilot has none of those mechanisms, so this
> file captures only what a general-purpose AI assistant reading repo-wide instructions can
> usefully apply: folder conventions, naming rules, and "don't touch" boundaries. It does **not**
> attempt to reproduce phase-gating, automatic rule-loading, or multi-agent orchestration —
> those require a human (or Claude Code) to drive the process manually. See the bottom of this
> file for what that means in practice.

## What this repo is

Two AI-assisted delivery systems layered together:
- **AIDLC** — Inception: requirements, user stories, design, unit decomposition (what to build)
- **Looper** — optional Construction extension: per-unit RePIT (Research/Plan/Implement/Test) docs (how to build it)

Everything here is workspace/process tooling, not application code. Application code lives in
per-feature clone folders (see below), never inside `aidlc-docs\` or `bridge-docs\`.

## Directory conventions (read before creating or editing files)

```
aidlc-docs\{feature-name}\        one folder per feature/ticket — never mix features
aidlc-docs\reverse-engineering\   shared, codebase-level, not per-feature — do not duplicate
aidlc-docs\knowledge-base\        shared, cross-feature durable business knowledge (index.md, business-logic\, flows\, decisions\)
bridge-docs\bridge-config.md      single source of truth for feature + unit/phase status — update on any status change
bridge-docs\bridge-overrides\     workspace-specific overrides (opt-in prompts, repo selection) — survive upstream updates, do not merge vendor content into these
RePIT-AIDLC-{feature-name}-E1\    Looper task workspace + cloned repos for a feature (only exists if Looper was opted in)
AIDLC-{feature-name}\             clone folder for AIDLC-native construction (only exists if Looper was NOT opted in)
looper-code\                      Looper harness — vendor code; only edit is the Release Branch column of artifacts\project-structure.md, as a local commit (push is disabled)
looper-code-artifacts\            read-only stable codebase mirror — never edit, never clone changes on top of it
.aidlc-rule-details\              bundled AIDLC rule files — reference only, Claude Code loads these automatically per stage; Copilot has no equivalent auto-loader (see below)
```

**Feature naming**: `{TICKET-KEY}-{short-kebab-description}` (max 30 chars for the description),
e.g. `CCD-1437-event-rounded-unit-price`. This name is reused verbatim for every related folder,
git branch, and RePIT filename for that feature — never invent a different slug partway through.

## Hard rules

- Never write an absolute path (containing the workspace root) into any tracked `.md` state file
  (`aidlc-state.md`, `audit.md`, `bridge-config.md`, RePIT docs). Always use paths relative to the
  workspace root — the workspace can be relocated or cloned onto another machine.
- Never edit `looper-code\` (sole exception: the Release Branch column of `artifacts\project-structure.md`, committed locally, never left uncommitted, never pushed from this workspace) or `looper-code-artifacts\stable-codebase\` (read-only mirror).
- Extensions: only Looper is offered (opt-in at Requirements Analysis). Security Baseline, Property-Based Testing and Resiliency Baseline are permanently opted out — never load their files or ask about them; record them as `Opted Out (workspace default)`.
- Behaviour presets and safeguards live in `bridge-docs\bridge-overrides\`: `workflow-profiles.md` (bugfix/standard/full), `brownfield-safeguards.md`, `reverse-engineering-freshness.md`, `requirements-corner-checklist.md`, `design-decision-records.md`, `construction-guardrails.md`. Read the relevant one at the matching stage.
- Plans and docs are committed in this workspace repo (`aidlc-docs\`, the RePIT `.md`, `bridge-docs\`),
  on branch `aidlc-docs/{feature-name}`. Never commit the cloned project repos (`golfler_asp_2`,
  `sgs-cts-angular`, etc.) into it — `.gitignore` excludes them — and never push to `looper-code`.
  Confirm with the user before any push.
- Never generate or modify content under `bridge-docs\bridge-overrides\` from a vendor update —
  these files are the workspace's own customizations and take precedence over anything in
  `.aidlc-rule-details\extensions\`.
- Audit trails (`{feature}\audit.md`) are append-only — never overwrite prior entries.

## Copilot prompt files (slash-command equivalent)

`.github\prompts\*.prompt.md` files are Copilot's real equivalent of Claude Code's
`.claude\commands\*.md` — each becomes a `/name` command in Copilot Chat. This workspace has full
command coverage:

- **Orchestration commands** (condensed adaptations of Claude-only mechanics): `/aidlc`,
  `/looper-plan`, `/looper-implement`, `/looper-setup`, `/knowledge-base-update`,
  `/bridge-jira-sync`, `/generate-tasks`.
- **Inception stage commands** (thin wrappers around the portable, tool-agnostic vendor rule
  files — near-verbatim): `/workspace-detection`, `/reverse-engineering`,
  `/requirements-analysis`, `/user-stories`, `/workflow-planning`, `/application-design`,
  `/units-generation`.
- **Construction stage commands, Path A only** (same thin-wrapper style, per unit):
  `/functional-design`, `/infrastructure-design`, `/nfr-requirements`, `/nfr-design`,
  `/code-generation`, `/build-and-test`.

The orchestration commands are adaptations, not verbatim copies — see
`bridge-docs\copilot-workflow.md` for what changed and why (mainly: no subagent dispatch, so
parallel-agent steps become sequential single-agent steps). The stage commands have no
Claude-specific mechanics in their source rule files, so they only add the `{FEATURE_ROOT}` path
substitution `CLAUDE.md` requires — follow them the same as you would in Claude Code.

## What Copilot still cannot do here (use Claude Code instead)

Even with prompt files, Copilot Chat has no subagents (`build-checker`, `knowledge-base-builder`,
`jira-repit-updater` don't exist as isolated dispatchable agents — a prompt file can only tell
Copilot to do that work inline, in the same context) and no hook system (nothing auto-triggers a
knowledge-base update or auto-loads a stage's rule file at session start — every trigger has to
be a manual `/command` invocation). `bridge-docs\copilot-workflow.md` has the manual fallback for
anything not covered by a prompt file.
