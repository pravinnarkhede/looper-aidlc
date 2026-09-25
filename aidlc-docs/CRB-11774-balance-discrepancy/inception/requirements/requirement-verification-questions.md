# Requirements Clarification Questions — CRB-11774

**Feature**: CRB-11774 — Event balance discrepancy caused by combo price / component-sum mismatch
**Stage**: Inception → Requirements Analysis
**Created**: 2026-09-21T07:29:32Z

> **How to answer**: fill in each `[Answer]:` tag below, in this file, then tell me it is ready.
> Answer with the letter (e.g. `[Answer]: B`), or pick `X` and describe your own.
> If a question does not matter to you, write `[Answer]: defer` and I will make the call and state the assumption in `requirements.md`.

---

## Context I already have (no need to re-answer these)

**From the ticket** — Vista Valencia (CC18) 5.7.15, Event #12518 "Senior Mens Monthly Event". Applied Amount $2,397.50 vs Event Charge and Receipt $2,400.00. Yogesh has already data-fixed Order `5878946`.

**From your root-cause comment, now confirmed in code**:

- `SaveProductOnImport` (`PosApi/Models/FoodBeverage.cs:724`) — the write path behind *both* inventory import endpoints (`ProductsController.Import` → `:240`, `ProductsController.ImportInventoryWithModifierV2` → `:674`) — **never writes `GF_InventoryComboDetail`**. It updates the parent item's selling price only. So an import can move a combo's price to 17.25 while its four components still total 18.25.
- The event-finalize combo proration at `PosApi/Models/EventProducts.cs:1437-1458` reproduces your split exactly (2.25→2.13, 2.25→2.13, 5.25→4.96, 8.50→8.03).

**Three things I found that you may not have seen yet** — these feed Questions 5 and 9:

- That proration at `:1450-1458` actually reconciles *exactly* to 17.25, because the last component absorbs the rounding remainder. So on its own it does **not** create a cent gap. The residual $2.50 on this event is therefore probably coming from somewhere else.
- `refactorProductAmount` (`EventProducts.cs:810-866`) is a **second, different** combo path. It skips its adjustment block entirely when `UnitListPrice == UnitPrice`, but still computes tax by looping the raw component `Price` values. That would tax on an 18.25 basis while the line total uses 17.25. **This is a hypothesis — I have not proven it against event #12518's data.**
- `EventProducts.cs:1442-1453` mixes two different columns: the denominator is `Sum(s.UnitPrice)` but what actually gets prorated is `comboDetail.Price`. Harmless while the two agree; silently wrong when they do not.

---

## Question 1
What is the intended scope of this ticket?

A) **Data fix only** — correct Eagle Box Lunch and re-settle event #12518. Treat the import behaviour as a separate future ticket.

B) **Code fix only** — stop imports from creating the mismatch going forward. Existing bad data is handled by ops/support separately.

C) **Both** — code fix to prevent recurrence, plus a one-time remediation of already-mismatched combos and any affected open events.

D) **Both, plus hardening** — C, and additionally fix the combo pricing/proration inconsistencies found in `EventProducts.cs` so combo money is computed one way everywhere.

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Question 2
Adam Bailey asked directly: *should we prevent Combo Pricing from being adjusted in Bulk Import/Export?* What should the import do when a row would set a COMBO item's price to something other than its component sum?

A) **Block** — reject that row with a validation error naming the combo and the two amounts. Import continues for other rows.

B) **Warn and allow** — import the price, but return the mismatch in the import result so the user sees it immediately.

C) **Auto-rebalance** — accept the new combo price and proportionally rewrite the component `GF_InventoryComboDetail` prices so they sum to it (same allocation the event-finalize code already uses).

D) **Skip combos entirely** — bulk import ignores the price column for `InventoryType == "COMBO"` rows; combo pricing stays editable only in the combo editor UI.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 3
This is the underlying modelling decision, and it drives everything else. **Is a combo price that differs from its component sum ever legitimate?**

A) **Never** — combo price must always equal the sum of its components. Any divergence is corrupt data and the system should enforce equality at every write point.

B) **Yes, deliberately** — a combo is *meant* to be a discount (sell 18.25 worth of food for 17.25). The components keep their standalone prices, and the difference is a real combo discount that should be prorated at sale time. The bug is not the divergence itself; it is that downstream calculations disagree about how to handle it.

C) **Yes, but it must be explicit** — divergence is allowed only when someone sets it intentionally in the combo editor, never as a silent side-effect of an import.

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Question 4
Adam also asked for *a list of any other Combos created from the course that has the same issue*. How should that be delivered?

A) **One-off SQL query** — I produce a query you run against CC18 (and optionally other environments); results get pasted into the ticket. No code shipped.

B) **Admin report / endpoint** — a reusable "combo price integrity" report in the product, so operators can self-serve this at any time.

C) **Both** — SQL now to answer Adam this week, reusable report as part of the fix.

