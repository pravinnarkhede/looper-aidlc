# CCD-502 — Risk Decisions

**Stage**: Inception → Requirements Analysis (optional risk closure)
**Purpose**: Close the five accepted risks that are genuinely yours to decide, rather than letting them stand by default.

**These do not gate approval.** Every risk below already has a recorded default in `requirements.md` §7 — leaving a question unanswered keeps that default. What's blocking Workflow Planning is only the two open items at the end of this file.

Same format: letter after each `[Answer]:` tag, then tell me you're done.

> Not listed here: **R-6** (discounts touch payments), **R-8** (legacy rows have no timestamp), **R-9** (`DateTime.Now` inconsistency), **R-10** (mixed lines affect receipts/reporting/refunds). Those aren't decisions — they're inherent to the domain or facts about the codebase, handled by doing the work and verifying it. **R-5** and **R-11** are also excluded: each is removable only by reversing a choice you made deliberately (client-side re-check; add-time stamping), and both are already mitigated.

---

## R-7 — Delivery split *(the significant one)*

Section 4.8 (per-line eligibility) has grown well beyond the reported defect: the server must own per-line discount computation (FR-36b), line-splitting on quantity change (FR-43), and a client-supplied timestamp (FR-36a) — all on the **order-write path**, the busiest and highest-risk path in the POS. Sections 4.1–4.7 are by comparison a contained read-path fix that fully resolves what Prairie Landing reported.

### Question R-7
How should CCD-502 be delivered?

A) **Split — ship 4.1–4.7 first** as the urgent P2 fix, take 4.8 as a separate later phase or its own ticket *(recommended — gets the customer fix out fast and keeps the write-path change out of a P2 rush)*

B) **Single delivery** — 4.1–4.8 together as one feature, one release. Complete and internally consistent, but the P2 fix waits on the riskiest part

C) **Single feature, phased construction** — one ticket and one RePIT, with 4.1–4.7 as early phases and 4.8 as later phases, released together

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## R-1 — Write paths that bypass attach-time validation

You chose validation at attach-time only (Clarification 1 = C), so any path posting a complete order without going through the attach call isn't schedule-checked.

**Worth knowing**: if 4.8 ships, **FR-36b largely dissolves this** — once the server computes per-line discounts, every write path is enforced as a side effect.

### Question R-1
How should this be handled?

A) **Accept as-is** — attach-time only; rely on FR-36b to close it when 4.8 ships

B) **Enumerate and close** — Application Design identifies every order-write path and adds validation to each, independent of 4.8

C) **Accept, but log** — don't block bypassing writes, but record them so real exposure is measurable before deciding

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## R-2 — Offline orders bypass schedule validation

You chose that offline orders bypass validation entirely, reconciled by reporting (Clarification 2 = B).

### Question R-2
Confirm or revise?

A) **Keep** — offline orders bypass validation; reconcile via reporting (FR-15, FR-16)

B) **Validate against the offline timestamp** the client sends, rather than sync time — now more feasible, since FR-36a already introduces client-supplied item timestamps with FR-36d bounds checking

C) **Reject** out-of-schedule discounts on sync; staff handle it manually

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## R-3 — Promo codes keep their own schedule evaluator

`GolferWebAPI/Controllers/PromoCodeController.cs` (lines 35–70) contains a **third independent copy** of schedule-evaluation logic. It will not receive the FR-04 (open-ended dates) or FR-05 (boundary) fixes, so a promo code backed by the same discount may behave differently from the Register.

### Question R-3
Bring promo codes into scope?

A) **Separate follow-up ticket** — note the divergence, fix later *(current default)*

B) **In scope now** — refactor `PromoCodeController` onto the shared evaluator as part of this ticket, satisfying FR-09 properly

C) **Leave permanently** — promo-code scheduling is intentionally independent

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## R-4 — Mobile POS apps

`cc_mobile_pos` (Flex and FnB) consume PosApi and may carry the same defect. They are **not cloned** in this workspace, so including them needs a repo/setup change.

### Question R-4
How should the mobile apps be handled?

A) **Separate audit ticket** — out of scope here *(current default)*

B) **Audit now** — add both to the workspace and check whether they share the defect, before deciding whether to fix under CCD-502

C) **Not affected** — I know these don't use the discount Register path

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Still blocking approval

These two are not risks — they're open specification decisions, repeated here so everything is in one place.

### Question FR-05 — Time boundary
Is a "9:00–17:00" schedule still live at exactly **17:00:00**?

A) **No — end exclusive `[start, end)`** *(proposed)*. Matches current backend behaviour, so nothing working today changes; adjacent windows don't overlap. Angular is aligned to the backend.

B) **Yes — end inclusive `[start, end]`**. Matches the current Angular filter and arguably matches what a user setting "9 to 5" expects. Changes existing backend behaviour at the boundary minute.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

### Question — Anything else before Workflow Planning?

Target release, or a constraint on which repos can change this cycle.

[Notes]: 
