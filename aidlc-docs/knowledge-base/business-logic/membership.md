---
title: Membership Class Assignment — Business Rules
tags: [membership, class-assignment, validation, CCD-1406]
source_features: [CCD-1406]
last_updated: 2026-09-21
related_files:
  - golfler_asp_2/PosApi/Controllers/CustomerClassTypeController.cs
  - golfler_pos_2/POSApp/POSApp/ViewModels/MembershipClassSaleViewModel.cs
  - aidlc-docs/CCD-1406-duplicate-class-assignment/inception/requirements/root-cause-analysis.md
  - aidlc-docs/CCD-1406-duplicate-class-assignment/inception/requirements/requirement-verification-questions.md
  - aidlc-docs/CCD-1406-duplicate-class-assignment/inception/requirements/requirements.md
---
# Membership Class Assignment — Business Rules

## Overview

Rules and architectural characteristics governing how `PosApi`'s `POST /CustomerClassType/AddClassTypes` endpoint accepts and validates a customer's membership class assignments. This endpoint is shared across the WPF POS app, `sgs-cts-angular`, and `cc_membership_portal` (see `flows/customer-class-assignment.md`), so its validation behavior applies uniformly to every caller.

## Rules

### Effective/expiry date overlap rule

A customer cannot hold two active assignments of the *same* class with overlapping effective/expiry date ranges. Where the system does detect an overlap for a new (`ID == null`) entry against an "existing" class of the same `ClassTypeId`, it rejects the assignment with the exact message (confirmed verbatim in source, `CustomerClassTypeController.cs`):

> "Membership already has the active class, Please set the effective date after the existing class expiry - " + ClassTypeName

This message is emitted from two separate call sites guarding the same rule — line 290 (checked against newly-submitted classes in the same payload) and line 316 (checked against classes already treated as existing) — i.e. a new assignment of the same class is only legal once the prior one has expired.

**Important scope limitation (established defect, see `decisions/CCD-1406-duplicate-class-assignment.md`)**: as implemented, this overlap check only compares the new entry against *other entries in the same request payload* — it does not query the database for the customer's already-persisted class rows. A class that is already active in the database but is not present in (or is stale within) the current payload is invisible to this check, and the overlap rule silently fails to catch it.

### Validation is computed from the request payload, not the database (architectural characteristic)

As of `golfler_asp_2 @ release_5_8`, `AddClassTypes` builds its entire "existing classes" comparison set from `request.CustomerClassTypes` — the client-supplied payload — rather than from `db.GF_CustomerClassType` for that customer. A database query does run during the request (`customersExistingClasses`), but its only use is to set a billing flag (`isNewCashClassAdded`), not to backstop duplicate/overlap validation.

This is a durable characteristic of the endpoint that any future change touching class-assignment validation needs to account for: **whatever guard is added, it must decide whether to read from the database, the payload, or both** — reading only the payload (as today) means the guard's correctness depends entirely on every caller always submitting a complete and current view of the customer's classes, which is not guaranteed (see the client-staleness hazard in `decisions/CCD-1406-duplicate-class-assignment.md`).

### `AddClassTypes` code-health note: large, multi-concern method (regression-risk characterization)

`AddClassTypes` is a single ~500-line method that combines nine distinct validation rules (documented individually above and below) with the insert/update path and its side effects — writing the class assignment row itself, plus billing, ledger, and customer-group logic, and consulting billing-schedule/sale-strategy data (`GF_ClassTypeClub`, `GF_ClassTypeClubSaleStrategy`, `GF_ClassTypeBillingSchedule`) during the same request.

Because validation logic, persistence, and billing/ledger/customer-group side effects are interleaved in one method rather than separated into independent units, a future change targeting any single concern here (adding, tightening, or relaxing one validation rule) carries regression risk in the *neighbouring* concerns rather than in the change itself. Anyone editing this method should plan to re-verify the other eight validation rules and the billing/ledger/customer-group side effects still behave correctly, not just the specific rule being touched — this is a durable characteristic of the method, independent of any one feature's fix.

**Related revenue-path sensitivity**: because this endpoint is the point-of-sale path for membership class purchases, a false positive introduced by a validation change here blocks a legitimate sale rather than merely mis-classifying data — which is why duplicate/overlap detection changes to this method are kept narrowly scoped (see `decisions/CCD-1406-duplicate-class-assignment.md`).

### Insert/update convention

`ID == null` on an entry is treated as an unconditional instruction to insert a new `GF_CustomerClassType` row; `ID != null` means update the existing row with that ID. There is no additional existence check before an insert (no `Any(...)` check against already-active rows for the same `CustomerId` + `ClassTypeId`), and no unique database constraint backstops it.

### Duplicate-within-one-request guard

Introduced by CCD-1361 (`CustomerClassTypeController.cs:244-257`): the endpoint rejects a request where more than one entry with `ID == null` shares the same `ClassTypeId` *within that single request's payload*, with the exact message:

> "Duplicate class assignment is not allowed in a single request - {ClassTypeName}"

This guard is scoped to one HTTP request; it does not detect the same class being assigned twice across two separate requests. See `decisions/CCD-1406-duplicate-class-assignment.md` for how this interacts with the cross-request duplicate defect.

### Membership deletion is blocked by outstanding dues

A membership cannot be deleted while the member has outstanding dues owed to the club. Exact message (`CustomerClassTypeController.cs:141`):

> "This Member has dues outstanding towards the club and hence cannot be deleted."

### Sub-members cannot purchase classes

Only a new customer or a current *primary* member may purchase membership classes. A customer whose current role is a sub-member is rejected. Exact message (`CustomerClassTypeController.cs:165`):

> "Memberships can only be purchased by new customer or current primary members. However, your current role as a sub member is not eligible to purchase classes."

### One membership per management company (MCO)

A customer who already holds a membership at one club cannot also opt into membership at another club that belongs to the same management company (MCO). Exact message (`CustomerClassTypeController.cs:167`):

> "You have already opted membership on another club belongs to same management company."

### Mandatory contact fields on new membership signup

When signing up a new membership, first name, last name, email, address, and mobile are each mandatory. Exact message pattern (`CustomerClassTypeController.cs:176-195`):

> "First name / Last name / Email / Address / Mobile is mandatory"

(the controller emits the field-specific variant of this message per missing field, at the line for that field within the 176-195 range).

### Membership Id uniqueness

A submitted Membership Id must not already be in use by another membership. Exact message (`CustomerClassTypeController.cs:202`):

> "Membership Id '{id}' is already in use. Please use a different Membership Id."

### Class assignment limit per club

A club enforces a maximum number of members that may hold a given class; once reached, further assignment of that class is rejected. Exact message (`CustomerClassTypeController.cs:270`):

> "Membership assignment limit has been reached for the class - {ClassTypeName}"

## Open Questions

None outstanding for this file as of 2026-09-21. The overlap-rule message wording and the additional class-assignment validation rules (dues, sub-member eligibility, MCO, mandatory fields, membership Id uniqueness, per-club assignment limit) previously flagged here as unsourced are now confirmed verbatim against `CustomerClassTypeController.cs` and recorded above (see `aidlc-docs/CCD-1406-duplicate-class-assignment/inception/requirements/requirements.md` §FR-5).
