# Code Structure

> Line counts are physical `wc -l` figures from the analysis agents. Where noted "(doc)" the figure comes from a repo's own documentation. The file inventory is representative, not exhaustive: about 27,000 files across five repos.

## Build System

| Repo | Type | Configuration |
|---|---|---|
| golfler_asp_2 | MSBuild / Visual Studio solution | `Golfler.sln`, NuGet `packages.config`, per-client `Web.CCnn.config` transforms, Jenkins deploys |
| golfler_pos_2 | MSBuild / Visual Studio | `POSApp\POSApp.sln`, 3 projects, `packages.config`, WinSparkle updates |
| sgs-cts-angular | Angular CLI 15 | `angular.json`, `package.json`, 4+ environment files, `patch-package` postinstall, Electron wrapper |
| cc_api_manager | None (PHP, no Composer packages) | `deploy.php` with Deployer, nginx in front |
| cc_membership_portal | None (hand-vendored libraries) | No dependency manifest |

## Key Classes/Modules

```mermaid
flowchart TB
    subgraph golfler_asp_2
        PosApi --> GolflerDataModel
        GolferWebAPI --> GolflerDataModel
        Golfler --> GolflerDataModel
        CourseWebApi --> GolflerDataModel
        PosApiUnitTest --> GolflerDataModel
        GolflerShared -.source shared.-> PosApi
        GolflerShared -.source shared.-> GolferWebAPI
        GolflerDataModel --> GolflerDB
    end
    POSApp[golfler_pos_2 POSApp] --> PosApi
    POSApp --> POSApp.Data
    CCOnline[sgs-cts-angular] --> PosApi
    ApiManager[cc_api_manager] --> GolferWebAPI
    Portal[cc_membership_portal] --> GolferWebAPI
```

### Existing Files Inventory

Candidates for modification, grouped by repo. Sizes in lines.

**golfler_asp_2**
- `PosApi/Models/FoodBeverage.cs` - inventory and F&B models, import write path (`SaveProductOnImport`)
- `PosApi/Models/FoodOrder.cs` - order and event costing logic (21,774)
- `PosApi/Models/EventProducts.cs` - event product pricing (`refactorProductAmount`)
- `PosApi/Models/Reports.cs` - reporting (34,906, largest)
- `PosApi/Models/TeeBooking.cs` (16,075), `Inventory.cs` (11,368), `Membership.cs`, `Events.cs`
- `PosApi/Controllers/Membership/MembershipController.cs` (9,911), `RefundController.cs` (10,829), `TeeBookingsController.cs` (5,092), `PaymentMethodController.cs` (4,872), `OrderController.cs` (2,291), `ReportController.cs` (4,266)
- `PosApi/Controllers/CustomerClassTypeController.cs` - class assignment (`AddClassTypes`)
- `PosApi/App_Start/WebApiConfig.cs` - routing and CORS
- `PosApi/ActionFilters/` - auth and logging filters
- `GolferWebAPI/Models/Reservation.cs` (15,425)
- `GolflerDataModel/Models/GolflerDataModel.edmx`, `PosApi/Models/PosApi.edmx` - EF models
- `docs/` - BUSINESS_RULES.md, DATABASE.md, KNOWN_RISKS_AND_TECH_DEBT.md, ADRs, OpenAPI JSON for both APIs

