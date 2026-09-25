# CCD-502 — Root Cause Analysis (Pre-Requirements Investigation)

**Purpose**: Ground the requirements in verified code facts rather than assumption.
**Source**: live read of `looper-code-artifacts\stable-codebase\` — `golfler_asp_2` @ `release_5_8`, `golfler_pos_2` @ `release_5_8`, `sgs-cts-angular` @ `release_v1_7`.
**Status**: Findings are code-verified by direct read. Not yet confirmed against a running environment or the customer's data.

---

## Reported Behaviour

A discount with a Discount Schedule attached (e.g. a future-dated schedule) remains available and applicable in the Register. Reproduced by the submitter on CC17, CC18 and CC30 — i.e. environment-independent, pointing to a code defect rather than data or configuration.

---

## The Schedule Data Model

`GF_DiscountSchedule` (`GolflerDataModel/Models/GF_DiscountSchedule.cs`) — a discount may have zero or many schedule rows:

| Column | Type | Note |
|---|---|---|
| `StartDate` / `EndDate` | `DateTime?` | **nullable** — open-ended ranges are representable |
| `StartTime` / `EndTime` | `TimeSpan` | non-null, time-of-day window |
| `Monday`…`Sunday` | `bool` | day-of-week mask |
| `DiscountId`, `ClubId` | `long` | tenant + owner |

The intended semantics: a discount with **no** schedule rows is always available; a discount **with** schedule rows is available only when the current club-local date/time/day satisfies at least one row.

---

## Backend: two endpoints, only one of which filters

`PosApi/Controllers/DiscountController.cs` exposes both:

### `GetDiscounts(long clubId)` — no schedule filtering whatsoever

Returns every `GF_Discount` where `ClubId == clubId && IsDeleted == false`. The projection selects only scalar fields: `Id`, `ClubId`, `Title`, `ValueType`, `ValuePercentage`, `ValueAmount`, `CreatedAt`, `UpdatedAt`, `IsDeleted`.

Critically, **the projection does not include the `DiscountSchedule` collection at all**. Any consumer of this endpoint receives discounts with no schedule information attached.

### `GetCurrentDiscounts(long clubId)` — filters correctly (with caveats)

Resolves club-local time via `CommonFunctions.GetCurrentDateTimeOfClub(clubId)`, then unions:

- discounts with `GF_DiscountSchedule.Count == 0` (unscheduled — always available), and
- discounts whose schedule row satisfies date range, time window, and current day-of-week.

This is the correct implementation of the intended semantics — and it already exists.

---

## Finding 1 — WPF POS Register never evaluates the schedule (primary cause for the POS Register)

**Repo**: `golfler_pos_2`

The Register's discount dropdown is built in `POSApp/POSApp/ViewModels/OrderViewModel.cs` (~line 30556) from `ApplicationData.Instance.CustomDiscount`, filtered by **`IsDeleted == false` only**. No date, time, or day-of-week check is applied anywhere on this path.

`ApplicationData.Instance.CustomDiscount` is populated from:

- `LoginViewModel.cs:2061` — `Model.Record.CustomDiscounts`, i.e. the **login payload**
- `ViewModels/Settings/DiscountSettingViewModel.cs:170` and `AddDiscountPopupViewModel.cs:440` — both fed by the unfiltered `Discount/GetDiscounts` endpoint

The login payload **does** carry schedule data — `PosApi/Models/Course.cs:5533` (and again at `:8712`) projects a nested `DiscountSchedule` collection per discount. So the WPF client receives the schedule and simply never uses it.

**A correct refresh path exists but is dead code.** `POSApp/POSApp/RegisterDiscountUpdater.cs` is a singleton with a one-minute `DispatcherTimer` that calls `GetCurrentDiscounts` — the right endpoint. It is non-functional for two independent reasons:

1. **`Start()` is never called.** The only references to `RegisterDiscountUpdater` anywhere in the solution are its own declaration and a commented-out `Stop()` call in `LoginViewModel.cs:3471`. The timer never starts.
2. **Even if it ran, it would discard the result.** In `timer_Tick`, the response is deserialized, then `ApplicationData.Instance.CustomDiscount` is set to `null` — and the line that would assign the fresh, schedule-filtered list is commented out (`RegisterDiscountUpdater.cs:101`). The net effect of a tick would be to *clear* the discount list, not refresh it.

Additionally, the login payload's `CustomDiscounts` query (`Course.cs:5533`) filters on `ClubId` only — it applies **no `IsDeleted` filter** at the query level, relying on the client to filter. Deleted discounts are shipped to the client and excluded client-side.

---

## Finding 2 — Angular CCOnline filters against data it is never sent (primary cause for CCOnline)

**Repo**: `sgs-cts-angular`

`src/app/register/register.component.ts:11230` implements `filterDiscountsBySchedule()` — a genuine client-side schedule evaluation covering date range, day-of-week and time window, and correctly treating a null `EndDate` as open-ended.

However, the first branch of the filter returns `true` whenever `discount.DiscountSchedule` is missing or empty — i.e. "no schedule means always available".

Angular's only discount fetch is `Discount/GetDiscounts` (`src/app/service/authentication.service.ts:8367`) — the endpoint established above to **omit `DiscountSchedule` from its projection entirely**. `discount.DiscountSchedule` is therefore always `undefined`, the guard always returns `true`, and **every discount is treated as unscheduled and always available**. There is no reference to `GetCurrentDiscounts` anywhere in the Angular repo.

The filter logic is correct; it is starved of input. This is a contract mismatch between client and endpoint, not a logic error in the filter.

---

## Finding 3 — `GetCurrentDiscounts` mishandles open-ended schedules (latent, affects the correct endpoint)

**Repo**: `golfler_asp_2`

The date predicate compares `StartDate` and `EndDate` directly against the club-local date. Both columns are `DateTime?`. In EF/SQL three-valued logic a comparison against `NULL` yields `NULL`, which fails the `WHERE` clause. Any schedule row with an open-ended start or end — which the schema explicitly permits, and which the Angular filter explicitly handles — is therefore **silently excluded**, making its discount unavailable when it should be available.

This is the inverse of the reported symptom and would not be caught by testing the reported scenario alone. It matters because Findings 1 and 2 will most likely be fixed *by routing clients to this endpoint*, at which point this defect becomes live.

Two lesser inconsistencies on the same path:

- Unscheduled discounts are matched with `d.IsDeleted == false`, while scheduled ones use a redundant `IsDeleted == null || IsDeleted == false`. `GF_Discount.IsDeleted` is a non-nullable `bool`, so the null branch is vestigial — harmless but divergent.
- Time-window bounds are asymmetric: start is inclusive but end is exclusive. The Angular filter treats **both** bounds as inclusive. The two clients therefore disagree on behaviour in the final minute of a window. A deliberate convention should be chosen and applied to both.

---

## Summary

| # | Defect | Repo | Effect |
|---|---|---|---|
| 1 | Register builds discount list from login/settings payload, filtered on `IsDeleted` only; the schedule-aware refresh path (`RegisterDiscountUpdater`) is never started and discards its result | `golfler_pos_2` | Scheduled discounts always available in POS Register |
| 2 | `filterDiscountsBySchedule()` receives no `DiscountSchedule` because `GetDiscounts` omits it from its projection | `sgs-cts-angular` + `golfler_asp_2` | Scheduled discounts always available in CCOnline Register |
| 3 | Null `StartDate`/`EndDate` comparisons exclude open-ended schedules; inclusive/exclusive time bounds differ between clients | `golfler_asp_2` | Open-ended schedules never apply; last-minute boundary disagreement |

Findings 1 and 2 each independently produce the reported symptom on their respective client, which is consistent with the submitter reproducing it across three environments. Finding 3 does not cause the reported symptom but sits directly in the path of the most likely fix.

**Not yet determined** (see `requirement-verification-questions.md`): which client(s) are in scope, whether the fix should centralise on the backend endpoint or be applied per client, and how an already-applied discount should behave when its schedule lapses mid-order.
