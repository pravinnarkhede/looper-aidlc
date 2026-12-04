# System Architecture

> Branches analysed: golfler_asp_2, golfler_pos_2, cc_api_manager, cc_membership_portal on release_5_16; sgs-cts-angular on release_v1_17. Sampled analysis.

## System Overview

A monolithic .NET Framework backend (`golfler_asp_2`) exposes two APIs over one shared SQL Server database: **PosApi** for staff and POS clients, and **GolferWebAPI** for customer-facing and mobile clients. Four front ends sit on top: a WPF desktop POS and an Angular web app (both on PosApi), and two thin PHP CodeIgniter apps (both on GolferWebAPI). The PHP apps have no database of their own.

## Architecture Diagram

```mermaid
flowchart TB
    subgraph Staff clients
        POS[golfler_pos_2 WPF POS]
        CCO[sgs-cts-angular CCOnline]
        Mobile[cc_mobile_pos React Native]
    end
    subgraph Customer clients
        Widgets[cc_api_manager iFrames and widgets]
        Portal[cc_membership_portal]
        Apps[cc_ios and cc_android]
    end
    subgraph Backend golfler_asp_2
        PosApi[PosApi Web API 2]
        GolferWebAPI[GolferWebAPI Web API 2]
        Admin[Golfler MVC admin]
        Shared[GolflerShared]
        Model[GolflerDataModel EF6]
        Jobs[Hangfire jobs and Windows services]
    end
    DB[(SQL Server about 431 tables)]
    POS --> PosApi
    CCO --> PosApi
    Mobile --> PosApi
    Widgets --> GolferWebAPI
    Portal --> GolferWebAPI
    Apps --> GolferWebAPI
    PosApi --> Model
    GolferWebAPI --> Model
    Admin --> Model
    Model --> DB
    Jobs --> DB
    PosApi --> Gateways[CardConnect Clover FirstPay Basys Spreedly]
    PosApi --> Partners[QuickBooks HubSpot MailChimp LightSpeed Jonas]
```

## Component Descriptions

### PosApi
- **Purpose**: Internal staff, POS and admin API.
- **Responsibilities**: About 305 controllers covering orders, memberships, tee bookings, events, inventory, reports, vouchers. Runs Hangfire jobs.
- **Dependencies**: GolflerDataModel, GolflerShared (source-shared), SQL Server, payment and partner services.
- **Type**: Application. .NET Framework 4.7.2.

### GolferWebAPI
- **Purpose**: Customer, mobile and partner API.
- **Responsibilities**: About 73 controller files (tee times V2 and V3, orders, events, memberships, vouchers, aggregator integrations). About 162 endpoints, only 7 with auth filters.
- **Dependencies**: GolflerDataModel, GolflerShared.
- **Type**: Application. .NET Framework 4.6.1.

### Golfler (MVC admin)
- **Purpose**: Staff web portal. 9 controllers, jQuery front end of about 638k lines of JS.
- **Type**: Application. .NET Framework 4.6.1.

### CourseWebApi
- **Purpose**: Tee sheet API, deprecated and being consolidated into PosApi.
- **Type**: Application.

### GolflerDataModel and GolflerShared
- **Purpose**: EF6 database-first models (EDMX, about 668 files) and cross-cutting business logic (84 files).
- **Type**: Model / Shared.

### Satellites in golfler_asp_2
- POS (older WPF copy), CCU (.NET Core 3.1, HubSpot OAuth callback), CCACHWebhook, VoucherExpirationWindowsService, MaintenanceConsoleApp, AzureUtilities, HubSpotIntegration, RangeExpress, SSRSReportsViewerProxy.

### golfler_pos_2
- **Purpose**: WPF MVVM desktop POS. Static RestSharp client with about 1,170 methods, one per endpoint. Local SQLite cache. Pusher and WebSocket for realtime.
- **Dependencies**: PosApi, card terminals (PAX, MagTek), printers.
- **Type**: Application. .NET Framework 4.7.1.

### sgs-cts-angular
- **Purpose**: Angular 15 NgModule app. One app module of 2,219 lines, no lazy loading, no state library. Nearly all endpoints live in one 20,080-line service. Electron wrapper for receipt printing.
- **Dependencies**: PosApi.
- **Type**: Application.

### cc_api_manager and cc_membership_portal
- **Purpose**: CodeIgniter 3.1.13 server-rendered MVC with jQuery. 22 controllers each. All data through GolferWebAPI via a curl helper. Hooks for country blocking and CSP.
- **Dependencies**: GolferWebAPI, Spreedly, 1stPay, reCAPTCHA, social login SDKs.
- **Type**: Application.

## Data Flow

```mermaid
sequenceDiagram
    participant G as Golfer
    participant W as Widget or Portal PHP
    participant A as GolferWebAPI
    participant D as SQL Server
    participant P as Payment gateway
    G->>W: Pick tee time
    W->>A: hold_tee_time
    A->>D: Create hold
    G->>W: Pay
    W->>P: Tokenise card
    W->>A: booking and payment
    A->>P: Charge
    A->>D: Save booking
    A-->>W: Receipt data
    W-->>G: Receipt
```

## Integration Points

- **External APIs**: CardConnect/CardPointe, Basys, Clover, FirstPay, DelieverN, SoundPayments, POSLink, Spreedly (payments); QuickBooks, Jonas Chorum (accounting); HubSpot, MailChimp, Campaign Monitor, SendGrid, Twilio (CRM and messaging); LightSpeed, Aptech, CapPatrol, Reserve with Google, PlayersFirst, XGolf, RangeExpress (partners); Azure OpenAI and Semantic Kernel (AI chat); Google reCAPTCHA, Google and Facebook login.
- **Databases**: One shared SQL Server (EF6 contexts GolflerEntities and GolflerDataModelEntities, Hangfire storage in the same DB), Azure Cosmos/DocumentDB (log sink), Azure Search, SQLite on the POS client.
- **Third-party Services**: New Relic, Pusher, HockeyApp (retired), WinSparkle auto-update, Jenkins for deploys.

## Infrastructure Components

- **CDK Stacks**: None found. No Terraform or CloudFormation.
- **Deployment Model**: Jenkins scripts (`JenkinsAutomation/`) for the backend, per-client Web.CCnn.config transforms (about 40), PHP apps deployed with Deployer behind nginx, POS updated through WinSparkle. Bitbucket pipelines only mirror repos to GitHub.
- **Networking**: Per-club PosApi hosts (for example posapi-ccNN.club-caddie.com). PosApi CORS is open to all origins. Not otherwise documented in the repos.
