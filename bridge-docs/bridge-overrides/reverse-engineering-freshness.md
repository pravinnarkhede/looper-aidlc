# Reverse Engineering Freshness Check

**Override location**: `bridge-docs\bridge-overrides\` — workspace customisation, survives vendor updates.

Reverse engineering is shared and one-time per codebase (`aidlc-docs\reverse-engineering\`), so it can silently go stale as release branches move. This check decides **per repo** whether to reuse or refresh it. Adapted from upstream AI-DLC's code-knowledge freshness check, using the data this workspace already records.

**Read-only.** Only `git rev-parse`, `git log`, `git diff --name-only`, and `git ls-remote` are used against the stable mirror. Never change the mirror.

---

## When it runs

Every time Workspace Detection finds a brownfield codebase **and** `aidlc-docs\reverse-engineering\` already exists — before deciding to skip Reverse Engineering. It also runs when a feature is resumed after a gap if the user asks.

## Inputs

- **Recorded state**: the `## Repos and Branches Analysed` table in `aidlc-docs\reverse-engineering\reverse-engineering-timestamp.md` (columns: Repo, Branch, HEAD, Tracked files).
- **Scope**: the repos this feature touches (from the request / Jira ticket; if unknown, check all repos in the recorded table).
- **Current state**: `looper-code-artifacts\stable-codebase\{repo}\` (or the codebase root confirmed in Workspace Detection).

## Procedure (per in-scope repo)

1. Look up the repo's recorded **branch** and **HEAD** in the timestamp table. If the repo has no row → status **NEW**.
2. Read the current HEAD: `git -C <codebase>\{repo} rev-parse HEAD` (and confirm the checked-out branch matches the recorded branch; a different branch counts as **BEHIND** with the reason "branch differs").
3. Same HEAD → **CURRENT**.
4. Different HEAD → **BEHIND**. Report: number of commits (`git log --oneline <recorded>..HEAD`; if the recorded commit is not in the mirror's history, say so) and the changed files (`git diff --name-only <recorded>..HEAD`), grouped by top-level folder.
5. *(Optional, network)* `git ls-remote origin refs/heads/<branch>`: if the remote tip differs from the mirror's HEAD, add the note "mirror is behind its remote — run `/looper-artifacts-setup` to refresh it" and do **not** treat the mirror as authoritative for the freshness result.

## Present the result

```
Reverse Engineering freshness for {feature-name}:

  golfler_asp_2        CURRENT   (4bc6cf6)
  cc_api_manager       BEHIND    (8b80bc8 -> a1b2c3d, 14 commits, changes in Controllers/, Models/)
  cc_membership_portal NEW       (not in the recorded analysis)

Reuse the existing analysis, or refresh the BEHIND/NEW repos only?
  [1] Reuse as is
  [2] Refresh BEHIND/NEW repos  (recommended when changed files overlap this feature's scope)
  [3] Refresh everything
```

Rules for the recommendation: recommend **reuse** when every in-scope repo is CURRENT, or BEHIND only in areas clearly unrelated to the feature; recommend **refresh** when changed files overlap the feature's scope. Ask the user — never refresh silently, and never skip a BEHIND/NEW repo silently.

## After the choice

- **Reuse**: load the existing artifacts as context (as today). Log in `audit.md`: repos, statuses, choice.
- **Refresh (selected repos)**: run `inception\reverse-engineering.md` for those repos only; update only those repos' sections and their rows in the `reverse-engineering-timestamp.md` table (new HEAD, tracked files, date); leave other repos' rows and content untouched. Reverse Engineering still needs the user's explicit approval after a refresh.
- **Refresh everything**: full run as today.

## Profile interaction

Under profile `bugfix` the check still runs; a refresh is only proposed for BEHIND repos whose changed files overlap the bug's area, and a stale-but-unrelated repo is simply reported and reused.
