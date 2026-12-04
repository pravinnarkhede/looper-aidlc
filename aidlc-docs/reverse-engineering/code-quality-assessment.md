# Code Quality Assessment

> Findings are from sampling by five analysis agents, not a full audit. No secret values are reproduced; only the presence and location of secrets is noted. Figures marked (doc) come from the repos' own documentation. The golfler_asp_2 "about 200k lines" figure is a loose estimate. Its EF model count is 668 files versus a 648-entry directory listing.

## Test Coverage
- **Overall**: Poor.
- **Unit Tests**:
  - golfler_asp_2: `PosApiUnitTest` has 2 test classes (14 test methods) for about 430 controllers. Effectively none.
  - golfler_pos_2: 14 files, about 50 test methods for about 2,000 source files. MSTest versions mismatched.
  - sgs-cts-angular: 661 spec files for 811 components and 60 services, but many are probably CLI-generated stubs (not verified). 0 specs in `venue-manager`, `receipt-printer`, `tips-management` and `DataAccessHelper`.
  - cc_api_manager and cc_membership_portal: none.
- **Integration Tests**: None found. Protractor e2e exists in CCOnline but is deprecated.

## Code Quality Indicators
- **Linting**: Configured only in sgs-cts-angular (tslint and codelyzer, both end of life). No analyzers or `.editorconfig` in the .NET repos. No PHP lint configuration.
- **Code Style**: Inconsistent. Typos baked into names (`GetMangementCompanyCourseIds`, `Delieversn`, `EventCalandar`, `brower_components`), inconsistent model naming casing in PHP.
- **Documentation**: Mixed. Strong in-repo docs in golfler_asp_2 (`docs/`), cc_api_manager (CLAUDE.md, CODE_CONVENTIONS.md, UI_CONVENTIONS.md) and sgs-cts-angular (docs/). The sgs-cts-angular CLAUDE.md is stale (says Angular 10-era and release_v1_4; the code is Angular 15 on release_v1_17). golfler_pos_2 and cc_membership_portal have little or an empty README.
- **CI/CD**: Every repo's only pipeline is a daily Bitbucket-to-GitHub mirror. No build, test or lint step anywhere. Backend deploys go through Jenkins scripts.

## Technical Debt

### God files and classes
- golfler_asp_2: `Reports.cs` 34,906 lines; `FoodOrder.cs` 21,774; `TeeBooking.cs` 16,075; `Reservation.cs` 15,425; `Inventory.cs` 11,368; `RefundController.cs` 10,829; `MembershipController.cs` 9,911; generated `Reference.cs` files of 19,821 and 17,616.
- golfler_pos_2: `OrderViewModel.cs` 32,571; `ReserveTeeViewModel.cs` 20,619; `AddCustomerPopupViewModel.cs` 19,271; `PrintReciept.cs` 19,239; `POSDataAccess.cs` 14,992 (about 1,170 methods); `StarterViewModel.cs` 14,502.
- sgs-cts-angular: `authentication.service.ts` 20,080 (about 1,129 HTTP calls); `register.component.ts` 16,421; one 2,219-line app module with no lazy loading.
- PHP: `Webapi.php` 2,286; `Member.php` 3,532 (mostly commented-out legacy code).

### Architecture debt
- Fat controllers, no dependency injection, no repository layer, database-first EDMX with unreviewable diffs.
- Versioned-by-copy code: TeeTimesV2 / V3, `paymentV1`, `view`/`view0`, `MembershipSaleStrategy1` / `2`, `partials` / `partials_v2`.
- Two API response envelopes with case differences that mobile apps depend on.
- Per-club behaviour through hard-coded `base_url()` string comparisons in PHP views, and about 40 per-client `Web.CCnn.config` copies.
- Dead code and clutter: `controllers_old`, `models_old`, `views_old`, `*_1` folders and `assets1/` in the member portal; `Manager_old.php`; `src_app/` duplicate tree and stack dump files in CCOnline; committed `Golfler.db`, binaries, zip archives and `phpinfo.php` in web roots.
- Outdated or end-of-life dependencies: RxJS 6 with Angular 15, ngx-bootstrap 5, ng-bootstrap 4, jspdf 1.5, sweetalert2 7, protractor, tslint, MahApps 1.4 alpha, RestSharp 105, HockeyApp (retired), .NET Core 3.1, .NET Framework 4.5 to 4.7.2, hand-vendored PHP libraries with no vulnerability scanning.
- Error handling: about 4,041 `catch(Exception)` and 274 empty catches in the backend (including payment and billing code); about 1,744 broad catches in the POS.
- No database migration framework: about 1,018 SQL scripts with no rollback.

## Patterns and Anti-patterns
- **Good Patterns**:
  - Strong in-repo conventions docs and ADRs (backend, cc_api_manager, CCOnline).
  - Attribute filters for auth and logging; Hangfire for scheduled work.
  - Payment abstraction in the POS (`IPaymentProcessor`).
  - Tokenised card handling through Spreedly and 1stPay; reCAPTCHA v3 on card charges in the PHP apps.
  - CSP Report-Only and country-block hooks in the PHP apps; the PHP apps have no database, a small attack surface.
- **Anti-patterns**: See Technical Debt above, plus:
  - Security and risk findings (no values recorded):
    - PosApi's optional auth filter lets requests without a token pass; about 155 of 162 GolferWebAPI endpoints have no auth filter (doc); CORS is open to all origins.
    - Certificate files committed in PosApi; FTP passwords passed in URL query strings in report scheduling code; raw SQL built by string concatenation in about 14 backend files; 3 `password=` connection-string entries in `PosApi/Web.config`.
    - Hard-coded static `APIKey` values in the Angular app, the POS (`RestConfig`) and both PHP helpers; reCAPTCHA, Facebook, Google and IP-API secrets plus DB credentials in the member portal's config files; a weak hard-coded `encryption_key` in cc_api_manager; empty `encryption_key` in cc_membership_portal.
    - CSRF protection disabled in both PHP apps; session id passed in the URL query in the iFrame widgets; weak reversible `encode_key` / `decode_key` obfuscation.
    - Angular `AuthGuard.canActivateChild` always returns true; auth and session state in browser storage (about 2,637 references).
    - Card handling in PHP controllers (PCI scope concern); `var_dump`, `print_r` and `die` leftovers in the member portal.
  - Duplicated payment logic across tee-time, event and voucher flows in the PHP apps; four near-duplicate auth stacks in the member portal.
  - Static mutable global config in the POS, and about 9,600 `: any` usages in CCOnline.
