# Reverse Engineering Metadata

**Analysis Date**: 2026-12-04
**Analyzer**: AI-DLC
**Workspace**: stable codebase at `looper-code-artifacts\stable-codebase\` (relative to the workspace root)
**Total Files Analyzed**: about 27,000 files in scope (9,652 + 3,712 + 3,785 + 4,410 + 5,424 tracked files). Analysis was by sampling and structure scans, not a line-by-line read.

## Repos and Branches Analysed

| Repo | Branch | HEAD | Tracked files |
|---|---|---|---|
| golfler_asp_2 | release_5_16 | 4bc6cf6 | 9,652 |
| golfler_pos_2 | release_5_16 | 3f79b92 | 3,712 |
| sgs-cts-angular | release_v1_17 | b15ae9e | 3,785 |
| cc_api_manager | release_5_16 | 8b80bc8 | 4,410 |
| cc_membership_portal | release_5_16 | 427bd06 | 5,424 |

Not analysed: cc_mobile_pos (Flex and FnB), cc_ios, cc_android (not in this environment's repo selection).

## Known Limits
- One analysis agent per repo; business descriptions are inferred from names and the repos' own docs.
- Figures taken from repo docs are marked "(doc)" in the artifacts. The golfler_asp_2 "about 200k lines" figure is an estimate; its EF model count differs slightly between two counting methods.
- sgs-cts-angular spec files were not opened, so real test coverage is unknown.
- Branch values come from `looper-code\artifacts\project-structure.md` as edited in this workspace (committed locally in `looper-code` as 732fc0d, not pushed; newer than the upstream table).

## Artifacts Generated
- [x] business-overview.md
- [x] architecture.md
- [x] code-structure.md
- [x] api-documentation.md
- [x] component-inventory.md
- [x] technology-stack.md
- [x] dependencies.md
- [x] code-quality-assessment.md
