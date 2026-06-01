# CURRENT TASK

## Release · Feature · Task
Release 1 · Feature 1.2 · Authentication & Access Control

## Status
COMPLETED

## What was done last session
Feature 1.1 was completed and committed. The app now has the routed ARM Console shell, shared primitives, and baseline widget coverage.

## What was done this session
- Reviewed the user’s answers in `DECISIONS_NEEDED.md`.
- Began Feature 1.2 implementation planning around Firebase Auth, client-side access control, console-owned Firestore config data, and developer claims.
- Promoted answered architecture items into `DECISIONS.md`.
- Added commit-safe Firebase bootstrap and auth configuration loading through `lib/firebase_options.dart` and `app_bootstrap.dart`.
- Implemented Firebase Auth and access-control domain code with signed-out, authenticated, unauthorized, and session-expired states.
- Added guarded routes for `/boot`, `/sign-in`, `/unauthorized`, and `/session-expired`.
- Wired the shared shell to signed-in session scope and sign-out actions.
- Added auth controller unit tests and auth-routing widget tests.
- Ran static analysis and widget tests successfully.

## Remaining work this session
None.

## Definition of done
- [x] Firebase Auth is wired in through environment configuration
- [x] signed-in and signed-out states are implemented
- [x] project access is scoped correctly for developer vs admin users
- [x] unauthorized access paths show explicit UX instead of failing silently
- [x] auth tests and analysis pass

## Next task after this one
Feature 1.3 — Project Directory & Configuration

## Blocked on / decisions needed
No blockers recorded.
