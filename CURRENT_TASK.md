# CURRENT TASK

## Release · Feature · Task
Release 1 · Backend Enablement · Firebase Sign-In Runtime Behavior

## Status
COMPLETED

## What was done last session
The monitored-project permission-flow hardening pass was completed and committed as `0662f83`. The console now separates project-registry visibility from telemetry-readable scope so unreadable monitored projects no longer poison the routed data pages.

## What was done this session
- Exposed interactive sign-in capability from the auth gateway layer so the signed-out runtime flow now knows whether real Firebase Google sign-in is actually available or the app is operating in fallback mode.
- Hardened the signed-out page to disable the Google sign-in action when console Firebase auth is unavailable and to show an explicit runtime message instead of waiting for the user to click into a failure.
- Updated auth-focused widget/test doubles for the new runtime capability contract and reran `dart analyze` via MCP plus the full `flutter test --concurrency=1` suite successfully.

## Remaining work this session
None.

## Definition of done
- [x] the signed-out runtime path explicitly distinguishes between live Firebase auth and fallback mode
- [x] the sign-in action is disabled when console Firebase auth is unavailable instead of presenting a dead runtime path
- [x] auth test doubles implement the new capability contract and the full suite remains green
- [x] existing live-sign-in and signed-out routing behavior stays intact

## Next task after this one
Production smoke validation for live console Firebase auth/bootstrap once the console Firebase environment values are available.

## Blocked on / decisions needed
No open blockers for the auth-runtime hardening pass.
