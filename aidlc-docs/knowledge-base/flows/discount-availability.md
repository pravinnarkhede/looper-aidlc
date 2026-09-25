---
title: Discount Availability Flow (Register / CCOnline)
tags: [discounts, discount-scheduling, register, pos, cconline, CCD-502]
source_features: [CCD-502]
last_updated: 2026-09-17
related_files:
  - golfler_asp_2\PosApi\Controllers\DiscountController.cs
  - golfler_asp_2\PosApi\Controllers\DiscountScheduleController.cs
  - golfler_asp_2\PosApi\Models\Course.cs
  - golfler_pos_2\POSApp\POSApp\RegisterDiscountUpdater.cs
  - golfler_pos_2\POSApp\POSApp\ViewModels\OrderViewModel.cs
  - golfler_pos_2\POSApp\POSApp\ViewModels\LoginViewModel.cs
  - golfler_pos_2\POSApp\POSApp\ViewModels\Settings\DiscountSettingViewModel.cs
  - golfler_pos_2\POSApp\POSApp\ViewModels\AddDiscountPopupViewModel.cs
  - sgs-cts-angular\src\app\register\register.component.ts
  - sgs-cts-angular\src\app\service\authentication.service.ts
  - aidlc-docs\CCD-502-discount-schedule-register\inception\requirements\root-cause-analysis.md
---
# Discount Availability Flow (Register / CCOnline)

## Overview

Two backend endpoints exist for fetching a club's discounts, and each of the two Register clients (WPF POS, Angular CCOnline) wires itself to a different combination of endpoint and client-side logic. Only one path currently produces schedule-correct results end to end. This flow describes what each endpoint returns and how each client consumes it, as verified by direct code read (`golfler_asp_2` @ `release_5_8`, `golfler_pos_2` @ `release_5_8`, `sgs-cts-angular` @ `release_v1_7`).

## Steps

### 1. Backend exposes two discount-fetch endpoints with different contracts

Both live in `PosApi/Controllers/DiscountController.cs`:

- **`GetDiscounts(clubId)`** — returns every `GF_Discount` for the club with `IsDeleted == false`, projected to scalar fields only (`Id`, `ClubId`, `Title`, `ValueType`, `ValuePercentage`, `ValueAmount`, `CreatedAt`, `UpdatedAt`, `IsDeleted`). **Does not include the `DiscountSchedule` collection at all** — it is not merely unfiltered, the schedule data is absent from the response shape entirely. No schedule evaluation happens here because there is nothing to evaluate.
- **`GetCurrentDiscounts(clubId)`** — resolves club-local time via `CommonFunctions.GetCurrentDateTimeOfClub(clubId)`, then returns the union of (a) discounts with zero schedule rows and (b) discounts with at least one schedule row matching current club-local date/time/day. This is the endpoint that implements the intended availability semantics (see `business-logic/discounts.md`), modulo the open-ended-range defect noted there.

### 2. Login payload separately carries schedule data, unfiltered by availability

`PosApi/Models/Course.cs` (~line 5533, and again ~line 8712) projects a nested `DiscountSchedule` collection per discount as part of the POS **login payload** (`Course` / `CustomDiscounts`). This query filters on `ClubId` only — no `IsDeleted` filter at the query level, so deleted discounts are shipped to the client and must be filtered client-side. This is a third distinct data path, separate from both controller endpoints above.

### 3. WPF POS Register consumes the login payload, not the schedule-aware endpoint

```mermaid
flowchart LR
    Login[Login payload<br/>Course.cs CustomDiscounts] -->|schedule data present<br/>but unused| AppData[ApplicationData.Instance.CustomDiscount]
    GetDiscountsEP[GetDiscounts endpoint<br/>no schedule data] --> SettingsVM[DiscountSettingViewModel /<br/>AddDiscountPopupViewModel]
    SettingsVM --> AppData
    AppData -->|filter: IsDeleted == false only| OrderVM[OrderViewModel<br/>Register discount dropdown]
    GetCurrentDiscountsEP[GetCurrentDiscounts endpoint<br/>schedule-correct] -.->|dead code path| Updater[RegisterDiscountUpdater<br/>1-min DispatcherTimer]
    Updater -.->|never started, discards result| AppData
```

- `ViewModels/OrderViewModel.cs` builds the Register's discount dropdown from `ApplicationData.Instance.CustomDiscount`, filtered only by `IsDeleted == false` — no date, time, or day-of-week check anywhere on this path.
- `ApplicationData.Instance.CustomDiscount` is populated from two sources: the login payload (`LoginViewModel.cs`, which *does* include schedule data) and the Settings/Add-Discount popup view models (fed by the unfiltered `GetDiscounts` endpoint, which does *not* include schedule data). Neither path evaluates the schedule before the data reaches the Register.
- A correct refresh path exists (`RegisterDiscountUpdater.cs`) — a singleton with a one-minute timer that calls the schedule-correct `GetCurrentDiscounts` endpoint — but as of `release_5_8` it is dead code: `Start()` is never invoked anywhere in the solution, and even its `timer_Tick` handler discards the fresh result (sets the discount list to `null`; the line that would assign the schedule-filtered list is commented out). **This is the primary defect for the WPF POS Register, tracked under CCD-502.**

### 4. Angular CCOnline has correct filter logic starved of the data it needs

- `register.component.ts` (`filterDiscountsBySchedule()`) implements genuine client-side schedule evaluation — date range, day-of-week, time window — and correctly treats a null `EndDate` as open-ended.
- However, its first branch returns "available" whenever `discount.DiscountSchedule` is missing or empty (the same "no schedule = always available" rule as the backend's intended semantics).
- CCOnline's only discount fetch (`authentication.service.ts`) calls `Discount/GetDiscounts` — the endpoint that omits `DiscountSchedule` from its projection entirely. `discount.DiscountSchedule` is therefore always `undefined` on the client, the "no schedule" branch always fires, and every discount is treated as unscheduled and always available. There is no reference to `GetCurrentDiscounts` anywhere in the Angular repo. **This is a contract mismatch between client and endpoint, not a defect in the filter logic itself — tracked under CCD-502.**

### 5. Net effect as of `release_5_8` / `release_v1_7`

Neither Register client currently produces schedule-correct discount availability, but for two independent reasons on two independent paths: WPF POS never runs schedule evaluation on the data it has, and Angular CCOnline runs correct schedule evaluation on data it never receives. Any fix that routes a client to `GetCurrentDiscounts` will also need to account for the open-ended-range and inclusive/exclusive time-bound defects documented in `business-logic/discounts.md`, since those currently live only in the path that isn't being exercised by either client.

## Open Questions

None recorded here — CCD-502's requirements (which client(s) to fix, whether to centralize on the backend endpoint, behavior of an already-applied discount when its schedule lapses mid-order) are still open and are tracked in `aidlc-docs\CCD-502-discount-schedule-register\inception\requirements\`, not in this knowledge base, until approved.
