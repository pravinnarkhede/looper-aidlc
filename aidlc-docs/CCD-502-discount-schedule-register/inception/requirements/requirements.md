# CCD-502 — Requirements

**Feature**: Discount schedule not applying in Register
**Jira**: [CCD-502](https://clubcaddie.atlassian.net/browse/CCD-502) — Bug, **P2 Urgent**, labels `CCCritical` / `Discounts` / `Register`
**Reported by**: Patrick Hamilton (submitter) for Prairie Landing Golf Club — reproduced on CC17, CC18, CC30
**Stage**: Inception → Requirements Analysis
**Status**: Awaiting approval

---

## 1. Intent Analysis

| Dimension | Assessment |
|---|---|
| **User request** | Discount schedules are ignored in the Register — a discount with a schedule (including a future-dated one) is always available and applicable |
| **Request clarity** | Clear as a symptom; the *cause* required investigation (see `root-cause-analysis.md`) |
| **Request type** | Bug Fix — with a scoped correctness hardening (Finding 3) approved alongside it |
| **Scope estimate** | **Multiple Components across 3 repos** — `golfler_asp_2` (backend), `golfler_pos_2` (WPF POS), `sgs-cts-angular` (CCOnline) |
| **Complexity estimate** | **Moderate** — the schedule-evaluation rule already exists and is correct; the work is routing clients to it, eliminating duplicate/divergent copies, and closing the apply path |
| **Requirements depth** | **Standard→Comprehensive** — justified by P2 severity, customer-facing money impact, and three repos changing together |

**Why this was more than a one-line fix**: the reported symptom has **two independent causes**, one per client. Fixing either alone leaves the bug live for the other client's users — consistent with the submitter reproducing it across three environments.

---

## 2. Scope

### In scope

| Repo | Why |
|---|---|
| `golfler_asp_2` | Backend — authoritative schedule evaluation, endpoint contracts, apply-path validation, Finding 3 fixes |
| `golfler_pos_2` | WPF POS Register — never evaluates the schedule (Finding 1) |
| `sgs-cts-angular` | CCOnline Register — filter starved of schedule data (Finding 2) |

### Deferred to a follow-up — §4.8, per-line eligibility *(D-12)*

**Section 4.8 (FR-34…FR-43c) is specified but NOT delivered under CCD-502.** It remains in this document as the agreed specification for the follow-up; it is not part of this ticket's Construction, units, or acceptance.

CCD-502 therefore delivers **§4.1–4.7**: schedule-correct discount *availability* (both Registers), attach-time validation, the Finding 3 corrections, club timezone delivery, and applied-discount persistence on save/reopen. That fully resolves the reported defect.

§4.8 adds per-line eligibility — server-owned per-line discount computation, line-splitting on quantity change, and client add-time timestamps — all on the order-write path. Split out so the P2 customer fix is not gated on the riskiest change.

**Acceptance criteria AC-18…AC-27 belong to §4.8 and are likewise deferred.** CCD-502's acceptance set is **AC-01…AC-17**.

### Out of scope

- **Mobile POS apps** (`cc_mobile_pos` Flex / FnB) — not selected (Q1 = A, not D); not cloned in this workspace. Confirmed as a **separate audit ticket** (D-17). **See Risk R-4.**
- **PHP repos** (`cc_api_manager`, `cc_membership_portal`) — no Register surface.
- **Promo code schedule evaluation** — `GolferWebAPI/Controllers/PromoCodeController.cs` (lines 35–70) contains a **third, independent copy** of schedule-evaluation logic. Not changed under this ticket. **See Risk R-3.**
- Discount *configuration* UI (creating/editing schedules) — works correctly today; the defect is in enforcement, not authoring.

---

## 3. Decisions Taken (from stakeholder answers)

Recorded from `requirement-verification-questions.md` and `requirements-clarification-questions.md`.

| # | Decision | Source |
|---|---|---|
| D-1 | Fix **both** Register clients | Q1 = A |
| D-2 | **Defence in depth** — backend authoritative *and* clients re-check locally | Q2 = C |
| D-3 | Server validates the schedule **when a discount is attached** to an order | Q3 = A |
| D-4 | A discount already applied **persists for the life of the order** | Q4 = A |
| D-5 | Validation happens at **attach-time only** — order save/pay never re-validates | Clarification 1 = C |
| D-6 | Offline orders **bypass** schedule validation entirely; reconciled by reporting | Clarification 2 = B |
| D-7 | **Club-local time is authoritative everywhere**; device clock is not | Q6 = A |
| D-8 | Server supplies the club's **IANA timezone** once per session; clients convert | Clarification 3 = A |
| D-9 | Fix Finding 3 in full — null-date handling **and** the time-boundary inconsistency | Q5 = A |
| D-10 | Verification = manual testing **plus** automated tests on backend **and** Angular | Q7 = C |
| D-11 | Construction via **Looper (Path B)**; Security & Resiliency baselines off; **PBT Partial** | Q8 = A, Q9 = B, Q10 = B, Q11 = B |
| **D-12** | **Split delivery — CCD-502 ships §4.1–4.7 only.** §4.8 (per-line eligibility) is **deferred to a follow-up** | R-7 = A |
| **D-13** | Time boundary is **`[StartTime, EndTime)`** — end **exclusive**. A "9–17" schedule is **not** live at exactly 17:00:00 | FR-05 = A |
| **D-14** | Attach-time-only validation accepted as-is; bypass paths not enumerated under this ticket | R-1 = A |
| **D-15** | Offline orders continue to bypass schedule validation | R-2 = A |
| **D-16** | Promo-code evaluator divergence → **separate follow-up ticket** | R-3 = A |
| **D-17** | Mobile POS apps → **separate audit ticket** | R-4 = A |

---

## 4. Functional Requirements

### 4.1 Core schedule semantics (canonical definition)

**FR-01** — A discount with **no** schedule rows MUST be available at all times.

**FR-02** — A discount with **one or more** schedule rows MUST be available only when **at least one** row matches the current club-local moment (rows are OR'd).

**FR-03** — A schedule row matches when **all three** hold:
1. **Date range**: club-local date is within `StartDate`..`EndDate`
2. **Day of week**: the boolean flag for the club-local day is `true`
3. **Time window**: club-local time-of-day is within `StartTime`..`EndTime`

**FR-04 (Finding 3a)** — `StartDate` and `EndDate` are nullable and MUST be treated as **open-ended**:
- `StartDate` null → no lower bound
- `EndDate` null → no upper bound
- both null → date range unbounded; only day-of-week and time window apply

Current backend behaviour compares nullable dates directly, so SQL three-valued logic silently excludes these rows. This MUST be corrected.

**FR-05 (Finding 3b)** — The time window convention MUST be **identical** in every evaluator.

> ✅ **DECIDED (D-13): `StartTime` inclusive, `EndTime` exclusive — `[start, end)`.**
> A "9:00–17:00" schedule is **not** live at exactly 17:00:00.
> Rationale: matches current backend behaviour (so no change for schedules working correctly today), and adjacent windows (09:00–12:00, 12:00–17:00) don't both match at the boundary.
> **Consequence**: the Angular filter, which today treats both bounds as inclusive, MUST be changed to exclusive. This is a deliberate, user-visible behaviour change at the boundary minute in CCOnline and must be covered by AC-13.

**FR-06** — All evaluation MUST be performed against **club-local** date/time, resolved via the club's configured timezone (`GF_CourseInfo.TimeZoneId`). Device/browser clocks MUST NOT be the source of truth. *(D-7)*

**FR-07** — All schedule queries MUST be scoped by `ClubId`, per the platform's application-layer multi-tenancy rule.

### 4.2 Backend — authoritative evaluation

**FR-08** — The backend MUST expose a discount feed for the Register that returns **only currently-valid** discounts, per FR-01..FR-07. `GetCurrentDiscounts` already does this and is the intended basis, subject to the FR-04/FR-05 corrections.

**FR-09** — The schedule-evaluation rule MUST exist in **exactly one** place in the backend and be reused by every caller. Today the logic is duplicated (`DiscountController.GetCurrentDiscounts`, `PromoCodeController`, and the Angular client), which is precisely how the FR-05 divergence arose.

**FR-10** — Any discount feed intended for Register display MUST carry the discount's `DiscountSchedule` rows, so a client can perform the local re-check required by D-2. The login payload (`PosApi/Models/Course.cs`) already does this; `GetDiscounts` does not.

**FR-11 — Do not break configuration screens.** `Discount/GetDiscounts` MUST continue to return **all** non-deleted discounts regardless of schedule. It is consumed by discount settings, department-rule and promo-code configuration screens (`DiscountSettingViewModel`, `AddDiscountPopupViewModel`, `AddDepartmentRulePopupViewModel`, `AddPromoCodesViewModel`, and Angular's settings service), all of which legitimately need the full list. **Filtering this endpoint would break discount administration** — enforcement belongs on the Register feed, not here.

### 4.3 Apply-path validation

**FR-12** — When a discount is **attached** to an order, the server MUST validate it against FR-01..FR-07 and reject it if out of schedule. *(D-3)*

**FR-13** — Order **save** and **payment/completion** MUST NOT re-validate discounts already present on the order. A discount validly attached at 16:59 remains valid on an order paid at 17:01. *(D-4, D-5)*

**FR-14** — Rejection under FR-12 MUST return an actionable message identifying the discount and the reason (out of schedule), so the client can surface it rather than failing opaquely.

**FR-15** — Orders arriving through the **offline sync** path MUST NOT have their discounts schedule-validated. *(D-6)*

**FR-16** — Out-of-schedule discounts accepted via FR-15 SHOULD be recorded such that they are identifiable in reporting, since reporting is the agreed reconciliation mechanism for D-6.

### 4.4 WPF POS Register (`golfler_pos_2`)

**FR-17** — The Register discount list MUST exclude out-of-schedule discounts. It currently filters on `IsDeleted` only (`OrderViewModel.cs` ~line 30556).

**FR-18** — The POS MUST refresh its Register discount list periodically so a discount becomes available/unavailable as its schedule opens and closes, without requiring re-login. `RegisterDiscountUpdater` was built for exactly this and MUST be made functional:
- its timer MUST actually be started (`Start()` is currently never called anywhere in the solution), and
- its callback MUST **assign** the fetched list instead of nulling `CustomDiscount` and discarding the result (the assignment is currently commented out at `RegisterDiscountUpdater.cs:101`)

**FR-19** — Between refreshes, the POS MUST re-check the schedule locally before offering a discount, using club-local time per FR-06. *(D-2)*

**FR-20** — A discount already applied to an open order MUST NOT be removed by a refresh or local re-check. *(D-4)*

### 4.5 CCOnline Angular Register (`sgs-cts-angular`)

**FR-21** — The Register discount list MUST exclude out-of-schedule discounts. `filterDiscountsBySchedule()` (`register.component.ts:11230`) is **correct logic receiving no data** — its source endpoint omits `DiscountSchedule`, so every discount falls through the "no schedule ⇒ always available" branch.

**FR-22** — The Angular Register MUST obtain discounts from a feed that is schedule-filtered server-side **and** includes `DiscountSchedule` rows for the local re-check. *(D-2)*

**FR-23** — `filterDiscountsBySchedule()` MUST be aligned to the canonical semantics: `EndTime` handling per FR-05, and club-local time per FR-06 in place of the current `new Date()` device clock.

### 4.6 Club timezone delivery

**FR-24** — The server MUST supply the club's timezone to both clients, once per session, so they can compute club-local time for the FR-19/FR-23 local re-check. *(D-8)*

**FR-25 — Windows→IANA conversion is required.** `GF_CourseInfo.TimeZoneId` stores a **Windows** timezone identifier (e.g. `"Eastern Standard Time"`, the system default), consumed via `TimeZoneInfo.ConvertTimeBySystemTimeZoneId`. Browsers require **IANA** identifiers (e.g. `America/New_York`). Therefore:
- the WPF client (.NET) can consume the stored Windows ID directly
- the Angular client requires an IANA ID, so the backend MUST map Windows→IANA before sending

> **Implementation note for Application Design**: .NET Framework 4.x has **no built-in** Windows↔IANA conversion (`TimeZoneInfo.TryConvertWindowsIdToIanaId` is .NET 6+). This will need the `TimeZoneConverter` NuGet package or an equivalent mapping table. This is a genuine, non-obvious dependency introduced by D-8 — not a detail to discover during implementation.

**FR-26** — Where a club has no `TimeZoneId` configured, clients MUST follow the existing backend fallback (`"Eastern Standard Time"`) rather than silently defaulting to device time.

### 4.7 Order persistence, save and reopen — the applied discount must survive

**Context — this is a regression the schedule fix would otherwise introduce.**

An order stores its discount as `GF_Order.PredefinedDiscountId` — a bare ID — plus a `DiscountType` string. The order APIs return that raw ID and nothing more (`PosApi/Models/FoodOrder.cs:11346`). The client then resolves it **by looking the ID up in its availability list**:

```csharp
// OrderViewModel.cs:26706
SelectedDiscount = DiscountList.Where(x => x.Id == POSOrder.SelectedDiscount.Id
                                        || x.Title == POSOrder.DiscountType).FirstOrDefault();
```

`DiscountList` is built from `ApplicationData.Instance.CustomDiscount` — the list of *currently available* discounts. The moment that list becomes schedule-filtered (FR-17), this lookup returns **null** for any discount whose schedule has since lapsed, and the reopened order **silently loses its discount** — with no error and a changed total.

This makes FR-13 / D-4 ("a discount already applied persists for the life of the order") unenforceable in practice: the discount would survive in the database but vanish from the UI on reopen.

**The underlying principle: a discount's *availability for selection* and a discount *already attached to an order* are two different concerns and MUST NOT share a data source.**

**FR-27** — An order's applied discount MUST persist for the life of the order regardless of whether that discount is currently within its schedule. Saving, closing, reopening, or reloading an order MUST NOT drop, clear or alter it.

**FR-28** — Order responses MUST return the **full applied discount object**, not just `PredefinedDiscountId`. At minimum: `Id`, `Title`, `ValueType`, `ValuePercentage`, `ValueAmount`, and the discount's associated **department rules**, so the client can render and recompute without consulting the availability list.

**FR-29** — Clients MUST render and evaluate an order's applied discount **from the order payload**, never by lookup into the availability list. The resolution at `OrderViewModel.cs:26706` MUST be changed accordingly, and the Angular Register's equivalent path MUST follow the same rule.

**FR-30** — The recalled discount MUST retain its **department rules** so the order's totals recompute to exactly the values saved. A discount recalled without its rules would silently change the amount owed.

**FR-31** — A discount recalled under FR-27 MUST be retained and displayed on that order, but MUST NOT thereby become selectable for other orders or for new orders. Out-of-schedule discounts remain absent from the availability list (FR-17, FR-21).

**FR-32** — The affected endpoints MUST be identified and updated consistently. Candidates found in `RestConfig.cs` (to be confirmed during Application Design):

| Endpoint | Purpose |
|---|---|
| `Order/Order`, `Order/Get`, `Order/Get2` | Order retrieval |
| `Order/ReOpen`, `Order/ReOpen2` | Order reopen |
| `Order/GetOrderWithSeatsReOpenIntention` | Reopen with seats |
| `Order/OrdersForReOpen` | List of reopenable orders |
| Order save / create | Must echo the applied discount back on save |

> Any endpoint returning an order for display is in scope. A partial rollout across these would produce a discount that survives one reopen path and vanishes on another — harder to diagnose than the original defect.

**FR-33** — Where an order carries a `PredefinedDiscountId` that can no longer be resolved at all (e.g. the discount was **deleted**, not merely out of schedule), the order MUST still load, with the stored discount amount intact, rather than failing. Deletion is a separate case from schedule lapse and MUST NOT be conflated with it.

### 4.8 Per-line-item discount eligibility — ⏸️ **DEFERRED TO FOLLOW-UP (D-12)**

> **Not in CCD-502's scope.** Everything in this section is agreed specification for a follow-up ticket, retained here so the analysis and the code findings behind it aren't lost. Its requirements (FR-34…FR-43c) and acceptance criteria (AC-18…AC-27) are **excluded** from CCD-502's Construction and acceptance.
>
> Under CCD-502 alone, a discount attached to an order applies at **order level** as it does today (§4.3, §4.7) — an order does not yet carry a mix of discounted and undiscounted lines.

**Context.** Sections 4.3 and 4.7 treat the discount as attached to the *order*. That is too coarse for the actual business rule: a happy-hour discount should apply to what was **ordered during happy hour**, not to everything that later lands on the same ticket. An order opened at 16:50 and added to again at 17:10 should carry the discount on the earlier items only.

**Live table**: `GF_OrderDetails`. *(`GF_OrderLineItem` is deprecated and not in use — confirmed by the product owner. All per-line requirements below refer to `GF_OrderDetails`.)*

**Partially feasible on the existing schema — with two real gaps.** `GF_OrderDetails` already has:
- **`DiscountAmount`** (`DECIMAL(18,2) NULL`) — a per-line discount amount ✅
- **`CreatedAt`** (`DATETIME NULL`) — the column exists ⚠️

So an order carrying some discounted and some undiscounted lines **is already representable**. Two things block the rule itself:

**Gap 1 — the timestamp is not actually populated.** `CreatedAt` is `NULL`-able with **no default constraint** (`GolflerDB/dbo/Tables/GF_OrderDetails.sql:13`), and the main POS creation path at `PosApi/Models/FoodOrder.cs:10113` **does not set it** — the object initializer omits `CreatedAt` entirely. The timestamp this whole approach depends on is therefore expected to be `NULL` for POS-created lines today. It must start being written before per-line eligibility can work, and **existing rows cannot be retro-evaluated**.

**Gap 2 — the discount amount is supplied by the client, not computed by the server.** At the same creation site, `DiscountAmount = item.DiscountAmount` — the server stores whatever the client sends, computing a value only when the client sends none. Server-side per-line enforcement therefore requires the server to **compute or validate** the per-line discount rather than trust it. This is a larger change than filtering a list, and it is what makes FR-12's guarantee real rather than advisory.

**FR-34** — Discount eligibility MUST be evaluated **per line item**, not per order. A single order MAY contain some line items carrying the discount and others not.

**FR-35** — A line item qualifies when the discount's schedule (FR-01..FR-07) is satisfied **at the moment that line item was created**. Items added while the schedule is live qualify; items added to the same order after it lapses do not.

**FR-36** — Eligibility MUST be evaluated against `GF_OrderDetails.CreatedAt`, converted from UTC to **club-local** time using the club's `TimeZoneId` (FR-06), before comparison with the schedule's date, day-of-week and time window.

**FR-36a (closes Gap 1) — stamp at add-time in the Register, not at save-time.**

`GF_OrderDetails.CreatedAt` MUST record **when the cashier added the item to the order in the Register**, not when the order was transmitted to the server.

This is required for correctness, not convenience: a cashier can add items at 16:50 and save the order at 17:30. A server-side stamp applied during save would record 17:30 for every line and strip the discount from items that legitimately qualified — producing exactly the failure this section exists to prevent.

Therefore:
- The Register MUST set the line item's `CreatedAt` **at the moment the item is added to the order**, in **UTC**.
- It MUST be carried in the order save payload (`Order/Save3`).

**FR-36c — preserve a supplied timestamp on save.** In `Order/Save3` and every other order-write path, the server MUST:
- **if the incoming line item's `CreatedAt` is not null → preserve it unchanged** (never overwrite with server time)
- **if it is null → set it to `DateTime.UtcNow` server-side** (covers non-POS callers and older clients)

An existing `CreatedAt` MUST NOT be overwritten on any subsequent save, re-save or reopen of the order.

**FR-36d — bound the client-supplied timestamp (required trade-off guard).**

FR-36a is a deliberate, necessary relaxation of D-7: the server cannot know when a cashier tapped an item on a terminal 40 minutes earlier, so this one timestamp must originate at the client. Because it now determines whether a discount is granted, it is **money-bearing input from an untrusted clock** and MUST be bounded. The server MUST reject or clamp a supplied `CreatedAt` that is:
- **in the future** relative to server UTC (beyond a small tolerance for clock skew)
- **earlier than the order's own creation time**
- outside a configurable **maximum age** tolerance

Out-of-bounds values MUST fall back to server time and be logged (NFR-07). Schedule *evaluation* remains club-local per FR-06 — this rule governs only the provenance of the item's own timestamp.

> **Contract note (verified)**: the server-side DTO `OrderDetails2` inherits from `GF_OrderDetails`, so it **already exposes `CreatedAt`** — the API accepts this field today. The POS client's `CreateOrderRequestBody` item model does **not** carry it and must have it added. The change is therefore additive on the wire (NFR-08), with no breaking contract change.

**FR-36b (closes Gap 2)** — The per-line `DiscountAmount` MUST be **computed or validated server-side** against the discount, its department rules, and the line's schedule eligibility. A client-supplied amount MUST NOT be stored unverified. Without this, per-line enforcement is advisory only and a modified or replayed client request bypasses it entirely.

**FR-37** — Where `CreatedAt` is null, the system MUST fall back to the order's creation time. Where neither is available (legacy rows created before FR-36a), the line's **stored `DiscountAmount` MUST be retained unchanged** rather than recomputed — an unresolvable timestamp must never silently alter a saved amount.

**FR-38 (critical)** — Recalculating an order MUST NOT retroactively change the eligibility of line items already computed. Eligibility is a function of **each line's own creation time**, never of "now". Adding an item at 17:10 MUST NOT remove the discount from the item added at 16:50, and re-saving or reopening the order MUST NOT change any line's eligibility.

**FR-39** — The per-line discount MUST be persisted in the existing `GF_OrderDetails.DiscountAmount`. No schema change is required for storage; the work is in populating `CreatedAt` (FR-36a) and computing the amount server-side (FR-36b), not in adding columns.

**FR-40** — Order totals MUST be computed as the sum of line-level amounts, so an order containing a mix of qualifying and non-qualifying items totals correctly.

**FR-41** — Both Registers MUST make it visible **which line items carry the discount and which do not**. A mixed order that shows a single order-level "discount applied" label without per-line indication will read as a pricing error to staff and customers. Receipt output MUST reflect the same.

**FR-42** — Department rules (`GF_DiscountDepartmentRule`) continue to apply per line as they do today, and combine with FR-35: a line qualifies only if it is both within schedule **and** matched by the applicable department rule.

**FR-43 — Quantity increase splits the line when eligibility differs.** *(Confirmed by the product owner; supersedes the earlier "line keeps its original eligibility" assumption.)*

When the quantity of an existing line item is increased, the system MUST evaluate the discount's validity **at the moment of the increase** (club-local, per FR-01..FR-07):

- **If the line carries a discount and that discount is still valid** → increase the quantity on the **existing line**. Its `CreatedAt` and `DiscountAmount` semantics are unchanged.
- **If the discount is no longer valid (or does not apply to the added quantity)** → the additional quantity MUST be added as a **new, separate line item**, with its own `CreatedAt` (the time of the increase) and **no discount**.

**FR-43a — Symmetry.** The same rule applies in the opposite direction: increasing the quantity of an **undiscounted** line while the discount **is** valid MUST place the additional quantity on a **new line carrying the discount**, rather than silently extending the undiscounted line. Eligibility is always determined by when each quantity was added.

**FR-43b — The same item may appear on multiple lines.** A single order MAY therefore contain **two or more lines for the same menu item** with different discount states — e.g. 2 × Beer discounted (added 16:50) and 1 × Beer undiscounted (added 17:10). This MUST be supported end to end:
- both Registers MUST display them as distinct lines with their discount state visible (FR-41)
- receipts MUST print them as distinct lines
- reporting and the **refund path** (`GF_OrderDetails.RefundedOrderLineItemId`) MUST handle them per line, so a partial refund returns the correct per-line amount (see R-10)

**FR-43c — Quantity decrease** operates on the specific line the user is editing. Because differing eligibility now produces distinct lines, no rule is needed for choosing which quantity to remove — the line targeted by the operation is decremented.

**Relationship to earlier decisions.** D-4 ("an applied discount persists for the life of the order") still holds, now at line granularity: a qualifying line keeps its discount for the life of the order (FR-13, FR-27). What changes is that lines added after the schedule lapses never qualify in the first place. Section 4.7's persistence requirements (FR-27..FR-33) apply unchanged — the order must still return its attached discount and rules on reopen so the per-line amounts can be rendered and verified.

---

## 5. Non-Functional Requirements

**NFR-01 — Correctness over convenience.** Schedule evaluation governs money taken at the till. Where behaviour is ambiguous, the interpretation that avoids granting an unintended discount is preferred — except where D-4 explicitly protects an already-applied discount.

**NFR-02 — No regression to discount administration.** Per FR-11, configuration screens must continue to see all discounts. This is the most likely accidental breakage in this ticket.

**NFR-03 — Performance.** The Register discount feed is polled per terminal on a short interval (currently a 1-minute timer). Schedule filtering must not introduce N+1 queries or per-discount round trips. Evaluation should resolve in a single query per refresh.

**NFR-04 — Multi-tenant isolation.** Every query touched by this work must be `ClubId`-scoped. The platform has no database-level row security; application-layer scoping is the only control.

**NFR-05 — Maintainability / single source of truth.** Per FR-09, one evaluator. The presence of three divergent copies is the root cause of the FR-05 inconsistency and must not be increased.

**NFR-06 — Testability (PBT Partial).** Per D-10/D-11, with PBT rules **PBT-02, PBT-03, PBT-07, PBT-08, PBT-09** enforced as blocking:
- Schedule evaluation must be extracted as a **pure function** of (schedule rows, club-local instant) → bool, so it is property-testable independently of EF and HTTP.
- Required coverage: past / future / current schedules; open-ended start, open-ended end, both open (FR-04); day-of-week edges; time-window boundaries (FR-05); multi-row OR (FR-02); unscheduled discounts (FR-01).
- Tests required on **both** the backend and the Angular filter (D-10), including a cross-check that both produce the same verdict for the same input — the specific class of defect that caused FR-05.
- `PosApiUnitTest` exists in the solution; RE records near-zero backend coverage, so this may mean establishing a testing pattern as much as adding tests.

**NFR-07 — Observability.** Rejections under FR-12 and bypasses under FR-15 should be logged with enough context (discount, club, club-local time, schedule evaluated) to diagnose a customer report without reproducing it.

**NFR-08 — Backward compatibility.** POS terminals and browsers update on their own cadence; an older client must not break against the updated backend. Additive contract changes are strongly preferred over altering existing response shapes.

---

## 6. Acceptance Criteria

| # | Given | When | Then |
|---|---|---|---|
| AC-01 | A discount with a **future-dated** schedule | Cashier opens the Register (POS **and** CCOnline) | The discount is **not** listed and cannot be applied — *the reported defect* |
| AC-02 | A discount with a **currently-active** schedule | Cashier opens the Register | The discount **is** listed and applies normally |
| AC-03 | A discount with **no** schedule | Cashier opens the Register | The discount **is** listed — unchanged behaviour (FR-01) |
| AC-04 | A schedule with **null StartDate**, valid otherwise | Register is opened | The discount **is** listed (FR-04) |
| AC-05 | A schedule with **null EndDate**, valid otherwise | Register is opened | The discount **is** listed (FR-04) |
| AC-06 | A schedule valid **only on Tuesdays** | Register is opened on a Wednesday | The discount is **not** listed (FR-03) |
| AC-07 | A schedule ending at 17:00 | Club-local time passes 17:00 with the POS left open | The discount disappears within one refresh interval, without re-login (FR-18) |
| AC-08 | A discount applied to an open order at 16:59 | Order is paid at 17:01 | The discount **remains** and payment succeeds (FR-13, D-4) |
| AC-09 | An out-of-schedule discount posted directly to the attach endpoint | Server processes it | Rejected with an actionable message (FR-12, FR-14) |
| AC-10 | An offline order carrying a now-lapsed discount | Synced after the schedule ended | Accepted, and identifiable in reporting (FR-15, FR-16) |
| AC-11 | A club in a timezone different from the browser/terminal | Register is opened near a schedule boundary | Availability follows **club-local** time (FR-06, FR-24) |
| AC-12 | Discount settings / department-rule / promo-code screens | Opened with out-of-schedule discounts present | **All** discounts still listed (FR-11) |
| AC-13 | Identical schedule + instant | Evaluated by backend and by Angular filter | Both return the same verdict (NFR-06) |
| **AC-14** | Discount applied to an order during happy hour, order saved, **happy hour ends** | Order is **reopened** in the Register | The **same discount is still attached**, with its title, value and department rules intact, and the order total is unchanged (FR-27..FR-30) |
| **AC-15** | That reopened order with a now-lapsed discount | Cashier opens the discount list on **any** order | The lapsed discount is **not offered for selection**, while remaining attached to the order that already has it (FR-31) |
| **AC-16** | An order whose discount was later **deleted** outright | Order is reopened | The order loads successfully with its stored discount amount intact — it does not error (FR-33) |
| **AC-17** | An order with an applied discount | Saved and re-fetched via **every** order retrieval/reopen endpoint | The applied discount is returned in full by each one (FR-28, FR-32) |
| **AC-18** | Happy hour 15:00–17:00; items added at **16:50**, more items added to the **same order** at **17:10** | Order is totalled | The 16:50 items **carry** the discount, the 17:10 items **do not**, and the order total reflects the mix (FR-34, FR-35, FR-40) |
| **AC-19** | That mixed order | Viewed in either Register and on the printed receipt | It is **visibly clear** which lines are discounted and which are not (FR-41) |
| **AC-20** | An order with items discounted at 16:50 | A further item is added at 17:10, then the order is saved and reopened | The 16:50 items **still** carry their discount — eligibility was not recomputed against "now" (FR-38) |
| **AC-21** | Items added to the Register at **16:50**, order **saved at 17:30** | `Order/Save3` processes it | Each line's `CreatedAt` is **16:50**, not 17:30 — so the 16:50 items keep the discount despite the late save (FR-36a, FR-36c) |
| **AC-21a** | A line item arriving with `CreatedAt` **already set** | Order saved, then re-saved and reopened | The original `CreatedAt` is preserved unchanged every time (FR-36c) |
| **AC-21b** | A line item arriving with `CreatedAt` **null** (older client or non-POS caller) | Order saved | The server sets it to UTC now (FR-36c) |
| **AC-21c** | A line item arriving with `CreatedAt` **in the future**, or earlier than the order's creation | Order saved | The value is rejected/clamped, server time is used, and the event is logged (FR-36d) |
| **AC-22** | A client request supplying a `DiscountAmount` for a line whose schedule had lapsed at that line's creation time | Submitted to the server | The server does **not** store the client's amount — it recomputes or rejects (FR-36b) |
| **AC-23** | A legacy order whose lines predate `CreatedAt` being populated | Reopened | Loads with stored discount amounts **unchanged**, not recomputed (FR-37) |
| **AC-24** | A discounted line (2 × Beer, added 16:50); happy hour **still valid** | Cashier increases quantity to 3 | The **existing line** becomes 3 × Beer, all discounted (FR-43) |
| **AC-25** | A discounted line (2 × Beer, added 16:50); happy hour has **ended** | Cashier increases quantity by 1 at 17:10 | A **new line** is created: 1 × Beer, **undiscounted**, `CreatedAt` 17:10 — the original 2 × Beer stay discounted (FR-43) |
| **AC-26** | An **undiscounted** line added at 14:00; happy hour **starts** at 15:00 | Cashier increases quantity by 1 at 15:10 | A **new line** is created carrying the discount; the original line stays undiscounted (FR-43a) |
| **AC-27** | An order containing two lines of the same item with different discount states | Viewed, printed, and **partially refunded** | Both lines appear distinctly with correct discount state, and the refund returns the correct per-line amount (FR-43b) |

---

## 7. Accepted Risks

Consequences of decisions deliberately taken. Recorded, not re-litigated.

| # | Risk | Source | Note |
|---|---|---|---|
| **R-1** | Any path that posts a complete order **without** going through the attach call bypasses schedule enforcement | D-5, D-14 (R-1 = A) | **Accepted as-is, and now open for longer.** The intended closure was FR-36b (server-side per-line computation) — which is deferred with §4.8 under D-12. So this gap persists until the follow-up ships, not just until CCD-502 ships. Deliberately accepted; re-evaluate if the follow-up slips |
| **R-2** | Offline orders can carry out-of-schedule discounts indefinitely | D-6 (Clarification 2 = B) | Explicitly accepted; reconciliation is by reporting (FR-16) |
| **R-3** | **Promo codes keep their own schedule evaluator.** `PromoCodeController` has an independent copy that will not receive the FR-04/FR-05 fixes | Scope | A promo code backed by an open-ended schedule may behave differently from the same discount in the Register. **Recommend a follow-up ticket**; folding it in would also satisfy FR-09 more fully |
| **R-4** | Mobile POS apps (Flex / FnB) consume PosApi and may show the same defect | Q1 = A (not D) | Not investigated — not cloned in this workspace. Recommend a separate audit |
| **R-5** | Local re-check still depends on device clock *accuracy*, even with the correct timezone | D-2 + D-8 | Mitigated: the backend is authoritative (D-2 is defence in depth), so a skewed terminal clock degrades responsiveness, not correctness |
| **R-6** | Discount changes affect order totals and therefore amounts tendered | Inherent | Looper's standing rule is to stop and ask when a change touches payments. Expect `[Human]` gates around the apply/payment path during Construction |
| **R-7** | ✅ **RESOLVED (D-12)** — scope increase from §4.8 | R-7 = A | Split: CCD-502 ships §4.1–4.7; §4.8 deferred to a follow-up. No longer an open risk on this ticket |
| **R-8** | **Legacy orders cannot be re-evaluated.** `CreatedAt` is unpopulated today, so orders created before FR-36a have no timestamp and their per-line eligibility is unknowable | Gap 1 | Mitigated by FR-37 (retain stored amounts). Accept that per-line correctness applies from deployment forward, not retrospectively |
| **R-9** | Inconsistent UTC handling — at least one creation site uses `DateTime.Now` (server-local) rather than `DateTime.UtcNow` (`FoodOrder.cs:2413`) | Code | A line stamped in server-local time would be misplaced relative to a club-local schedule boundary. Audit all timestamp writes touched by FR-36a |
| **R-11** ⏸️ | **A money-bearing value now originates at the terminal.** FR-36a requires the client to stamp `CreatedAt`, so a terminal with a wrong — or deliberately altered — clock could obtain a discount outside its schedule | FR-36a (necessary, per D-4/add-time semantics) | Unavoidable: the server cannot know when an item was added offline or minutes before save. Mitigated by FR-36d bounds checking plus logging (NFR-07). Accepted as the cost of stamping at add-time rather than save-time |
| **R-10** | Mixed-discount orders change how receipts, the discount summary report and refunds present | FR-41 | A partial refund of a mixed order must refund the correct per-line amount. Verify the refund path (`RefundedOrderLineItemId` exists on `GF_OrderDetails`) is not broken by per-line discounts |

---

> **⏸️ Risks deferred with §4.8 (D-12)**: **R-8** (legacy rows have no `CreatedAt`), **R-9** (`DateTime.Now` vs `DateTime.UtcNow` inconsistency), **R-10** (mixed lines affect receipts/reporting/refunds) and **R-11** (terminal-supplied timestamp) all arise from §4.8 and therefore belong to the follow-up, not to CCD-502.
>
> **R-9 is worth pulling forward regardless** — it's a one-line correctness fix (`FoodOrder.cs:2413`), not a design decision, and a server-local timestamp where UTC is expected can misread a club-local boundary. Raise it separately if §4.8 is delayed.
>
> **CCD-502's live risk register is therefore: R-1, R-2, R-3, R-4, R-5, R-6.** All are explicitly accepted with recorded mitigations.

---

## 8. Traceability

| Finding (root-cause-analysis.md) | Requirements |
|---|---|
| **Finding 1** — WPF POS never evaluates schedule; `RegisterDiscountUpdater` dead | FR-17, FR-18, FR-19, FR-20 |
| **Finding 2** — Angular filter starved of `DiscountSchedule` | FR-10, FR-21, FR-22, FR-23 |
| **Finding 3a** — null dates silently exclude open-ended schedules | FR-04 |
| **Finding 3b** — inclusive/exclusive boundary divergence | FR-05, NFR-06 (AC-13) |
| *(new)* Apply path unguarded | FR-12..FR-16 |
| *(new)* Club timezone not available to clients | FR-24, FR-25, FR-26 |
| *(new)* Duplicate evaluators | FR-09, NFR-05, R-3 |
| *(new)* **Reopened order loses its discount** — availability list used as the lookup source for an already-applied discount | FR-27..FR-33, AC-14..AC-17 |

---

## 9. Summary

The schedule-evaluation rule the platform needs **already exists and is broadly correct** (`GetCurrentDiscounts`). The defect is that neither Register client reaches it: the WPF POS ignores schedule data it already receives, and CCOnline runs a correct filter against data it is never sent. The work is therefore less about writing new logic than about **routing both clients to a single authoritative evaluator**, repairing two genuine defects on that evaluator (open-ended dates, boundary convention) before it becomes load-bearing, and closing the apply path so enforcement doesn't depend on client cooperation.

**Delivered scope (D-12)**: CCD-502 is **§4.1–4.7**, acceptance **AC-01…AC-17**. §4.8 (per-line eligibility) is specified and deferred to a follow-up, keeping the P2 customer fix off the order-write path.

**The subtlest part of this work is section 4.7.** Filtering the availability list is necessary but not sufficient, because the Register resolves an order's *already-applied* discount by looking it up in that same list. Filter the list without addressing that, and the fix trades a visible bug (discounts offered when they shouldn't be) for a worse, quieter one: reopened orders silently losing their discount and changing total. Availability and attachment must be separated — the order has to carry its own discount, not a pointer into a list that moves.

The largest hidden cost is not the fix itself but **FR-25** — delivering club timezone to the browser requires a Windows→IANA mapping that .NET Framework 4.x cannot do natively.

The largest regression risk is **FR-11**: filtering the wrong endpoint would break discount administration platform-wide.
