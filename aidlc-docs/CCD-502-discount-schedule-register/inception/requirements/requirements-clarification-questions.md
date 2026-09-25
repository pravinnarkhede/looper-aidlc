# CCD-502 — Requirements Clarification Questions

**Stage**: Inception → Requirements Analysis (contradiction/ambiguity resolution)
**Why this file exists**: your answers are recorded and mostly consistent, but two of them interact in a way that changes the implementation materially. AIDLC requires these be resolved before requirements are written, rather than me picking an interpretation for you.

Same format as before — put the letter after each `[Answer]:` tag and tell me when you're done. **3 questions.**

---

## Conflict 1: Q3 (validate on apply) vs Q4 (already-applied discount stays)

You answered **Q3 = A** — the server validates on apply and rejects an out-of-schedule discount — and **Q4 = A** — a discount already applied stays for the life of the order.

These are compatible only if "apply" means *the moment the discount is first attached*. They conflict the moment an order is **saved, re-sent or paid** with a discount already on it: a Happy Hour discount legitimately applied at 16:59 on an order paid at 17:01 would be re-validated and rejected by a naive server-side check, which is exactly the outcome Q4 = A says you don't want.

Concretely, the server has to be able to tell "the cashier is adding this discount now" apart from "this discount was already on the order".

### Clarification Question 1
How should the server decide whether an incoming order's discount is valid?

A) **Validate only newly-added discounts.** The server compares the incoming order against the stored order; a discount already present is left alone, a newly-appearing one must be in schedule. Honours Q4 exactly. Requires the apply path to diff against stored order state.

B) **Validate against an "applied at" timestamp.** The order records when each discount was attached; the server checks the schedule was valid *at that timestamp*, not at submission time. Honours Q4, gives a clean audit trail, survives offline replay. Requires storing the timestamp (likely a schema change).

C) **Validate at attach-time only; never re-validate on save or payment.** The dedicated "apply discount" call enforces the schedule; order save/pay accepts whatever is on the order. Simplest, honours Q4 — but anything that posts a complete order without going through the attach call bypasses enforcement entirely.

D) **Re-validate on every submission, and accept that a lapsed discount is stripped at payment.** This overrides your Q4 = A answer in favour of strict enforcement — only choose this if you'd rather have hard enforcement than mid-sale stability.

X) Other (please describe after [Answer]: tag below)

[Answer]: C

---

## Ambiguity 2: offline and queued orders

The WPF POS stores orders offline (`ApplicationData.Instance.LoadOfflineOrderFromStorage()` in `LoginViewModel.cs`) and syncs them later. With server-side validation now on the apply path (Q3 = A), an order created offline at 16:30 and synced at 18:00 will be validated at a moment when its discount is no longer in schedule.

This is the same shape as Conflict 1 but it can't be solved by "don't re-validate", because for the server the synced order *is* a first submission.

### Clarification Question 2
How should the server treat a discount on an offline order that is synced after its schedule lapsed?

A) Accept it — trust the offline timestamp the client sends, and validate the schedule against that time rather than sync time. Consistent with Q4 = A. Depends on the client's clock, which Q6 = A says is not authoritative.

B) Accept it unconditionally — offline orders bypass schedule validation entirely and are reconciled by reporting, not by rejection

C) Reject it — offline orders are validated at sync time like any other submission, and staff handle the rejection manually

D) Out of scope for CCD-502 — keep current offline behaviour untouched and raise separately

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Ambiguity 3: Q2 (clients also filter locally) vs Q6 (club-local time is authoritative)

You answered **Q2 = C** — defence in depth, clients re-check the schedule locally between refreshes — and **Q6 = A** — club-local time is authoritative and *"clients must not evaluate schedules against their own device clock"*.

A local re-check needs a clock. Q6 = A rules out the device clock, so the client needs club-local time from somewhere. Today the Angular filter uses `new Date()` (device clock) and the WPF client has no local filter at all, so this has to be decided rather than inherited.

### Clarification Question 3
How should a client obtain club-local time for its local re-check?

A) **Server sends the club's IANA timezone** (e.g. `America/Chicago`) once per session; the client converts its own UTC to club-local. Handles DST correctly, survives long sessions, one small payload addition.

B) **Server sends club-local "now" with each discount refresh**; the client offsets from that using elapsed monotonic time. No timezone database needed on the client; drifts if a refresh is missed and needs care across sleep/resume.

C) **Server sends a fixed UTC offset** for the club. Simplest, but wrong across a DST boundary — which for a golf club spans the middle of the season.

D) Drop the local re-check — keep Q6 = A strictly and let the backend be the only evaluator, downgrading Q2 from C to A. Fewer moving parts; a discount can be up to one refresh interval stale.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Optional

Anything else relevant to the above — e.g. whether a schema change is acceptable this cycle (relevant to Clarification 1 option B), or a target release for CCD-502.

[Notes]: 