D) Out of scope for this ticket — track separately.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 5
On the residual **$2.50** (Applied Amount $2,397.50 vs Event Charge $2,400.00). Since the proration itself reconciles exactly, the gap likely comes from a second code path. How far should I dig?

A) **Root-cause it properly** — trace event #12518's actual data through both combo paths and identify precisely where the $2.50 is lost, before proposing any fix. May need a DB read of that event.

B) **Assume the `refactorProductAmount` hypothesis** and design the fix around it, calling out the assumption explicitly in the requirements.

C) **Treat the combo mismatch as the whole root cause** — once combo prices are consistent, the gap cannot occur, so no further investigation is needed.

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Question 6
Can I get **read access to the CC18 data** for event #12518 / order `5878946` / the Eagle Box Lunch combo rows, to verify the root cause rather than infer it?

A) Yes — I will be given a read-only connection or a staging restore.

B) No direct access, but you can run queries I write and paste the results back.

C) No — work from code reading alone.

X) Other (please describe after [Answer]: tag below)

[Answer]: C

---

## Question 7
What should happen to combos that are **already** mismatched in production?

A) **Report only** — surface them; the course decides each one manually (Adam is already checking correct pricing with the operator).

B) **Guided correction tool** — a screen/endpoint listing mismatches with a one-click "rebalance components to match combo price" action.

C) **Automatic migration** — a one-time script that rebalances all mismatched combos. Risky without per-course operator sign-off.

D) Out of scope — data remediation handled entirely by support.

X) Other (please describe after [Answer]: tag below)

[Answer]: X refactor the price for only that event alike discount
---

## Question 8
Which surfaces must be covered by the fix? **Answer with all letters that apply**, e.g. `A, C`.

A) **`golfler_asp_2`** — PosApi inventory import + event finalize/charge calculation. *(Required — this is where the confirmed root cause lives.)*

B) **`golfler_pos_2`** — WPF POS terminal, if it sells combos and computes its own proration.

C) **`sgs-cts-angular`** — CCOnline admin UI, if the combo editor or the import screen needs new validation messaging.

D) **`cc_api_manager` / `cc_membership_portal`** — only if combos are sold through the iFrame/booking widgets or the member portal.

X) Other (please describe after [Answer]: tag below)

[Answer]: A, B, C
    
---

## Question 9
If we rebalance component prices to match a combo price (Q2-C / Q7-B), which allocation rule should be the **single** rule used everywhere?

A) **Match the existing event-finalize behaviour** — proportional by component price, last component (ordered by price) absorbs the rounding remainder. Consistent with what ships today.

B) **Largest-remainder allocation** — proportional, with leftover cents distributed to the components with the largest fractional remainders. Fairer per component, and independent of ordering.

C) **Keep proportional but fix the basis bug** — same as A, but use one column consistently (`Price` throughout, or `UnitPrice` throughout) instead of the current mix at `EventProducts.cs:1442-1453`.

D) Do not rebalance at all — whichever answer Q3 gets makes this moot.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question 10
Which **release branch** should this be based on? The stable mirror is currently on `release_5_8`, the ticket was reported against 5.7.15, and `looper-code\artifacts\project-structure.md` lists a Release Branch per repo.

A) Use each repo's Release Branch from `project-structure.md` as-is (the default behaviour).

B) Target a specific branch — name it after the [Answer]: tag.

C) This needs a hotfix branch off the customer's 5.7.x line as well as the mainline fix.

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Question: Construction Methodology
Should Looper be used for the Construction phase of this feature?

A) Yes — use Looper's RePIT process (Research→Plan→Implement→Test): structured research, living plan document, automatic git branching and commits per unit. Recommended for production features touching multiple repos.

B) No — use AIDLC's native Code Generation: plan + generate code directly, no separate harness. Suitable for smaller features or when direct code generation is preferred.

[Answer]: A

---

## Question: Security Baseline Extension
Should the Security Baseline extension be enabled for this feature? It applies security rules across all phases.

A) Yes — enable Security Baseline.

B) No — skip it. This is an internal pricing-calculation bug with no new external surface, authentication change, or PII handling.

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---

## Question: Property-Based Testing Extension
Should the Property-Based Testing extension be enabled for the Construction phase?

A) Yes — this is a money-allocation bug, and the core invariant is easy to state as a property: *for any combo price and any set of component prices, the prorated component amounts must sum exactly to the combo price × quantity.* Property tests would catch rounding edge cases that hand-picked examples miss.

B) No — conventional unit tests with hand-picked cases (including the 17.25 / 18.25 case from this ticket) are sufficient.

X) Other (please describe after [Answer]: tag below)

[Answer]:B

---

## Question: Resiliency Baseline Extension
Should the Resiliency Baseline extension be enabled? It adds blocking resiliency rules across all phases.

A) Yes — enable Resiliency Baseline.

B) No — skip it. No new service dependencies, retries, or failure-mode surface are introduced by this fix.

X) Other (please describe after [Answer]: tag below)

[Answer]: B

---
