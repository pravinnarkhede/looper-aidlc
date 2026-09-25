# CCD-1406 — Requirements Verification Questions

**Feature**: CCD-1406 — CC | Stability | Check if Duplicate Class assigned to Members
**Stage**: INCEPTION — Requirements Analysis
**Created**: 2026-09-21T13:43:08Z

The root cause is already established — see
[`root-cause-analysis.md`](root-cause-analysis.md). These questions scope **what to build**, not
what went wrong.

Please answer each question by filling in the letter choice after the `[Answer]:` tag.
If none of the options match, choose the last option (Other) and describe your preference.
Let me know when you're done.

---

## Question 1
What is the scope of this ticket's deliverable?

A) **Fix only** — implement the code fix that prevents new duplicates from being created

B) **Fix + data cleanup** — code fix, plus a one-off remediation of duplicate rows that already exist on CC16/CC32 (and their orphaned `GF_MembershipRecurringBillingItem` rows)

C) **Fix + data cleanup + detection** — the above, plus a recurring check/report so QA can keep monitoring for duplicates across environments (the ticket's original "check for 4 weeks" ask)

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 2
Which layer(s) should the fix cover? (See options A–F in §8 of the root cause analysis.)

A) **Server only** — fix the payload-sourced validation in `AddClassTypes` (option A + B). Hardens every caller at once, including the Angular and membership-portal paths. Lowest risk, no POS release needed.

B) **Server + POS client** — the server fix, plus reconciling `response.Record` back into the POS in-memory collection so IDs are never stale (option A + B + D + E). Fixes the trigger as well as the symptom.

C) **Server + POS client + DB constraint** — the above, plus a filtered unique index as a last-resort backstop (option A + B + C + D + E). Strongest guarantee, but requires existing duplicates to be cleaned up before the index can be created.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 3
When the server detects that the customer already has an active, overlapping assignment of the same class, how should it respond?

A) **Reject with an error message** — consistent with the existing behaviour for the in-payload case ("Membership already has the active class...")

B) **Silently ignore the duplicate entry** — save everything else in the request and return success, so a stale client does not surface a confusing error to the user

C) **Reject, but with a distinct message** identifying it as an already-saved class so POS can auto-refresh its list rather than showing a hard error

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Question 4
What exactly defines a "duplicate" for the purpose of this validation?

A) **Same `CustomerId` + `ClassTypeId`, both active** (`Status = 'A'`, `IsActive = 1`) — regardless of dates

B) **Same `CustomerId` + `ClassTypeId` with overlapping effective/expiry ranges** — mirrors the existing overlap logic, so a genuinely sequential re-assignment after expiry stays legal

C) **Same `CustomerId` + `ClassTypeId` + same `EffectiveDate`** — narrowest definition, catches only the exact re-submit case

X) Other (please describe after [Answer]: tag below)

[Answer]: C

---

## Question 5
Which repositories are in scope for this change?

A) `golfler_asp_2` only (PosApi server-side fix)

B) `golfler_asp_2` + `golfler_pos_2` (server + WPF POS client)

C) `golfler_asp_2` + `golfler_pos_2` + `sgs-cts-angular` (server + POS + web client)

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 6
The analysed source is the read-only mirror at `release_5_8`, but the incident occurred on CC16 on 2026-09-14. Before scoping the fix, should the actual deployed build be verified?

A) **Yes — verify first**, confirming whether the CCD-1361 guard (line 244) and the current ViewModel structure were deployed to CC16 at the time. May change which client screen is implicated.

B) **No — proceed against `release_5_8`**, since the payload-sourced validation defect at line 258 exists in the current code regardless and is what needs fixing going forward

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 7: Construction Methodology
Should Looper be used for the Construction phase of this feature?

A) Yes — use Looper's RePIT process (Research→Plan→Implement→Test): structured research, living plan document, automatic git branching and commits per unit. Recommended for production features touching multiple repos.

B) No — use AIDLC's native Code Generation: plan + generate code directly, no separate harness. Suitable for smaller features or when direct code generation is preferred.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 8: Security Extensions
Should security extension rules be enforced for this project?

A) Yes — enforce all SECURITY rules as blocking constraints (recommended for production-grade applications)

B) No — skip all SECURITY rules (suitable for PoCs, prototypes, and experimental projects)

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Question 9: Resiliency Extensions
Should the resiliency baseline be applied to this project?

**What this extension is.** Enabling it applies a set of **directional, design-time best practices** for building resilient systems, derived from the **AWS Well-Architected Framework (Reliability Pillar)** and resilience-review guidance. It steers requirements, design, and code toward fault tolerance, high availability, observability, and recoverability — covering 15 practice areas across business goals, change management, observability, high availability, disaster recovery, and continuous improvement.

**What this extension is NOT.** Enabling it does **not** make your workload production-ready, nor does it certify or guarantee any availability, RTO, or RPO target. It is a **starting point** that scaffolds good resiliency decisions early — it is not a substitute for a formal **AWS Well-Architected Review** of the built system.

Treat the output as a well-grounded **first draft of your resiliency posture** to build on and validate — not a finished, production-certified result.

A) Yes — apply the resiliency baseline as directional best practices and design-time guidance (recommended for business-critical workloads, as an informed starting point that you can validate and harden before go-live)

B) No — skip the resiliency baseline (suitable for PoCs, prototypes, and experimental projects where rapid iteration matters more than reliability)

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Question 10: Property-Based Testing Extension
Should property-based testing (PBT) rules be enforced for this project?

A) Yes — enforce all PBT rules as blocking constraints (recommended for projects with business logic, data transformations, serialization, or stateful components)

B) Partial — enforce PBT rules only for pure functions and serialization round-trips (suitable for projects with limited algorithmic complexity)

C) No — skip all PBT rules (suitable for simple CRUD applications, UI-only projects, or thin integration layers with no significant business logic)

X) Other (please describe after [Answer]: tag below)

[Answer]:C
