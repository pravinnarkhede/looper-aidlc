# Component Inventory

> Analysed repos: golfler_asp_2, golfler_pos_2, sgs-cts-angular, cc_api_manager, cc_membership_portal. cc_mobile_pos, cc_ios and cc_android exist in the platform but were not cloned in this environment.

## Application Packages
- PosApi - ASP.NET Web API 2 (net472) - staff, POS and admin API, about 305 controllers
- GolferWebAPI - Web API 2 (net461) - customer, mobile and partner API, about 73 controller files
- Golfler - MVC 5 (net461) - staff web admin portal, 9 controllers
- CourseWebApi - Web API (net461) - tee sheet API, deprecated
- POS (in golfler_asp_2) - WPF (net45) - older desktop POS copy
- CCU - .NET Core 3.1 - HubSpot OAuth callback
- golfler_pos_2 / POSApp - WPF (net471) - staff desktop POS
- sgs-cts-angular - Angular 15 - CCOnline staff web app, with an Electron wrapper in `electron/`
- cc_api_manager - CodeIgniter 3.1.13 - booking iFrames, widgets and API Manager admin
- cc_membership_portal - CodeIgniter 3.1.13 - member and customer self-service portal

## Infrastructure Packages
- GolflerDB - SQL Server database project (.sqlproj, about 1,018 .sql scripts, no migration framework) - schema, stored procedures
- JenkinsAutomation / PipelineScripts (in golfler_asp_2) - Jenkins - deploy automation
- deploy.php with deployer.phar (cc_api_manager) - Deployer - PHP deploys
- bitbucket-pipelines.yml (all five repos) - Bitbucket Pipelines - daily mirror to GitHub only, no build or test
- CDK, Terraform and CloudFormation: none found

## Shared Packages
- GolflerDataModel - class library (net452) - EF6 EDMX models, about 668 files
- GolflerShared - shared project (.shproj, 84 .cs) - cross-cutting logic compiled into each consumer
- POSApp.Data - class library - POS DTOs, REST data access, SQLite helpers
- AzureUtilities, HubSpotIntegration - helper libraries for integrations

## Background and Integration Packages
- VoucherExpirationWindowsService - Windows service - voucher expiry
- MaintenanceConsoleApp - console - maintenance jobs
- CCACHWebhook - webhook receiver - ACH events
- RangeExpress, SSRSReportsViewerProxy - integrations - driving range and report viewer proxy

## Test Packages
- PosApiUnitTest - MSTest - 2 test classes, about 14 test methods, for roughly 430 controllers
- POSUnitTest (golfler_pos_2) - MSTest - 14 files, about 50 test methods
- sgs-cts-angular specs - Karma and Jasmine - 661 spec files for 811 components and 60 services (many may be generated stubs, not verified); Protractor e2e (deprecated)
- cc_api_manager, cc_membership_portal - none

## Total Count
- **Total Packages**: 28 (solution projects and repos listed above)
- **Application**: 10
- **Infrastructure**: 4 (plus 1 build-automation folder group)
- **Shared**: 4
- **Test**: 3 test projects (plus 661 Angular spec files)
- Background and integration packages: 5 (counted separately)
