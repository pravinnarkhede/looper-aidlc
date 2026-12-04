# Dependencies

## Internal Dependencies

```mermaid
flowchart LR
    CCOnline[sgs-cts-angular] -->|REST| PosApi
    POSApp[golfler_pos_2] -->|REST| PosApi
    MobilePOS[cc_mobile_pos not analysed] -->|REST| PosApi
    ApiManager[cc_api_manager] -->|REST| GolferWebAPI
    Portal[cc_membership_portal] -->|REST| GolferWebAPI
    Apps[cc_ios and cc_android not analysed] -->|REST| GolferWebAPI
    subgraph golfler_asp_2
        PosApi --> GolflerDataModel
        GolferWebAPI --> GolflerDataModel
        Golfler --> GolflerDataModel
        CourseWebApi --> GolflerDataModel
        PosApiUnitTest --> GolflerDataModel
        GolflerShared -.compiled into.-> PosApi
        GolflerShared -.compiled into.-> GolferWebAPI
    end
    GolflerDataModel --> DB[(SQL Server)]
```

### sgs-cts-angular depends on PosApi
- **Type**: Runtime (HTTP)
- **Reason**: Staff operations. Base URL chosen at runtime per club and stored in browser storage. Static `APIKey` header.

### golfler_pos_2 depends on PosApi
- **Type**: Runtime (HTTP)
- **Reason**: Every POS operation, one client method per endpoint, with an `ApiKey` and POS version header.

### cc_api_manager and cc_membership_portal depend on GolferWebAPI
- **Type**: Runtime (HTTP)
- **Reason**: They hold no data of their own. All business logic and data go through GolferWebAPI, with a static `APIKey` header.

### PosApi, GolferWebAPI, Golfler, CourseWebApi and PosApiUnitTest depend on GolflerDataModel
- **Type**: Compile (ProjectReference)
- **Reason**: Shared EF6 models. There is no layering beyond this.

### GolflerShared is compiled into PosApi and GolferWebAPI
- **Type**: Compile (shared project, source-level)
- **Reason**: Cross-cutting business logic shared without a binary dependency.

### PosApi and GolferWebAPI share one database
- **Type**: Runtime
- **Reason**: One SQL Server schema for both APIs and for Hangfire storage. A schema change affects both.

### Sibling consumers not analysed
- cc_mobile_pos uses PosApi; cc_ios and cc_android use GolferWebAPI. Treat any API contract change as affecting them.

## External Dependencies

### Payment gateways
- **Version**: Not versioned (service integrations)
- **Purpose**: Card processing. CardConnect/CardPointe, Basys, Clover, FirstPay (also ACH webhooks), DelieverN, SoundPayments, POSLink PAX, IzonTrx, Authorize.Net (POS), BluePay (POS), Spreedly (token vault, called directly by POS, CCOnline and PHP apps). The gateway used is chosen per club.
- **License**: Commercial services

### Accounting and CRM
- **Version**: IppDotNetSdk for QuickBooks 12.1.0 (PosApi)
- **Purpose**: QuickBooks, Jonas Chorum exports, HubSpot, MailChimp, Campaign Monitor, SendGrid, Twilio
- **License**: Commercial services; SDK licence not checked

### Partner and tee-time ecosystem
- **Version**: Not versioned
- **Purpose**: Reserve with Google, PlayersFirst, XGolf, LightSpeed (OAuth plus polling), Aptech, CapPatrol, RangeExpress, Inrange, Yellow Dog (FTP report upload)
- **License**: Commercial services

### Azure services
- **Version**: Azure.AI.OpenAI 2.1.0-beta.2, Semantic Kernel 1.30.0, Azure.Search.Documents 11.5.0-beta.5, Azure.Identity 1.10.3, Microsoft.Azure.DocumentDB 2.4.1
- **Purpose**: AI chat, search, identity, log sink
- **License**: Commercial; several packages are pre-release

### Hangfire
- **Version**: 1.6.20
- **Purpose**: Background jobs
- **License**: LGPL or commercial (not verified here)

### iTextSharp
- **Version**: 5.5.13
- **Purpose**: PDF generation in the POS
- **License**: AGPL (commercial use needs a licence or replacement)

### Browser and identity services
- **Version**: Not versioned
- **Purpose**: Google reCAPTCHA (v3 on card charges), Google and Facebook login, New Relic, ip-api (geo blocking in the member portal), Pusher
- **License**: Commercial or free-tier services

### Front-end libraries
- **Version**: Angular 15.2.x, RxJS 6.6.3, Bootstrap 4.3, jQuery (1.7 to 3.4), chart.js 2.9, gojs 3.1
- **Purpose**: UIs for CCOnline, the MVC admin and the PHP apps
- **License**: Mostly MIT; gojs and Syncfusion are commercial
