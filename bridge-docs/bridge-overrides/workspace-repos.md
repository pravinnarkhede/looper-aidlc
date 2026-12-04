# Workspace Repo Selection

**Override location**: `bridge-docs\bridge-overrides\` — workspace customisation, not a vendor file.  
**Repo selection lives here, not in** `looper-code\artifacts\project-structure.md`. That file is the upstream manifest of every repo and its release branch; it is read directly by `/looper-plan`, `/looper-implement` and `/looper-artifacts-setup`, so **release branches are updated there** — see "Release branches" below. Never leave it as an uncommitted edit.

---

## Purpose

This file defines which repos are cloned into the stable codebase (`looper-code-artifacts\stable-codebase\`) for this environment.

When `/looper-setup` runs and asks "Which repos do you want to set up?", **default to the selection below** rather than cloning all 9.

---

## This Environment — Repo Selection

Select these **5 repos** (by folder name or number from the manifest):

| # | Folder name | Type | Why included |
|---|---|---|---|
| 1 | `golfler_asp_2` | ASP.NET | Core backend — always needed |
| 2 | `golfler_pos_2` | WPF POS | Staff POS terminal |
| 3 | `sgs-cts-angular` | Angular | CCOnline web app |
| 6 | `cc_api_manager` | PHP CodeIgniter | iFrames / booking widgets |
| 7 | `cc_membership_portal` | PHP CodeIgniter | Customer portal |

**Excluded** (not cloned in this env):

| Folder name | Type | Reason |
|---|---|---|
| `cc_mobile_pos` (Flex app, `release` branch) | React Native | Not cloned — mobile POS not in active scope |
| `cc_mobile_pos` (FnB app, `fnb_step231` branch) | React Native | Not cloned — mobile POS not in active scope (same repo folder as above, different branch — see `project-structure.md`) |
| `cc_ios` | Swift / iOS | Not in scope for this env |
| `cc_android` | Kotlin / Android | Not in scope for this env |

---

## How to Apply

When `/looper-setup` shows the numbered manifest and asks which repos to set up, type:

```
1, 2, 3, 6, 7
```

Or by name:
```
golfler_asp_2, golfler_pos_2, sgs-cts-angular, cc_api_manager, cc_membership_portal
```

---

## Updating This File

- To add a repo: add a row to the "included" table above
- To remove a repo: move it to the "excluded" table
- Repo *selection* is decided here; do not add or remove repos in `looper-code\artifacts\project-structure.md` to change what this workspace clones (release-branch updates are the only edit, see below)
- If a new repo is added upstream (new row in `project-structure.md`), decide here whether to include it

---

## Release branches

`looper-code\artifacts\project-structure.md` (`## Repository Overview`, `Release Branch` column) is what Looper uses for the base branch of every repo: `/looper-artifacts-setup` checks the stable mirror out at it, `/looper-plan` and `/looper-implement` branch from it, and AIDLC Repo Setup reads it. It is also how the upstream team keeps branches current (their history is commits that change this column). So update it there, but as a proper change:

1. **Edit only the `Release Branch` column.** Upstream's own bumps also update the illustrative base-branch block in `commands\looper-plan.md`; that block says it is illustrative, so sync it only if you want the two to match.
2. **Commit it inside `looper-code\`** on a named branch — never leave the submodule dirty and never work on a detached HEAD. Use the upstream message style, for example `docs(project-structure): bump stable branches to release_5_16 / release_v1_17`.
3. **Publishing is manual and needs your approval.** Pushing to the shared `looper-code` remote is disabled in this workspace (push URL set to `PUSH-DISABLED-from-bridge-workspace`), so the commit stays local. If the team wants it shared, the user pushes it deliberately from a separate clone, the way the team does (a direct commit to `master` for a single-repo bump, or a `release_0_7_x` branch merged to `master` with a version bump for a full refresh). Never re-enable the push URL without asking.
4. **Recording the new submodule commit** in this workspace repo is skipped while the commit is unpushed (a pointer to an unpushed commit cannot be fetched by teammates); `submodule.looper-code.ignore=all` keeps the workspace clean meanwhile.
5. **Refresh the mirror and the analysis**: re-run `/looper-artifacts-setup` so `looper-code-artifacts\stable-codebase\` matches, then let the reverse-engineering freshness check (`reverse-engineering-freshness.md`) report which repos are BEHIND.

Do not store the branch table anywhere else in this workspace; a second copy goes stale.
