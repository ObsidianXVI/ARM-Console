# CURRENT TASK

## Release · Feature · Task
Release 1 · Feature 1.3 · Project Directory & Configuration

## Status
COMPLETED

## What was done last session
Feature 1.1 was completed and committed. The app now has the routed ARM Console shell, shared primitives, and baseline widget coverage.

## What was done this session
- Replaced the placeholder projects surface with Feature 1.3 project-directory implementation.
- Added console-owned project domain, repository, validation, and controller layers with in-memory and Firestore-backed flows.
- Added the shell project switcher and propagated current project scope across the routed shell and placeholder pages.
- Built the multi-section project registration and edit screen with metadata, Firebase config, admin allowlist editing, review summary, and read-only guardrails.
- Implemented read-only connection validation through secondary Firebase app bootstrap plus Firestore and Storage probes.
- Added an explicit local UI preview mode using `ARM_CONSOLE_ENABLE_LOCAL_DEV_SESSION=true` so the shell and project directory can be debugged without live Firebase wiring.
- Added project-controller tests and expanded shell widget coverage for the new project-scope behavior.
- Verified the feature with `dart analyze` via MCP, `flutter test`, and a browser preview of the local shell under the local-dev session.

## Remaining work this session
None.

## Definition of done
- [x] projects can be listed, added, and edited
- [x] the shell includes a working project switcher
- [x] admin email access can be managed per project
- [x] connection validation exists for configured projects
- [x] read-only intent is clear in the setup flow and docs

## Next task after this one
Feature 1.4 — Overview Dashboard & Priority Triage

## Blocked on / decisions needed
No blockers recorded.
