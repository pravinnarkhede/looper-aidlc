# AIDLC State — CCD-9

| Field | Value |
|-------|-------|
| **Feature** | `CCD-9` |
| **Jira** | [CCD-9](https://clubcaddie.atlassian.net/browse/CCD-9) — *CC \| Feature \| Consolidated Dev - Enhancement Request - Feature Request for Split Checks Option for Multiple Items.* |
| **Jira Type / Priority** | Story / P2 - Urgent |
| **Jira Status** | QA In Progress |
| **Component** | F&B POS |
| **Docs Root** | `aidlc-docs\CCD-9-split-checks-option\` |
| **Session Intent** | **Code review of existing branches** — not a new build |
| **Current Activity** | Fractional-quantity full re-audit (Review) |
| **Last Active** | 2026-09-18 |

---

## Session Intent — Read This First On Resume

This feature folder was **not** created to run a normal Inception → Construction build. CCD-9 has been under
active development by another team since 2021 and is currently in QA. This folder exists to hold **code review
output** against the branches that team produces.

Do not start Requirements Analysis / User Stories / Application Design / Units Generation for CCD-9 unless the
user explicitly asks to take over implementation.

---

## Branches Under Review

| Repo | Branch | SHA (at review time) | Diff base |
|---|---|---|---|
| `golfler_asp_2` | `fractional_release_step28` | `31f2f015077949a64aedfb44ba3a6988179eef38` | `master` (branch described as "updated with master") |
| `golfler_pos_2` | `fractional_release_step6` | `5b3b0b369a0a46342f9a0634d8e333517a1edb05` | resolved empirically via `git merge-base` |

**Source**: Jira comment by Pratiksha Deshmukh, 2026-09-11T05:59:10-0400.

> ⚠️ **Possibly superseded** — Jira's newest comment (2026-09-17) states
> `fractional_release_step_27 created from fractional_release_step28`, and ASP `fractional_release_step29`
> exists on the remote. The user chose to review `step28` as given. Re-check this before acting on the report.

---

## Codebase Location

| Path | Purpose | Notes |
|---|---|---|
| `AIDLC-CCD-9-split-checks-option\golfler_asp_2\` | ASP repo at `fractional_release_step28` | Fresh single-branch clone + fetched `master`, `release_5_8` |
| `AIDLC-CCD-9-split-checks-option\golfler_pos_2\` | POS repo at `fractional_release_step6` | Fresh single-branch clone + fetched `master`, `release_5_8`, `release_5_7` |

Paths are **relative to the bridge workspace root** — re-resolve them against the current working directory on
resume; never treat a stored absolute path as still valid.

**Not usable for this review**: `looper-code-artifacts\stable-codebase\` is a shallow, single-branch clone of
`release_5_8` and does not contain any `fractional_release_*` branch.

---

## Stage Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | Complete | — (brownfield; stable mirror unusable for these branches — fresh clone into `AIDLC-CCD-9-split-checks-option\`) |
| Reverse Engineering | Skipped | `aidlc-docs\reverse-engineering\` (shared, 2026-06-10) |
| Requirements Analysis | N/A | Not a build session — see *Session Intent* above |
| User Stories | N/A | — |
| Workflow Planning | N/A | — |
| Application Design | N/A | — |
| Units Generation | N/A | — |
| **Fractional-Quantity Code Review** | Complete | `aidlc-docs\CCD-9-split-checks-option\review\fractional-quantity-review-2026-09-18.md` |

### Review Result — 2026-09-18

**19 findings**: 3 Critical, 7 High, 5 Medium, 4 Low. **13 of 18** June 2026 action items confirmed closed.

| ID | Severity | Summary |
|---|---|---|
| C1 | Critical | `PosApi.edmx`, `GolferWebApi.edmx`, `GolflerDB.edmx` (all live) + `CourseWebApi.edmx` still map `GF_OrderDetails.Quantity` / `GF_CourseFoodItemDetail.Quantity` as `int` against `DECIMAL(18,2)` columns — 24 live call sites incl. writes |
| C2 | Critical | Spec requires 3 decimal places; implementation is deliberately 2 end-to-end — product decision needed |
| C3 | Critical | Split Items UI / multi-select / sum-to-1 invariant absent — only enabling infrastructure landed |
| H1 | High | `RefundsHandler.cs:746`, `:2076` — June-flagged, still truncating |
| H2 | High | `RefundController.cs` — 6 more quantity truncations in refund paths |
| H3 | High | Loyalty `Math.Floor`→`Math.Ceiling` applied unconditionally — changes points for every order at every club |
| H4 | High | KDS: `GF_OrderDetailsPreparation.Quantity` still `INT` (vs migrated look-alike `GF_OrderDetailPreperation`) |
| H5 | High | `Reports.cs:21607` residual `UnitsSold` truncation + `:386`, `:392` per-line `Convert.ToInt64` sums |
| H6 | High | Combos integer-only at DB, EF and POS layers |
| H7 | High | `RefundOrderPopupViewModel.cs:2906` — modifier quantity rounds to 0 on a 0.5 line |

**Open verification item**: C1's read-path behaviour (EF6 materializing a `DECIMAL` column into an `Int32`-mapped property) was not confirmed at runtime — no build or DB execution was performed. The write-path half is confirmed by inspection.

**Not done, by user decision**: not posted to Jira, not published to the shared `aidlc-docs` repo, `knowledge-base-builder` not invoked.

---

## Review History On This Ticket

| Date | Branches reviewed | Output |
|---|---|---|
| 2026-06-11 | ASP `QuantitySystem_OrderDetails_S16` / POS `ccd9_int_to_fractionalquantity` | Posted to Jira — 10 findings (3 CRITICAL, 4 HIGH, 1 MEDIUM, 1 LOW) |
| 2026-06-11 | Same pair — supplemental: Receive Inventory, PO Receive, Audit Inventory | Posted to Jira — 7 findings (2 CRITICAL, 4 HIGH, 2 MEDIUM) |
| 2026-06-25 | — | Modules/Reports Done vs Pending checklist posted to Jira |
| 2026-09-18 | ASP `fractional_release_step28` / POS `fractional_release_step6` | **This session** — `aidlc-docs\CCD-9-split-checks-option\review\` (local only, not posted) |

---

## Extensions

| Extension | Status |
|---|---|
| Looper (Construction) | Not opted in — review-only session, no construction |
| Security Baseline | Not presented — no Requirements Analysis run |
| Property-Based Testing | Not presented |
| Resiliency Baseline | Not presented |
