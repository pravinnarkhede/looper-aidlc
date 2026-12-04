# Workflow Profiles

**Override location**: `bridge-docs\bridge-overrides\` — workspace customisation, survives vendor updates.

A **workflow profile** scales AIDLC ceremony to the size of the work. It sets the **default** run/skip decision for each stage. It does not remove approval gates: every stage that runs still ends with an explicit approval.

Idea adapted from the upstream AI-DLC "scopes" (bugfix / classic / feature). Reduced to three profiles that map onto this workspace's stage list.

---

## The three profiles

| Stage | `bugfix` | `standard` (default) | `full` |
|---|---|---|---|
| Workspace Detection | run | run | run |
| Reverse Engineering | freshness check only; reuse if CURRENT | freshness check; reuse or refresh | freshness check; reuse or refresh |
| Requirements Analysis | run, **minimal** depth | run, adaptive depth | run, **comprehensive** depth |
| User Stories | skip | conditional (as today) | run |
| Workflow Planning | run as a **short plan** (see below) | run | run |
| Application Design | skip | conditional (as today) | run |
| Units Generation | skip (one implicit unit) | conditional (as today) | run |
| Functional Design / NFR / Infrastructure Design | skip | conditional (as today) | run |
| Code Generation | run | run | run |
| Build & Test | run, regression focus | run | run |
| Corner checklist sweep (`requirements-corner-checklist.md`) | only surfaces the bug touches | all surfaces the request touches | all surfaces, plus a second pass at Functional Design |
| Decision records (`design-decision-records.md`) | none | only when >1 viable approach | always (ADRs or "no significant decision") |
| Test depth (`construction-guardrails.md`) | Minimal | Standard | Comprehensive |
| Brownfield safeguards (`brownfield-safeguards.md`) | **required** | **required** | **required** |
| Code Generation guardrails and source manifest (`construction-guardrails.md`) | **required** | **required** | **required** |

`standard` is exactly how this workspace behaved before profiles existed. A feature with no recorded profile is `standard`.

## Rules

1. **Defaults only.** At Workflow Planning the user may add a skipped stage or drop a stage the profile would run. Record the change in the execution plan. A profile never overrides a user's explicit instruction.
2. **Gates are not removed.** Every stage that runs keeps its approval gate. The only merged gate is the one under `bugfix` below.
3. **`bugfix` short plan.** Workflow Planning produces a one-page `execution-plan.md` (affected repos, change summary, risk, stages that will run). Requirements and this short plan are presented together and approved with **one** approval. Code Generation (plan, then generation) and Build & Test keep their own gates.
4. **Escalate when the work is bigger than the profile.** Under `bugfix`, stop and propose `standard` if any of these appear: a new data model or schema change, a change to a public API or DTO shared by another repo, more than 3 repos, or the touched code involves payments or ledger logic. Switching profile mid-feature needs user confirmation; record it in `aidlc-state.md` and `bridge-config.md`.
5. **Looper is orthogonal.** The Looper opt-in is still presented at Requirements Analysis under every profile. Profile controls Inception depth; Looper controls how code is written.
6. **Extension opt-outs are unchanged.** The permanently disabled extensions stay disabled under every profile.

## How a profile is proposed

At Feature Context Step 3b, propose one profile and let the user change it:

| Signal | Proposed profile |
|---|---|
| Jira issue type is Bug (when the type is available), or the description is a defect fix with a known cause | `bugfix` |
| Story, enhancement, or a feature inside existing component boundaries | `standard` |
| New cross-repo capability, a changed API/DTO/schema shared by two or more repos, money/ledger impact, or the user asks for full ceremony | `full` |

If the Jira type cannot be read, decide from the user's description and say so.

## Recording

- `aidlc-state.md` (feature): a line `- **Workflow Profile**: {bugfix|standard|full}` under Project Information.
- `bridge-docs\bridge-config.md` (feature block): the `Workflow Profile` row.
- `audit.md`: log the proposal, the user's confirmation, and any later change.
