# CCD-502 — Requirements Verification Questions

**Feature**: CCD-502 — Discount schedule not applying in Register
**Stage**: Inception → Requirements Analysis
**Instructions**: Answer each question by putting the letter after the `[Answer]:` tag. If none of the options fit, choose the last option (Other) and describe what you want. Tell me when you're done.

> Please read `root-cause-analysis.md` in this same folder first — it documents three code-verified defects. Several questions below refer to it directly.

---

## Question 1
Which client(s) must be fixed under CCD-502?

The root cause analysis found the reported symptom is produced **independently** on two clients: the WPF POS Register (Finding 1) and the Angular CCOnline Register (Finding 2). The ticket says "Register" without naming which, and reports reproduction on CC17/CC18/CC30 (environments, not clients).

A) Both — WPF POS Register (`golfler_pos_2`) and Angular CCOnline Register (`sgs-cts-angular`). Fixes the defect wherever a user can hit it.

B) WPF POS Register only (`golfler_pos_2`) — CCOnline handled separately under its own ticket

C) Angular CCOnline Register only (`sgs-cts-angular`) — POS handled separately under its own ticket

D) Both clients, plus audit the mobile POS apps (`cc_mobile_pos` Flex/FnB) for the same defect — note these are not cloned in this workspace, so that audit would need a scope/setup change

X) Other (please describe after [Answer]: tag below)

[Answer]: A    

---

## Question 2
Where should schedule enforcement live?

A) **Backend-authoritative** — clients call `GetCurrentDiscounts` (which already filters correctly) and render whatever it returns. Remove/replace the unfiltered feeds. Single source of truth; one place to fix future schedule bugs; requires each client to change which endpoint it calls.

B) **Client-side** — keep clients on `GetDiscounts`, but add `DiscountSchedule` to its projection so each client filters locally (Angular already has the filter; WPF would need one written). Fewer backend changes; duplicates the rule in every client and lets them drift, which is exactly how Finding 3's boundary mismatch arose.

C) **Both (defence in depth)** — backend returns only currently-valid discounts, and clients also re-check the schedule locally so a discount lapsing between refreshes is caught without a round trip.

X) Other (please describe after [Answer]: tag below)

[Answer]: C

---

## Question 3
Should the enforcement also apply at the point a discount is **applied** to an order, not only when the list is displayed?

Today, nothing on the apply/checkout path re-validates the schedule. Even with the list filtered correctly, a discount already selected — or sent by a client that wasn't fixed, or by a replayed/offline request — would still be accepted.

A) Yes — validate on the server when the discount is applied to an order and reject an out-of-schedule discount. Closes the hole for every client at once, including ones not fixed under this ticket.

B) No — display-time filtering only. Smaller change, matches the literal ticket wording, but leaves the apply path unguarded.

C) Yes, but log/report only for this release (record when an out-of-schedule discount is applied without blocking it), then enforce in a follow-up once we see real volume

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 4
What should happen to a discount **already applied** to an open order when its schedule lapses mid-transaction? (e.g. a Happy Hour discount applied at 16:59 on an order still open at 17:01)

A) Keep it — once applied it stays for the life of that order. Least disruptive to staff mid-sale.

B) Remove it automatically and notify the cashier

C) Keep it, but block completing payment until the cashier re-confirms or removes it

D) Undefined — out of scope for this ticket, handle as a separate item

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 5
Finding 3 — should the open-ended-schedule defect and the boundary inconsistency be fixed as part of CCD-502?

`GetCurrentDiscounts` silently drops any schedule with a null `StartDate` or `EndDate`, so an open-ended schedule never applies. This is the *opposite* of the reported bug, but it sits in the code path most likely to be the fix. Separately, the backend treats the schedule end time as exclusive while Angular treats it as inclusive.

A) Yes — fix both as part of this ticket. If we route clients to `GetCurrentDiscounts`, shipping a known defect on that path would trade one bug for another.

B) Fix the null-date defect only; leave the inclusive/exclusive boundary difference for a separate ticket

C) No — strictly fix the reported symptom; raise both as separate tickets

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 6
Which timezone/clock is authoritative for evaluating a schedule?

The backend uses `CommonFunctions.GetCurrentDateTimeOfClub(clubId)` (club-local). The Angular filter uses the **browser's** local clock via `new Date()`. For a club whose staff or browser runs in a different timezone, these disagree.

A) Club-local time is authoritative everywhere — clients must not evaluate schedules against their own device clock

B) Device-local time is acceptable — clubs and their terminals are always in the same timezone in practice

C) Club-local authoritative, and treat any client/club clock divergence as a defect to be logged and surfaced

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 7
How should this be verified before the ticket is closed?

A) Manual test per client against a seeded set of schedules (past, future, current, open-ended, day-of-week edges, time-boundary) — no automated tests added

B) Manual test **plus** automated unit tests on the backend schedule-evaluation logic. Note: `PosApiUnitTest` exists in the solution, and the RE assessment records near-zero backend test coverage, so this may mean establishing a pattern as much as adding a test.

C) Manual test plus automated tests on both backend and Angular filter

D) Whatever the team's standard QA process requires — I'll route it to QA rather than specifying here

X) Other (please describe after [Answer]: tag below)

[Answer]: C 

---

## Question 8 — Construction Methodology
Should Looper be used for the Construction phase of this feature?

A) Yes — use Looper's RePIT process (Research→Plan→Implement→Test): structured research, living plan document, automatic git branching and commits per unit. Recommended for production features touching multiple repos.

B) No — use AIDLC's native Code Generation: plan + generate code directly, no separate harness. Suitable for smaller features or when direct code generation is preferred.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 9 — Security Extensions
Should security extension rules be enforced for this project?

A) Yes — enforce all SECURITY rules as blocking constraints (recommended for production-grade applications)

B) No — skip all SECURITY rules (suitable for PoCs, prototypes, and experimental projects)

X) Other (please describe after [Answer]: tag below)

[Answer]:B

---

## Question 10 — Property-Based Testing Extension
Should property-based testing (PBT) rules be enforced for this project?

A) Yes — enforce all PBT rules as blocking constraints (recommended for projects with business logic, data transformations, serialization, or stateful components)

B) Partial — enforce PBT rules only for pure functions and serialization round-trips (suitable for projects with limited algorithmic complexity)

C) No — skip all PBT rules (suitable for simple CRUD applications, UI-only projects, or thin integration layers with no significant business logic)

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Question 11 — Resiliency Extensions
Should the resiliency baseline be applied to this project?

**What this extension is.** Enabling it applies a set of **directional, design-time best practices** for building resilient systems, derived from the **AWS Well-Architected Framework (Reliability Pillar)**. It steers requirements, design, and code toward fault tolerance, high availability, observability, and recoverability.

**What this extension is NOT.** It does **not** make your workload production-ready, nor certify any availability/RTO/RPO target. It is a starting point, not a substitute for a formal AWS Well-Architected Review.

A) Yes — apply the resiliency baseline as directional best practices and design-time guidance (recommended for business-critical workloads, as an informed starting point that you can validate and harden before go-live)

B) No — skip the resiliency baseline (suitable for PoCs, prototypes, and experimental projects where rapid iteration matters more than reliability)

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Optional — anything else?

If you have context the ticket doesn't capture (customer urgency, a target release, a constraint on which repos can change this cycle, or knowledge of why `RegisterDiscountUpdater` was commented out), add it here.

[Notes]: 
