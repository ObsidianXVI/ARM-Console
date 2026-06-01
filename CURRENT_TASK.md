# CURRENT TASK

## Release · Feature · Task
Release 1 · Backend Enablement · Data Replacement

## Status
COMPLETED

## What was done last session
Feature 1.7 was completed and committed as `7d1754d`. The console now has a routed reports workspace with seeded cross-project analytics, drill-down links, and report-specific filter/query coverage.

## What was done this session
- Added a shared monitored-project ARM telemetry gateway that initializes secondary Firebase apps from the stored client config and reads `armIssues` / `armCases` directly from the monitored Firestore projects.
- Replaced the seeded-only explorer, case-detail, overview, and reports defaults with adaptive repositories that use live monitored-project data when real Firebase config is present and preserve the existing in-memory fallback for preview and tests.
- Mapped the live ARM schema into the console’s existing issue, case, evidence, and reporting models, including derived lifecycle/triage/follow-up values where the raw ARM documents do not yet carry console-specific fields.
- Added targeted unit coverage for the adaptive explorer mapping path, ran `dart analyze` via MCP with no errors, ran `flutter test --concurrency=1` successfully, and did a local web-server/browser boot sanity pass of the app shell under the developer-session flag.

## Remaining work this session
None.

## Definition of done
- [x] overview, explorer, case-detail, and reports can read from live monitored-project ARM Firestore collections
- [x] the existing routed UI contracts stay intact while the repositories switch from seeded-only data to adaptive live-or-seeded behavior
- [x] local/test preview still works without live monitored-project Firebase access
- [x] the new mapping layer is covered by tests and the full suite remains green

## Next task after this one
Permission flows hardening for monitored-project access and scoped runtime behavior.

## Blocked on / decisions needed
No open blockers for the data-replacement pass.
