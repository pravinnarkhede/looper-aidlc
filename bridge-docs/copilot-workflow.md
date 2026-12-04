# Running the AIDLC + Looper Bridge Workflow Manually (GitHub Copilot)

`CLAUDE.md` describes a workflow that Claude Code executes automatically — it loads rule files
per stage, gates on approvals, and delegates to subagents. GitHub Copilot Chat has no subagents
or hooks, so that part still doesn't happen by itself — but it does support **prompt files**,
which are the real equivalent of Claude Code's slash commands: `.github\prompts\*.prompt.md`,
each invoked as `/name` in Copilot Chat.

**Prompt files now exist for the core commands** — use these first, they replace most of the
manual pasting this doc used to require:

| Copilot command | File |
|---|---|
| `/aidlc` | `.github\prompts\aidlc.prompt.md` |
| `/looper-plan` | `.github\prompts\looper-plan.prompt.md` |
| `/looper-implement` | `.github\prompts\looper-implement.prompt.md` |
| `/looper-setup` | `.github\prompts\looper-setup.prompt.md` |
| `/knowledge-base-update` | `.github\prompts\knowledge-base-update.prompt.md` |
| `/bridge-jira-sync` | `.github\prompts\bridge-jira-sync.prompt.md` |
| `/generate-tasks` | `.github\prompts\generate-tasks.prompt.md` |

These are **condensed adaptations**, not verbatim copies — Copilot has no subagent dispatch, so
every "spawn a parallel agent" step in the Claude Code originals becomes "do this yourself,
sequentially" in the prompt file. For the exact letter of any specific rule (RePIT template
sections, Jira ADF comment structure, per-repo classification table), the prompt files point back
to the canonical `.claude\commands\*.md` / `.aidlc-rule-details\**\*.md` file — open that
directly when precision matters more than speed.

**Full command coverage now exists** — every Inception stage, every Path A Construction stage,
and the core orchestration commands each have a prompt file:

| Stage/command | File |
|---|---|
| Workspace Detection | `.github\prompts\workspace-detection.prompt.md` |
| Reverse Engineering | `.github\prompts\reverse-engineering.prompt.md` |
| Requirements Analysis | `.github\prompts\requirements-analysis.prompt.md` |
| User Stories | `.github\prompts\user-stories.prompt.md` |
| Workflow Planning | `.github\prompts\workflow-planning.prompt.md` |
| Application Design | `.github\prompts\application-design.prompt.md` |
| Units Generation | `.github\prompts\units-generation.prompt.md` |
| Functional Design (Path A) | `.github\prompts\functional-design.prompt.md` |
| Infrastructure Design (Path A) | `.github\prompts\infrastructure-design.prompt.md` |
| NFR Requirements (Path A) | `.github\prompts\nfr-requirements.prompt.md` |
| NFR Design (Path A) | `.github\prompts\nfr-design.prompt.md` |
| Code Generation (Path A) | `.github\prompts\code-generation.prompt.md` |
| Build and Test | `.github\prompts\build-and-test.prompt.md` |

The stage-level ones are thin wrappers — their source rule files under `.aidlc-rule-details\` are
already tool-agnostic, so the prompt file just adds the `{FEATURE_ROOT}` path substitution and a
reminder of the approval gate. Nothing below duplicates them; what remains here is context that
doesn't fit neatly inside a single prompt file.

`{FEATURE_ROOT}` = `aidlc-docs\{feature-name}\` (see `.github\copilot-instructions.md` for the
feature-naming convention).

---

## 0. Determine the active feature (manual)

Look under `aidlc-docs\` yourself (excluding `reverse-engineering\` and `knowledge-base\`) and
pick or create the feature folder — or just run `/aidlc`, which does this for you.

## 1. Standing context worth pasting alongside any stage prompt

The four `common\` rule files apply across every Inception/Construction stage but aren't repeated
in each prompt file: `.aidlc-rule-details\common\process-overview.md`, `content-validation.md`,
`question-format-guide.md`, `session-continuity.md`. Skim them once per session rather than
per-stage — Copilot Chat won't retain them across separate chat windows the way a loaded system
prompt would, but within one ongoing chat they stay in context.

**Extension opt-in** (Looper only): during Requirements Analysis, read Looper's opt-in file at
`bridge-docs\bridge-overrides\looper-opt-in.md` (not the vendor path). Security Baseline,
Property-Based Testing and Resiliency Baseline are permanently opted out in this workspace —
never ask about them; record them in `aidlc-state.md` as `Opted Out (workspace default)`. `requirements-analysis.prompt.md`
covers this, but the decision still needs recording in `{FEATURE_ROOT}\aidlc-state.md` by hand.

**Profiles and safeguards** — Copilot has no auto-loader for these, so open the relevant file in
`bridge-docs\bridge-overrides\` yourself at the matching stage: `workflow-profiles.md` (bugfix / standard / full,
record the choice in `aidlc-state.md`), `reverse-engineering-freshness.md` (before reusing reverse-engineering),
`brownfield-safeguards.md` (blast radius, test baseline, rollback), `requirements-corner-checklist.md`,
`design-decision-records.md`, `construction-guardrails.md`.

## 2. Construction — Path A (AIDLC-native, no Looper)

Use the six stage prompt files above in order. Two things they don't cover on their own:

**Repo Setup** (before Code Generation) has no automated agent to look up release branches — open
`looper-code\artifacts\project-structure.md` yourself and read the `Release Branch` column before
cloning into `AIDLC-{feature-name}\{repo}\`.

**Build verification** (inside `/build-and-test`) — there is no `build-checker` subagent in
Copilot, so that prompt file has you run each repo's native build tool directly via the terminal.

## 3. Construction — Path B (Looper opted in)

Use `/looper-plan` and `/looper-implement` (condensed adaptations, not verbatim — see their
prompt files for what's different). One thing they can't fully replace: there's no
`jira-repit-updater` subagent, so if you want RePIT status posted to Jira, either use Atlassian
MCP tools directly (if configured in this Copilot session) or do it manually.

## 4. Knowledge base updates

Use `/knowledge-base-update` — it does the extraction and merge inline in the same chat instead
of delegating to a subagent. Review the diff yourself before saving; there's no automatic
frontmatter/format validation the way the real agent enforces.

## 5. Publishing plans (workspace repo)

Plans and docs are committed in this workspace's own repo, on branch `aidlc-docs/{feature-name}`,
per `CLAUDE.md`'s "MANDATORY: Plan Publishing" section. Those are plain git operations that don't
depend on Claude Code: run the `git` commands yourself in Copilot's integrated terminal (or any
terminal). Commit after each approved stage and each phase. Confirm with the user before any push
(Claude Code asks on every `git push`; Copilot has no such gate, so treat it as a hard rule), and
never push to `looper-code`.

---

## Net effect

Copilot can help you *draft* each stage's content once you hand it the right rule file and
inputs, and it's fine for ordinary coding work inside the cloned repos. What it cannot do is
drive the process end-to-end: no auto-loaded rules, no stage gating, no subagents, no session
resumption, no hooks. Treat every step above as something you are orchestrating by hand, with
Copilot as the stage-by-stage drafting assistant — not as the workflow engine Claude Code is.