**golfler_pos_2** (`POSApp\POSApp\` unless noted)
- `ViewModels\OrderViewModel.cs` (32,571), `ReserveTeeViewModel.cs` (20,619), `StarterViewModel.cs` (14,502)
- `ViewModels\CRM\AddCustomerPopupViewModel.cs` (19,271), `CustomerProfilePopupViewModel.cs` (2,872)
- `ViewModels\Members\MembershipClassSaleViewModel.cs` (1,273)
- `PrintReciept.cs` (19,239), `Views\ReserveTeeView.xaml.cs` (5,538)
- `POSApp.Data\Repository\POSDataAccess.cs` (14,992, about 1,170 methods), `POSApp.Data\Config\RestConfig.cs`
- `Handler\` - payment and card-reader handlers; `DataAccessHelper\` - gateway data access

**sgs-cts-angular** (`src/app\`)
- `service/authentication.service.ts` (20,080, holds most endpoints), `register/register.component.ts` (16,421)
- `app.module.ts` (2,219), `app-routing.module.ts` (793), `auth.guard.ts`
- `shared/models/RegisterOrder.models.ts`, `service/register.service.ts`, `report.service.ts`, `tee-sheet.service.ts`, `vouchers-api.service.ts`
- Feature folders: `setting/` (541 ts), `reports/` (207), `customers/` (199), `events/` (134), `register/` (74), `teesheet/`
- `electron/` - desktop wrapper and receipt printing

**cc_api_manager** (`application\`)
- `controllers/Webapi.php` (2,286), `models/API_Model.php` (1,694), `controllers/Activities.php` (1,372), `Events.php` (981)
- `helpers/my_helper.php` - API call helpers, `config/<env>/constants.php` - API URLs
- `assets/js/payment.js` - checkout contract, `hooks/` - CountryBlock, Csp

**cc_membership_portal** (`application\`)
- `controllers/Member.php` (3,532, mostly commented legacy code after line 1370), `TeeTimes.php` (1,540), `Reservation.php` (1,186)
- `models/Member_Model.php` (1,817), `API_Model.php` (1,448)
- `helpers/my_helper.php` - API helper, `config/constants.php`, `config/routes.php`

## Design Patterns

### Fat controller / controller-as-service
- **Location**: PosApi, GolferWebAPI, and both PHP apps.
- **Purpose**: Not deliberate; business logic grew inside controllers.
- **Implementation**: Database access (EF6 or API calls) directly in controllers. No repository layer, no dependency injection.

### MVVM by convention
- **Location**: golfler_pos_2.
- **Purpose**: Separate views from logic.
- **Implementation**: `Views\*.xaml` plus `ViewModels\*ViewModel.cs`, `Bindable.cs` for change notification, no MVVM framework, heavy code-behind in places.

### Static config and service classes
- **Location**: golfler_pos_2 (`RestConfig`), sgs-cts-angular (`AuthenticationService.baseUrl`, localStorage).
- **Purpose**: Shared endpoint and session state.
- **Implementation**: Mutable static fields set at login or environment selection.

### Versioned by copy
- **Location**: TeeTimesV2 / V3 controllers, `paymentV1`, `*0` methods in the PHP apps.
- **Purpose**: Keep old clients working during redesigns.
- **Implementation**: Duplicate code with a version suffix.

### Attribute filters
- **Location**: PosApi `ActionFilters/`.
- **Purpose**: Auth, request logging, IP allow-listing.
- **Implementation**: `ApiUserTokenAuthorizationFilter` (optional), `ApiUserTokenMandatoryAuthorizationFilter` (strict), `LogHttpRequest` and similar.

### Background jobs
- **Location**: PosApi, VoucherExpirationWindowsService.
- **Purpose**: Membership billing, voucher expiry, email, LightSpeed polling.
- **Implementation**: Hangfire 1.6.20 with SQL Server storage.

## Critical Dependencies

### Entity Framework
- **Version**: 6.4.4 (PosApi), 6.2.0 (POS), 6.1.3 (a test project).
- **Usage**: Database-first EDMX in the backend, SQLite cache in the POS.
- **Purpose**: Data access.

### ASP.NET Web API / MVC
- **Version**: Web API 5.2.7, MVC 5.2.6.
- **Usage**: PosApi, GolferWebAPI, Golfler.
- **Purpose**: HTTP APIs and admin UI.

### Hangfire
- **Version**: 1.6.20.
- **Usage**: Background jobs in PosApi.
- **Purpose**: Scheduled billing and expiry.

### RestSharp
- **Version**: 105.2.3 (POS), 106.12.0 (PosApi).
- **Usage**: HTTP client.
- **Purpose**: POS to PosApi and backend to partners.

### Angular
- **Version**: 15.2.x with RxJS 6.6.3.
- **Usage**: CCOnline.
- **Purpose**: Web UI. RxJS 6 with Angular 15 is a version mismatch.

### CodeIgniter
- **Version**: 3.1.13.
- **Usage**: Both PHP apps (system folder bundled in repo).
- **Purpose**: MVC framework.
