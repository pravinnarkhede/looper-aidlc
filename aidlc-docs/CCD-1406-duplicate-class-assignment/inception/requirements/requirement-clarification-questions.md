# CCD-1406 — Requirements Clarification Questions

**Stage**: INCEPTION — Requirements Analysis (clarification round)
**Created**: 2026-09-21T14:05:00Z
**Reason**: one unanswered question + one ambiguity created by the combination of answers given

---

## Answers received (round 1)

| Q | Topic | Answer |
|---|---|---|
| 1 | Deliverable scope | **A** — Fix only (no data cleanup, no monitoring) |
| 2 | Fix layer | **A** — Server only (`AddClassTypes`) |
| 3 | Server response on duplicate | ⚠️ **not answered** |
| 4 | Definition of "duplicate" | **C** — same `CustomerId` + `ClassTypeId` + same `EffectiveDate` |
| 5 | Repos in scope | **A** — `golfler_asp_2` only |
| 6 | Verify deployed CC16 build first | **A** — Yes, verify first |
| 7 | Construction methodology | **A** — Looper (Path B, RePIT) |
| 8 | Security Baseline | **B** — No |
| 9 | Resiliency Baseline | **B** — No |
| 10 | Property-Based Testing | **C** — No |

**Validated**: Q4 = C does catch the reported incident. Rows 62216 and 62217 share
`EffectiveDate = 2026-09-14 00:00:00`, so the narrow definition is sufficient for this bug.

---

## Clarification 1 — Question 3 was left blank (BLOCKING)

Question 3 asks how the server should respond once it detects a duplicate. It cannot be inferred
from the other answers, and requirements cannot be written without it.

**Why your other answers make this more consequential than it first looked:**

You chose **Q2 = A (server only)** and **Q5 = A (`golfler_asp_2` only)**, so the POS client keeps
its stale-ID defect — `response.Record` is still discarded, and `AssignedMemberClasses` will still
hold an `ID: null` entry after a successful save. The server fix stops the duplicate row from being
written, but it does **not** stop the client from re-sending the stale entry.

That changes the user-visible outcome of each option:

- **Option A (reject with an error)**: the second Save now shows *"Membership already has the
  active class..."* on a screen that previously appeared to succeed. Because the client never
  refreshes, this error will repeat on every subsequent Save until the user closes and reopens the
  screen. Correct data, worse-looking UX than today.
- **Option B (silently ignore)**: the duplicate is dropped server-side, everything else in the
  request saves, and the user sees a normal success. No duplicate row, no confusing error, no POS
  release needed. This is the option that behaves best *specifically because* the client is not
  being fixed.
- **Option C (distinct message so POS can auto-refresh)**: **not achievable under Q2 = A / Q5 = A.**
  Auto-refresh requires a POS change, and `golfler_pos_2` is out of scope. Choosing C would mean
  reopening Q2/Q5.

### Clarification Question 1
Given that the POS client will keep re-sending the stale `ID: null` entry, how should the server respond when it detects a duplicate?

A) **Reject with an error** — data is protected; user sees a repeating error message until they reopen the screen (original Q3 option A)

B) **Silently ignore the duplicate entry** — save the rest of the request, return success; no duplicate row and no new error surface (original Q3 option B)

C) **Reject with a distinct message AND expand scope** to include the POS client fix, reverting Q2 to B and Q5 to B so POS can auto-refresh on that response

X) Other (please describe after [Answer]: tag below)

[Answer]: A

---

## Clarification 2 — What Q6 "verify first" now means

You answered **Q6 = A** (verify the deployed CC16 build before scoping). The stated rationale in
that question was *"may change which client screen is implicated"* — but **Q2 = A and Q5 = A remove
the client from scope entirely**, so that rationale no longer applies.

Verifying the build is still worthwhile for a different reason: confirming that the **server** code
on CC16 matches `release_5_8` — specifically whether the CCD-1361 guard at line 244 was deployed,
and whether the line numbers in the root cause analysis hold against the branch you'll actually
patch. What's unclear is whether this **blocks** the work or just informs it.

### Clarification Question 2
How should the CC16 build verification be handled?

A) **Blocking gate** — stop before Construction; I confirm the deployed CC16 server build and branch, and nothing proceeds until that's done

B) **First task inside Construction** — make it Phase 1 of the Looper RePIT (verify branch/build, confirm line numbers), then proceed straight into the fix in the same run

C) **Informational only** — proceed against `release_5_8` now; I'll verify separately and raise it only if there's a mismatch

X) Other (please describe after [Answer]: tag below)

[Answer]: 

---

## Note — not a blocker, no answer needed

**Q7 = A (Looper)** was chosen while **Q5 = A** limits the change to a single repo and **Q1 = A**
limits it to a code fix with no cleanup or monitoring. The Looper option text recommends the RePIT
process for *"production features touching multiple repos"*, so this is a smaller scope than the
harness is aimed at — one repo, likely one method.

This is recorded as an observation only. Looper remains selected unless you say otherwise; if you'd
rather run this as AIDLC Path A native Code Generation, say so and I'll switch it.
