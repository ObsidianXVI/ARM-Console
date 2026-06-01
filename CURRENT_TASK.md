# CURRENT TASK

## Release · Feature · Task
Release 1 · Backend Enablement · Permission Flows Hardening

## Status
COMPLETED

## What was done last session
The backend data-replacement pass was completed and committed as `db076d2`. The console now reads live monitored-project ARM data through adaptive overview, explorer, case-detail, and report repositories while preserving seeded fallback behavior for preview and tests.

## What was done this session
- Added runtime telemetry-access probing for monitored projects so the console now distinguishes between projects visible in the registry and projects whose ARM Firestore reads are currently permitted.
- Tightened the data pages to use telemetry-readable project scope, added access-check loading states, and surfaced explicit no-access messaging when monitored-project reads are blocked even though the project is still visible in the console registry.
- Added controller coverage for restricted telemetry projects and reran `dart analyze` via MCP plus the full `flutter test --concurrency=1` suite successfully.

## Remaining work this session
None.

## Definition of done
- [x] monitored-project runtime read access is probed separately from console-owned project visibility
- [x] overview, explorer, case-detail, and reports stop querying projects whose telemetry reads are currently blocked
- [x] blocked monitored-project scope produces explicit loading/no-access behavior instead of generic repository failures
- [x] the new runtime-scope behavior is covered by tests and the full suite remains green

## Next task after this one
Firebase sign-in and runtime auth behavior hardening.

## Blocked on / decisions needed
No open blockers for the permission-flow hardening pass.
