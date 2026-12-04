# API Documentation

> Machine-readable specs exist in the backend repo: `golfler_asp_2/docs/posapi-openapi.json` and `docs/golferwebapi-openapi.json`. This document is a representative summary built from controller names and agent sampling.

## REST APIs

### PosApi (staff, POS and admin; about 305 controllers)
Routing is mostly convention-based `{controller}/{action}/{id}`, with about 32 attribute routes. Auth is the `APIUserToken` header checked against the admin users table. The optional filter lets requests without a token through.

| Endpoint | Method | Purpose |
|---|---|---|
| `Order/DownloadReceipt/{id}` | GET | Receipt download |
| `Membership/MembershipsBulkExport`, `MembersSubmembersBulkExport`, `MemberClassesBulkExport`, `DownloadAccountStatement` | GET | Membership exports and statements |
| `MembershipLedger/GetRecentMembershipPayments` | GET | Recent membership payments (attribute route) |
| `MembershipRecurringBillingItem` and `.../PutCustomerClassTypeBillingSchedule` | PUT | Billing items and schedules (explicit routes) |
| `CustomerClassType` (`AddClassTypes`) | POST | Assign membership classes to a customer |
| `TeeBookings/*`, `TeeBookingPrice/*` | various | Tee booking admin and pricing |
| `PaymentMethod/*` | various | Payment processing across gateways |
| `Report/*`, `QBReport`, `PaymentReconciliationReport`, `CardConnectPaymentsReport`, `CloverPaymentsReport` | GET | Reporting |
| `ClubVoucherType`, `CreditVoucher`, `CreditVoucherLedger`, `PunchCard*`, `Discount*`, `PromoCodesManagement` | CRUD | Vouchers, loyalty, discounts |
| `InventoryManagement/*` (including bulk import), `InventoryCombo` | various | Inventory and combo items |
| `CourseUsers/Login`, `Course/GetDetails` | POST / GET | Staff login and course settings (used by CCOnline) |

Controller families called most by CCOnline (by call count): Course, Report, Events, Membership, Customers, Order, TeeBookings, EmployeeTimeLogEntry, JournalEntry, FileStorage.

### GolferWebAPI (customer, mobile and partner; about 73 controller files, about 162 endpoints)
Base controller `BaseApiController`. Only 7 endpoints carry auth filters (doc). Families: TeeTimesV2 / V3, TeeBooking, TeeGroupBooking, TeeSheet, CustomerTeeTimes, Reservation, OnlineOrdering, OnDemand, Order, Events, Leagues, Membership, MembershipSale, VoucherSell, Deposit, PromoCode, Customer, Messages, MCO, Course, AggregatorIntegration, CCInterface, MobileAppBuilder, JonasChorum, PlayersFirst, XGolfCustomer.

Consumers send a static `APIKey` header. Two response envelopes exist (`record`/`Error` and `Record`/`Message`), and the mobile apps depend on the case differences.

### Golfler MVC admin (9 controllers) and CourseWebApi (5, deprecated)
Admin, CourseAdmin, Golfler, Home, Membership, MenuItems, QuickBooks, WebHooks. CourseWebApi: Course, DelieverNPayment, Home, Teesheet, Values.

### PHP front ends (CodeIgniter auto-routing, `controller/method/args`)

| Endpoint | Purpose |
|---|---|
| `webapi/view/{apikey}`, `webapi/TeeTimes`, `webapi/hold_tee_time/{apikey}`, `webapi/booking/{apikey}`, `webapi/payment/{apikey}`, `webapi/add_wallet/{apikey}` (cc_api_manager) | Tee-time booking flow |
| `manager/*` (cc_api_manager) | API key and iFrame snippet generation |
| `events/*`, `vouchers/*`, `league/*`, `punchcards/*`, `promocode/*`, `activities/*`, `myteetimes/*` | Feature flows in both apps |
| `choose-your-club`, `login`, `signup`, `customer-login`, `mco-login` (cc_membership_portal) | Club selection and authentication |
| `Member/pay_bills`, `purchase_history`, `payment_history`, `settings`, `autopay`, `ach`, `invoice_pdf`, `minimums` (cc_membership_portal) | Member self-service |

Custom routes are few: `league/(:any)/registration`, `league/(:any)/payment_view`, `onlinepayment/(:any)`, `eventpayment/(:any)`. Every public controller method is otherwise a URL.

## Internal APIs

### PosApi client layer in golfler_pos_2
- **Methods**: `POSDataAccess.cs`, about 1,170 public methods, one per endpoint. Helpers in `DataAccessHelper\` (Order, Members, CardConnect, Clover, FirstPay, Spreedly).
- **Parameters**: DTOs from `POSApp.Data\DataModels\` (for example `CreateOrderRequestBody`, `EditTeeBookingRequestBody`).
- **Return Types**: Deserialized DTOs through a static RestSharp client with `ApiKey` and POS version headers.

### PosApi client layer in sgs-cts-angular
- **Methods**: `AuthenticationService` (about 1,129 `this.http.*` calls, despite its name), plus newer focused services (`vouchers-api`, `dynamic-pricing`, `tee-sheet`, `order`, `report`, `register`).
- **Parameters**: Many request bodies are untyped (`any`) and sent through `JSON.stringify`.
- **Return Types**: Observables and Promises mixed.

### PHP API helpers
- **Methods**: `get_api_call`, `get_cts_api` in `application/helpers/my_helper.php`; `API_Model` wrappers for course settings, slots, holds, login and checkout.
- **Parameters**: Club identified by an API key or CourseId in the URL, encoded with `encode_key` / `decode_key`.
- **Return Types**: Decoded JSON arrays.

## Data Models

### Backend (EF6 database-first, about 431 tables)
- **Fields**: Not enumerated here. See `golfler_asp_2/docs/DATABASE.md` and the EDMX files.
- **Relationships**: Course to Club to Management Company; Customers to CustomerClassType to class billing schedules; CreditVoucher with ledger; InventoryCombo with InventoryComboDetail; Order with OrderRefund; PunchCard family; Reservation family.
- **Validation**: Mostly in controllers, not on the models. See the quality assessment.

Notable entities: GF_AdminUsers, GF_CourseFoodItem, GF_CourseEvents, GF_CustomerClassType, GF_InventoryComboDetail, GF_OrderDetails, Customers, CreditVoucher, Discount, MembershipRecurringBillingItem, TeeBooking.

### Client DTOs
- **golfler_pos_2**: `POSApp.Data\DataModels\` has hundreds of DTOs, plus 63 UI models in `POSApp\Models\`.
- **sgs-cts-angular**: `src/app/shared/models/` (for example `RegisterOrder.models.ts`), many interfaces missing.
