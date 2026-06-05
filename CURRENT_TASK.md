# CURRENT TASK

## Release · Feature · Task
Release 1 · Authentication & Access Control · Console Role Model Expansion

## Status
COMPLETED

## What was done last session
The live console bootstrap pass was completed. Firebase sign-in, scoped Firestore registry reads, secure rules deployment, and the bootstrap custom-claims helper were all in place, but the console still used the older developer-versus-project-admin access model.

## What was done this session
- Replaced the old developer/project-admin split with three explicit roles: global `superuser`, project-scoped `developer`, and project-scoped `viewer`.
- Updated the auth session model and `console_access` reader to load canonical `developerProjectIds`, `viewerProjectIds`, and union `projectIds`, while preserving legacy `projectIds`/`projects` reads as viewer fallback.
- Updated the project registry model so `console_projects` now stores `developerEmails` and `viewerEmails`, and project saves sync the derived access index back into `console_access`.
- Tightened Firestore rules so only the superuser can mutate the registry or access index, while project-scoped users can still read only their assigned projects.
- Refreshed the Projects UI, shell copy, overview/report scope language, and local bootstrap tooling to reflect the new role model end to end.
- Added and updated auth, controller, and widget regressions, then validated the repo with `dart analyze` via MCP and `flutter test --concurrency=1`.
- Added Firebase Hosting deployment support notes after task completion: release builds now have a documented helper that injects the required console Firebase web config from `.env`, and Hosting now rewrites all paths to `/index.html` so Flutter web deep links continue to work after deploy.
- Rewrote the monitored-project provisioning helper as a Dart CLI so it parses `projects.json` safely and keeps the same interactive Firebase/API/database/bucket checks while prompting before each action.
- Extended the local ARM Firebase compatibility checker so it can auto-detect or explicitly read a nearby Dart options file, while still falling back to `.env` when no Dart config exists.
- Extended the local ARM Firebase compatibility checker again so it now audits local Firestore and Storage rules presence, verifies `firebase.json` wiring when available, fails obvious public allow rules, and warns when it cannot confirm a standard auth guard.

## Remaining work this session
- None.

## Definition of done
- [x] the console auth model distinguishes `superuser`, project-scoped `developer`, and project-scoped `viewer`
- [x] project-scoped access can represent different roles on different projects for the same email
- [x] `console_projects` stores explicit developer/viewer assignments instead of a single admin allowlist
- [x] `console_access` stores canonical scoped-role arrays that the app and Firestore rules both understand
- [x] only the superuser can change the console registry and access assignments
- [x] project-scoped users remain limited to their assigned projects
- [x] analyzer and tests pass after the role-model migration

## Next task after this one
Settle and implement the monitored-project telemetry access strategy so live ARM data can be read without depending on client-side cross-project admin identities, while preserving the new role model.

## Blocked on / decisions needed
The remaining open architecture decision is still monitored-project telemetry access. The console can now express the correct console-side roles cleanly, but live ARM reads are still blocked when a monitored project's own Firestore rules require that project's authenticated admin role.
