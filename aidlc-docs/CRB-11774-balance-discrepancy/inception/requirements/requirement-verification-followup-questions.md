# Follow-Up Questions — CRB-11774

**Stage**: Inception → Requirements Analysis (Step 6, follow-up round)
**Created**: 2026-09-21T07:29:32Z
**Why these exist**: analysing your answers surfaced one genuine conflict and one gap. Both change what gets built, so I would rather settle them than guess.

> `requirements.md` is already drafted and assumes **11 = A** and **12 = A**. If you agree with both, just say so and the draft stands unchanged. If not, I amend FR-2 / FR-3 accordingly.

---

## Question 11
**Your Q2 and Q3 answers conflict, and I need one of them refined.**

- **Q3 = B**: a combo priced below its component sum is *legitimate and deliberate* — it is a combo discount.
- **Q2 = A**: bulk import must **block** a row where the combo price differs from the component sum.

Taken literally together, Eagle Box Lunch at a correct, intentional 17.25 against components totalling 18.25 is permanently in the "blocked" state — so **every future import touching it would fail forever**, including a plain round-trip of an unmodified export. That cannot be the intent.

Which rule did you mean?

A) **Block on change (delta-based)** — reject the row only when the imported price **differs from the combo's currently stored price**. Import can never author or alter a combo discount; the combo editor remains the only place to set one. Legitimately discounted combos round-trip through export/import cleanly. *(This is what `requirements.md` currently assumes.)*

B) **Block on divergence (state-based)** — reject any row where combo price ≠ component sum, exactly as Q2-A reads. Accepts that intentionally discounted combos can never be bulk-imported again, and that operators must exclude them from import files.

C) **Ignore the price column for combos entirely** — import silently skips the price field for `InventoryType == "COMBO"` rows and reports nothing. No error, no change. *(This is Q2-D, offered again now that the Q3-B implication is visible.)*

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Question 12
**Gap**: Q7 = X ("refactor the price for only that event alike discount") settles how *future* events treat a divergent combo, but not what happens to events that were **already finalized** while the combo was mismatched. Event #12518 is fixed. Others at Vista Valencia — or at other courses — may carry the same silent error.

A) **Leave them alone** — no retroactive recalculation. Already-finalized events stand as posted; if a course reports one, support data-fixes it individually as Yogesh did for #12518. *(This is what `requirements.md` currently assumes, and is consistent with Q1 = B.)*

B) **Detect but do not fix** — extend the FR-4 SQL query to also list finalized events whose order-detail sum disagrees with their event charge, so support knows the blast radius. Still no code-driven correction.

C) **Provide a correction path** — ship something that lets support recalculate an affected finalized event. Larger scope, and in tension with Q1 = B.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---
