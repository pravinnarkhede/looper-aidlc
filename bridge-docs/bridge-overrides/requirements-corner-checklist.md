# Requirements Corner Checklist

**Override location**: `bridge-docs\bridge-overrides\` — workspace customisation, survives vendor updates.

Adapted from the upstream AI-DLC corner checklist (condensed, with this platform's hot spots added). Use it **inside Requirements Analysis Step 5 (completeness analysis)** and, for `full`, again at Functional Design.

## Why

Most defects that survive a careful requirements pass are not missing features. They are **corners**: one component meeting one unusual condition (an empty list, two spellings of one thing, a rounding difference, a duplicate submit). Asking more questions does not find them. Crossing each component with a fixed list of conditions does.

## How to use it

1. **Fix the shape first.** Who else can read or change this data (staff POS, member portal, API consumers, imports)? Skip the rows that cannot apply.
2. **List the components** the request already names (screens, jobs, APIs, tables, reports). Do not invent new ones.
3. **Cross each component with the surfaces it touches** (headings below). Skip a heading the component never touches.
4. **Settle every applicable condition one of three ways**, and write it into `requirements.md`:
   - a requirement or a Given/When/Then acceptance criterion; or
   - an **Assumption** with the reason it needs no requirement; or
   - an **Out of scope** item.
5. **Ask the user only what you cannot know** (facts about the club's business, accounting rules, existing data). A corner with a sensible default is written as a requirement or assumption the user can correct, not turned into a question.

The bar: every applicable condition ends as a requirement, an assumption with a reason, or an explicit exclusion. A corner left silent is the one that ships broken.

**Depth by profile**: `bugfix` — only the surfaces the bug's area touches (typically Numbers/money, Time, Identity, Storage). `standard` — all surfaces the request touches. `full` — all surfaces, plus a second pass at Functional Design.

## Platform hot spots (starting prompts for this platform — extend with real defects as they are found)

These are general prompts for a money-handling, multi-client platform, not a record of specific past defects. Add a hot spot (with its ticket reference) only when a real defect proves it.

- **Rounding and totals**: unit price × quantity vs. rounded line total vs. invoice total — shown parts must add up to the shown total, or the difference is labelled; one place does the rounding; tax and discount order is stated.
- **Balances and ledgers**: every movement has one source of truth; derived balances reconcile to the ledger; refunds, voids, partial payments and prepaid amounts each have a defined effect on every balance they touch.
- **Duplicate assignment and double submit**: doing the same action twice (double click, retry, two tabs, import re-run) produces one result, not two.
- **Holding accounts, vouchers, credit books**: unknown vs zero vs expired balance stay distinct; what happens at zero, at expiry, and on partial redemption is stated.
- **Cross-repo version skew**: when `golfler_asp_2`, `golfler_pos_2`, `sgs-cts-angular`, `cc_api_manager` and `cc_membership_portal` change a shared API/DTO/table, state what an older client or server does while the other side is not yet deployed.

## Conditions by surface

Each line is a condition, then what must be true.

### Numbers, units, and money
- **Zero or empty denominator**: a defined value such as "n/a", never NaN or a crash.
- **Boundaries** (0, 1, negative, maximum, inclusive vs exclusive): correct at and just past each limit.
- **Rounding**: shown parts add up to the shown total, or the difference is labelled.
- **Unknown vs zero**: "unknown", "not applicable", and "0" stay distinct end to end.
- **Money**: fixed-point decimals (or integer minor units) with a currency; never floating point.
- **No known price or rate**: shown as unknown and flagged, never treated as free.
- **Estimates**: labelled as estimates with their basis, never shown as billed amounts.

### Time
- **Time zones and daylight saving**: instants stored with offset or in one stated zone; day boundaries (tee-time dates, billing dates) in one stated zone.
- **Period edges**: inclusive or exclusive ends stated; correct across midnight, month end, leap day, year end.
- **Ties and out-of-order events**: ordered by timestamp, then a stable tiebreaker.
- **Implausible timestamps** (missing, epoch zero, far future): flagged as suspect, not shown as real events.
- **Expiry and deadlines**: one trusted clock; defined behaviour exactly at the deadline.

### Identity of things
- **Two things share a name or key**: kept separate, with enough context to tell them apart.
- **One thing under several names** (renamed, merged, synced from two sources): linked, never double-counted.
- **Dangling reference**: shown as broken or archived; dependent data is kept.
- **Records with no owner**: go to an explicit, visible "unattributed" bucket so totals reconcile.
- **External ids**: treated as opaque strings (leading zeros, case, length preserved).

### Collections and lists
- **Empty**: says so, says why if known, offers the next action.
- **Exactly one item / very many items**: wording and performance still make sense; any cap is stated.
- **Some sources failed**: shows what loaded and what did not; partial totals are never shown as complete.
- **Ordering and group totals**: a defined order with a deterministic tiebreaker; subtotals add up to the grand total.

### Storage and state
- **Multi-step write interrupted**: all or nothing.
- **Concurrent edits**: no change silently lost; the conflict is detected and resolved or put to the user.
- **Two copies of one fact**: one is the declared source of truth; disagreements are detected and repaired.
- **Cache vs source**: a stated freshness bound; the source wins.
- **Migration and upgrade**: existing data survives; old and new versions can coexist during rollout; rollback keeps data readable.

### Concurrency, jobs, and sessions
- **Two actors on the same item at once**: same result as running one after the other.
- **Job runs twice or overlaps itself**: running twice equals running once.
- **Killed mid-work** (crash, timeout, cancel): restarts cleanly with no half-applied results.
- **Older response arrives last**: only the latest request's result is applied.
- **Same user in several tabs or terminals**: actions in one are reflected or safely rejected in the others.

### Screens and user input
- **Loading, empty, and error** are three different views, each saying what happened and what to do next.
- **Same fact in two places**: same value, same units, same rounding, updated together.
- **Destructive action**: confirmation naming what is affected, or undo.
- **Invalid input**: names the field and the fix, keeps what the user typed.
- **Double submit**: never creates duplicates.
- **Client-side rules**: also enforced on the server side.

### Formats, files, and text
- **One malformed record among good ones** (imports, CSV, bulk upload): skipped and counted; every valid record still processed.
- **Unknown, missing, or renamed fields**: keeps working on what it understands and flags the rest.
- **Delimiters, quotes, or newlines inside values**: survive parsing and writing unchanged.
- **Encodings and odd characters** (BOM, CRLF, non-ASCII names): read without corrupting text or failing the whole input.
- **Empty or whitespace-only text; very long text**: handled consistently without breaking layout or limits.
- **Looks equal but is not** (case, whitespace): one documented comparison rule.

### Network and remote services
- **Slow, hanging, or failing call**: every call has a timeout; only the dependent feature degrades.
- **Retries**: never repeat a side effect.
- **Version skew with the other side**: tolerates added fields; its own API is versioned.

### Configuration and environment
- **Missing or invalid setting**: a documented default, or an error naming the key and the expected form.
- **Several sources disagree**: one documented precedence.
- **Works locally, fails in another environment**: builds and passes from a clean checkout; the tested artifact is the deployed one.

### Identity, permissions, and personal data
Apply only when the feature touches who can see or change what.
- **Per-object authorization**: every read and write checks the caller's right to that object, including list, search, and export.
- **Rights revoked while signed in**: enforced within a stated, short window.
- **Sensitive data in logs, URLs, notifications, or exports**: excluded or masked.

## Growing the list

When a defect reaches testing or production and no condition here describes it, add the condition (and a one-line ticket reference) to this file so the next feature sweeps for it. The list improves from real findings, not from more questions.
