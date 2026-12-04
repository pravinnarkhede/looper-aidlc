# Technology Stack

## Programming Languages
- C# - .NET Framework 4.7.2 (PosApi), 4.6.1 (GolferWebAPI, Golfler, CourseWebApi), 4.5.2 (data model), 4.7.1 (POS) - backend and desktop; CCU on .NET Core 3.1 (end of life)
- TypeScript - 4.9.5 - CCOnline
- PHP - 8.5.12 runtime for cc_api_manager (from release_5_12); not pinned for cc_membership_portal - web front ends
- JavaScript - jQuery 1.7 to 1.9 in the MVC admin (about 638k lines), jQuery 3.4 in CCOnline, jQuery in both PHP apps
- T-SQL - SQL Server schema scripts
- XAML - WPF views

## Frameworks
- ASP.NET Web API 2 (5.2.7) and MVC 5 (5.2.6) - backend APIs and admin
- Entity Framework 6.4.4 - database-first data access in the backend (6.2.0 in POS)
- Hangfire 1.6.20 (with SqlServer storage) - background jobs
- WPF with MahApps.Metro 1.4.0-ALPHA026 - desktop POS UI
- Angular 15.2.x with RxJS 6.6.3 (mismatch) and Angular Material 15 - CCOnline
- CodeIgniter 3.1.13 - both PHP apps
- Swashbuckle 5.6 - API documentation
- Azure.AI.OpenAI 2.1.0-beta.2 and Semantic Kernel 1.30.0 - AI chat in PosApi

## Infrastructure
- SQL Server - single shared database (about 431 tables)
- Azure Cosmos/DocumentDB (log sink), Azure Search, Azure Blob (CCOnline file storage)
- nginx in front of the PHP apps; memcached configured but sessions use files
- Pusher and WebSocket - realtime in POS and CCOnline
- New Relic - monitoring in CCOnline and the member portal
- Per-club hosted deployments (about 40 PosApi configs)

## Build Tools
- MSBuild / Visual Studio with NuGet `packages.config` - backend and POS
- Angular CLI 15.2.11 with `patch-package` - CCOnline
- Jenkins - backend deploys
- Deployer - cc_api_manager
- WinSparkle - POS auto-update
- Composer: present in cc_api_manager but with no packages; none in cc_membership_portal

## Testing Tools
- MSTest (TestFramework 1.2.1 to 1.4.0) - backend and POS
- Karma 6.4.4 with Jasmine-core 3.5 - CCOnline unit tests
- Protractor 7 - CCOnline e2e (deprecated)
- Lint: tslint 6.1 with codelyzer 5 (both end of life) in CCOnline. No analyzers in the .NET repos. No PHP linting beyond `php -l`.
- PHP apps: no tests

## Notable Libraries and Versions
- Newtonsoft.Json 13.0.3 (PosApi), 12.0.2 (POS), 11.0.1 (a test project)
- RestSharp 106.12.0 (PosApi), 105.2.3 (POS)
- NLog 4.7.2, Serilog 2.9.0, log4net 2.0.8 (POS)
- SendGrid 9.11.0, Twilio 5.68.2
- IppDotNetSdkForQuickBooksApiV3 12.1.0 (PosApi), 8.0.0 (POS)
- iTextSharp 5.5.13 (AGPL licence), PDFsharp-MigraDoc, TallComponents PDF rasterizer
- AuthorizeNet 1.9.5, Spreedly (called directly by POS and CCOnline)
- CCOnline UI: Bootstrap 4.3, ngx-bootstrap 5.5.0, ng-bootstrap 4.0.4, sweetalert2 7.32, chart.js 2.9, gojs 3.1, jspdf 1.5, pdfmake 0.2.10
- PHP vendored: mPDF, PHPExcel, Facebook SDK, Google API client
- Many dependencies are end of life or pre-release; see the quality assessment.
