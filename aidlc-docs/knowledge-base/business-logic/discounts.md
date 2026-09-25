---
title: Discount Rules and Scheduling
tags: [discounts, discount-scheduling, pos, register, CCD-502]
source_features: [CCD-502]
last_updated: 2026-09-17
related_files:
  - golfler_asp_2\GolflerDataModel\Models\GF_DiscountSchedule.cs
  - golfler_asp_2\GolflerDataModel\Models\GF_Discount.cs
  - golfler_asp_2\PosApi\Controllers\DiscountController.cs
  - aidlc-docs\CCD-502-discount-schedule-register\inception\requirements\root-cause-analysis.md
---
# Discount Rules and Scheduling

## Overview

A `GF_Discount` (club-level discount, e.g. a percentage or fixed-amount reduction) can optionally carry one or more `GF_DiscountSchedule` rows that restrict *when* the discount is allowed to apply. The scheduling model is intentionally simple — date range, time-of-day window, day-of-week mask — and rows are additive (OR'd), not restrictive (AND'd), so a discount can have several independent windows of availability.

## Rules

### Discount Schedule data model

`GF_DiscountSchedule` (`GolflerDataModel/Models/GF_DiscountSchedule.cs`) belongs to a `GF_Discount` via `DiscountId` and is scoped by `ClubId`. A discount may have zero or many schedule rows:

| Column | Type | Note |
|---|---|---|
| `StartDate` / `EndDate` | `DateTime?` | Nullable — open-ended ranges are a legal, intended representation (e.g. "starts 6/1, no end date" or "no start, ends 12/31"). |
| `StartTime` / `EndTime` | `TimeSpan` | Non-null — every schedule row has a concrete time-of-day window. |
| `Monday` … `Sunday` | `bool` | Day-of-week mask — a row applies only on the days flagged `true`. |

### Discount availability semantics (intended)

- A discount with **no** schedule rows is always available — scheduling is opt-in, not the default.
- A discount **with** schedule rows is available only when the current **club-local** date/time/day-of-week satisfies **at least one** row (rows are OR'd, not AND'd) — this lets a single discount have e.g. both a "weekday afternoons" window and a separate "weekend mornings" window.
- Time is evaluated in **club-local time**, not device-local time or server/UTC time — resolved via `CommonFunctions.GetCurrentDateTimeOfClub(clubId)`. This matters for clubs outside the server's or the POS device's time zone.
- Deleted discounts (`IsDeleted == true`) are never available regardless of schedule.

### Known defect — open-ended schedule ranges silently excluded (as of `golfler_asp_2` @ `release_5_8`)

The backend's schedule-matching query (`DiscountController.GetCurrentDiscounts`, see `flows/discount-availability.md`) compares `StartDate`/`EndDate` directly against the club-local date. Because both columns are nullable `DateTime?`, a comparison against `NULL` evaluates to `NULL` in EF/SQL three-valued logic, which fails the `WHERE` clause. Any schedule row with an open-ended start or end date — a combination the schema explicitly permits and that other code (the Angular client's own filter logic) explicitly handles — is therefore silently treated as never matching, making that discount wrongly unavailable rather than available. Tracked under CCD-502; not yet fixed at `release_5_8`.

### Known inconsistency — inclusive/exclusive time-window bounds disagree across clients (as of `golfler_asp_2` @ `release_5_8` / `sgs-cts-angular` @ `release_v1_7`)

The backend's schedule matcher treats `StartTime` as inclusive but `EndTime` as exclusive. The Angular client's own client-side schedule filter (`filterDiscountsBySchedule`) treats both bounds as inclusive. The two evaluators therefore disagree on whether a discount is available in the final minute/instant of its window. No canonical convention has been chosen yet; whichever endpoint/client ends up authoritative for schedule evaluation should apply one consistent rule. Tracked under CCD-502.

### Known inconsistency — redundant IsDeleted null-check (as of `golfler_asp_2` @ `release_5_8`)

`GetCurrentDiscounts` filters unscheduled discounts with `IsDeleted == false` but scheduled discounts with `IsDeleted == null || IsDeleted == false`. `GF_Discount.IsDeleted` is a non-nullable `bool`, so the null branch is dead/vestigial — harmless, but a divergence worth cleaning up if the query is touched again.
