# Bridge Configuration

## Workspace Identity

| Field | Value |
|-------|-------|
| **AIDLC Rule Details** | `.aidlc-rule-details\` (local) |
| **Looper Version** | 0.7.4 |
| **Looper Harness** | `looper-code\` (local) |
| **Shared RE Artifacts** | `aidlc-docs\reverse-engineering\` |

---

## Reverse Engineering (Shared — Once Per Codebase)

| Status | Output Path | Date | Source |
|--------|-------------|------|--------|
| Complete (approved 2026-12-04) | `aidlc-docs\reverse-engineering\` | 2026-12-04 | Live scan — `stable-codebase\` (5 repos: golfler_asp_2, golfler_pos_2, sgs-cts-angular, cc_api_manager, cc_membership_portal; branches release_5_16 / release_v1_17) |

---

## Features

Each feature has its own subfolder under `aidlc-docs\{feature-name}\` and its own set of Looper RePIT task workspaces.

---

### Feature: *(none yet)*

> Features are added here when you start an AIDLC session.
> Each feature gets a block like the one below.

---

<!--
FEATURE BLOCK TEMPLATE — copy this for each new feature:

### Feature: {feature-name}

| Field | Value |
|-------|-------|
| **Created** | {date} |
| **Description** | {one-line description} |
| **Workflow Profile** | `bugfix` / `standard` / `full` (see `bridge-overrides\workflow-profiles.md`) |
| **AIDLC Docs Path** | `aidlc-docs\{feature-name}\` |
| **AIDLC Status** | Inception In Progress / Inception Complete / Construction In Progress / Testing / Complete |
| **Last Active** | {date} |

#### AIDLC Inception Progress

| Stage | Status | Output |
|-------|--------|--------|
| Workspace Detection | — | — |
| Reverse Engineering | — | `aidlc-docs\reverse-engineering\` |
| Requirements Analysis | — | `aidlc-docs\{feature-name}\inception\requirements\` |
| User Stories | — | `aidlc-docs\{feature-name}\inception\user-stories\` |
| Workflow Planning | — | `aidlc-docs\{feature-name}\inception\plans\` |
| Application Design | — | `aidlc-docs\{feature-name}\inception\application-design\` |
| Units Generation | — | `aidlc-docs\{feature-name}\inception\units-generation\` |

**Stage Status Values**: `—` · `In Progress` · `Complete` · `Skipped` (Reverse Engineering: `Reused` · `Refreshed` · `Skipped`, per the freshness check). Every stage starts at `—`; the workflow profile decides which ones run.

#### Unit → RePIT Mapping

| # | AIDLC Unit | RePIT Document | Task Workspace | Status | Branch(es) |
|---|-----------|----------------|----------------|--------|------------|
| — | — | — | — | — | — |

**Unit Status**: `Pending` · `In Progress` · `Complete` · `Blocked`
-->

---

## Active Extensions

| Extension | Type | Status |
|-----------|------|--------|
| Looper (Construction) | Opt-in | Presented at Requirements Analysis per feature |
| Security Baseline | Disabled | Opted out (workspace default) — never asked; see CLAUDE.md Extensions Loading |
| Property-Based Testing | Disabled | Opted out (workspace default) — never asked; see CLAUDE.md Extensions Loading |
| Resiliency Baseline | Disabled | Opted out (workspace default) — never asked; see CLAUDE.md Extensions Loading |
