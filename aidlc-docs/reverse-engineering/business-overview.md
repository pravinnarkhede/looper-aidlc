# Business Overview

> Source: stable codebase, 5 repos, analysed 2026-12-04. Sampled analysis, not exhaustive. Business descriptions are inferred from code, folder and class names plus the repos' own docs.

## Business Context Diagram

```mermaid
flowchart LR
    Staff[Club staff] --> POS[POS desktop app]
    Staff --> CCO[CCOnline web app]
    Golfer[Golfers and members] --> Widgets[Booking widgets and iFrames]
    Golfer --> Portal[Member portal]
    Golfer --> Mobile[Mobile apps]
    POS --> PosApi[PosApi]
    CCO --> PosApi
    Widgets --> GolferWebAPI[GolferWebAPI]
    Portal --> GolferWebAPI
    Mobile --> GolferWebAPI
    PosApi --> DB[(Shared SQL Server database)]
    GolferWebAPI --> DB
    PosApi --> Gateways[Payment gateways]
    GolferWebAPI --> Gateways
    PosApi --> Partners[Accounting CRM and aggregator partners]
```

## Business Description

- **Business Description**: Golfler (Club Caddie / Supreme Golf Solutions) is a multi-tenant SaaS platform for golf course and club management. Staff use it all day, so downtime stops payments, check-in and trading. Tenancy hierarchy: Course (CourseId) within Club (ClubId) within Management Company (MCO). Every query is scoped by course or club.
- **Business Transactions** (system-wide):
  - Tee times and tee sheet: booking, holds, group bookings, rack and class rates, dynamic pricing, lottery sheets, aggregator and partner feeds (Reserve with Google, PlayersFirst, XGolf).
  - POS, orders and payments: tabs, split payments, refunds, cash rounding, tips, receipts, payment reconciliation, card terminals.
  - Food and beverage: menu items and options, kitchen display (KDS), on-demand and online ordering, floor plans, dining reservations.
  - Memberships: applications, class types with billing schedules, recurring billing, late fees, ledgers, minimum-spend rules, autopay, wallets.
  - Events and leagues: golf and activity outings, banquets, leagues, event products and finalization.
  - Vouchers, gift cards and loyalty: credit vouchers, punch cards, loyalty adjustments and expiry.
  - Discounts and promotions: discounts with schedules and department rules, promo codes.
  - Inventory and purchasing: inventory, combos, audits, purchase orders and invoices, multi-pricing schedules.
  - CRM and marketing: customers, groups, tags, email campaigns, bulletin board, HubSpot, MailChimp, Campaign Monitor.
  - Admin and finance: roles, employee time logs, reports (60+), QuickBooks and Jonas Chorum exports, day-end closing.
- **Business Dictionary**:
  - Course / Club / MCO: tenant levels.
  - Rack rate: standard price. Class rate: price by customer class.
  - Tee sheet / tee time / block: the booking grid and blocked slots.
  - Class Type: membership class with a billing schedule.
  - Punch card: prepaid multi-use pass. Credit voucher: gift card or store credit.
  - KDS: kitchen display system. Docket: kitchen ticket.
  - Hold: temporary tee-time reservation before payment.
  - Starter: course starter screen. Tab: open order.
  - Interaction: request parameter used as a PHP session id in the iFrame widgets.
  - GF_ prefix: legacy Golfler table naming.

## Component Level Business Descriptions

### golfler_asp_2 (backend)
- **Purpose**: All business logic, APIs and the database for the platform.
- **Responsibilities**: PosApi (staff and POS API, about 305 controllers), GolferWebAPI (customer, mobile and partner API, about 73 controllers), Golfler MVC admin portal, background jobs (membership billing, voucher expiry, email), 45+ integrations.

### golfler_pos_2 (WPF POS terminal)
- **Purpose**: Staff desktop POS at the pro shop, F&B, starter and back office.
- **Responsibilities**: Sales and tabs, tee sheet and starter, members and CRM, events, payments with card terminals, receipt and kitchen printing, reports.

### sgs-cts-angular (CCOnline)
- **Purpose**: Web staff-management front end, also used on touch-screen terminals.
- **Responsibilities**: Course and venue settings, 60+ reports, customers and members, events, register, tee sheet, vouchers, KDS, inventory center, integrations setup, AI support assistants (Looper, Gary).

### cc_api_manager
- **Purpose**: Embeddable booking iFrames, standalone booking widgets and the API Manager admin UI for clubs.
- **Responsibilities**: Real-time tee-time booking and payment, events, leagues, vouchers, memberships, punch cards, promo codes, activities, iFrame snippet generation.

### cc_membership_portal
- **Purpose**: Online self-service portal for members and customers.
- **Responsibilities**: Login and signup, bill payment and autopay, saved cards, tee times, activities, events, vouchers, punch cards, directory, bulletin board.

### Not in the analysed set
- cc_mobile_pos (Flex and FnB), cc_ios and cc_android are consumers of the same APIs and were not cloned in this environment.
