---
title: Customer Class Assignment Flow (POS/Web Clients to PosApi to Persistence)
tags: [membership, class-assignment, pos, CCD-1406]
source_features: [CCD-1406]
last_updated: 2026-09-21
related_files:
  - golfler_asp_2/PosApi/Controllers/CustomerClassTypeController.cs
  - golfler_pos_2/POSApp/POSApp/ViewModels/MembershipClassSaleViewModel.cs
  - golfler_pos_2/POSApp/POSApp/ViewModels/CRM/CustomerProfilePopupViewModel.cs
  - golfler_pos_2/POSApp/POSApp/ViewModels/CRM/AddCustomerPopupViewModel.cs
  - golfler_pos_2/POSApp/POSApp.Data/Repository/POSDataAccess.cs
  - golfler_pos_2/POSApp/POSApp.Data/Config/RestConfig.cs
  - aidlc-docs/CCD-1406-duplicate-class-assignment/inception/requirements/root-cause-analysis.md
---
# Customer Class Assignment Flow (POS/Web Clients to PosApi to Persistence)

## Overview

How a membership class gets attached to a customer: a client builds a save payload from its own in-memory view of the customer's classes, submits it to a single shared PosApi endpoint, and the endpoint writes one row per new class plus a paired billing row. Three separate client codebases feed the same endpoint, so it is a shared, multi-tenant entry point rather than something owned by any one UI.

## Steps

### 1. Client assembles the save payload

The initiating client (WPF POS `golfler_pos_2`, `sgs-cts-angular`, or `cc_membership_portal`) builds a `CustomerClassTypes` array from whatever class rows it currently holds in memory for that customer, plus any new class the user just picked. Each entry in the array carries `ClassTypeId`, `ID`, and effective/expiry dates. In the WPF POS app this in-memory list is loaded once when the relevant screen opens (see `business-logic/membership.md` for the staleness hazard this creates).

### 2. Shared API entry point

The client POSTs the payload to `PosApi`'s `POST /CustomerClassType/AddClassTypes` (`CustomerClassTypeController.AddClassTypes(MembershipRequestModel request)`). This is a single, shared entry point — it is reachable from the WPF POS app, `sgs-cts-angular`, and `cc_membership_portal` alike, so any validation gap at this endpoint affects every calling surface, not just POS.

### 3. Insert-vs-update convention

Within the payload, each `CustomerClassTypes` entry's `ID` field encodes intent: `ID == null` means "insert this as a new class assignment"; `ID != null` means "this is an existing row, apply any changes to it (e.g. set an expiry date)". The controller branches on this per-entry, not on a request-level flag.

### 4. Persistence — two paired rows per new class

For each entry treated as an insert, the controller writes a `GF_CustomerClassType` row (the class assignment itself: `CustomerId`, `ClassTypeId`, status, effective/expiry dates) and a paired `GF_MembershipRecurringBillingItem` row (the recurring billing line generated for that class assignment). The two are created together — a duplicate class assignment therefore also produces a duplicate billing item, not just a duplicate class row.

### 5. Server returns saved identities

On success, the response includes the saved record(s) with their server-assigned `ID`s. Clients are expected to fold these back into their own in-memory collection so a subsequent save on the same screen instance sends real IDs instead of `null`. Not every client screen does this — see `business-logic/membership.md` and `decisions/CCD-1406-duplicate-class-assignment.md` for which ones do and don't.

### Verification pattern: proving payload-vs-database duplicate-validation defects

The canonical way to test whether `AddClassTypes` (or any endpoint sharing the payload-sourced-validation characteristic described in `business-logic/membership.md`) correctly guards against duplicates: replay the **identical** `POST /CustomerClassType/AddClassTypes` request body **twice in sequence** (not concurrently — a few seconds apart is sufficient) and assert that exactly **one** resulting row exists in `GF_CustomerClassType` for that customer/class (and exactly one paired `GF_MembershipRecurringBillingItem`). The second call should be rejected through the endpoint's existing `Response` envelope, not silently accepted.

This directly reproduces the production failure mode — two sequential requests, each individually free of duplication within its own payload — and requires no POS client at all, since the defect and its fix are entirely server-side. Use this pattern for any future regression check or new validation work on this endpoint.

## Text alternative

```
Client (WPF POS / sgs-cts-angular / cc_membership_portal)
  -> builds CustomerClassTypes[] from in-memory state + new selection
  -> POST /CustomerClassType/AddClassTypes  (PosApi, golfler_asp_2)
       for each entry:
         ID == null  -> insert GF_CustomerClassType + GF_MembershipRecurringBillingItem
         ID != null  -> update existing GF_CustomerClassType row
  -> response includes saved rows with real IDs
  -> client should reconcile IDs back into its in-memory collection
```
