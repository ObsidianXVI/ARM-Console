# CURRENT TASK

## Release · Feature · Task
Release 1 · Backend Enablement · Production Smoke Validation

## Status
COMPLETED

## What was done last session
The Firebase sign-in runtime hardening pass was completed and committed as `07c4318`. The signed-out console now disables sign-in cleanly when live Firebase auth is unavailable and stays explicit about fallback mode.

## What was done this session
- Added a local helper script, `tool/flutter_with_console_env.sh`, that reads the console Firebase client fields from `.env` and forwards only those values as `ARM_CONSOLE_FIREBASE_*` dart-defines.
- Documented the helper workflow in `README.md` so live console bootstrap can be exercised locally without copying secrets into tracked files or bundling unrelated `.env` values.
- Ran a live web-server bootstrap smoke check using the `.env`-backed helper and confirmed the app starts with real console Firebase configuration and reports no runtime errors during boot.
- Hardened post-sign-in auth resolution so Firestore failures while loading `console_access` no longer escape as uncaught runtime errors or leave the sign-in button stuck in `Signing in...`.
- Added controller and routed-widget regressions that verify a failed Firestore access lookup signs the user back out cleanly and returns the app to an explicit recoverable error state.
- Cleared the outstanding analyzer diagnostics in the touched constructors and revalidated the repo with `flutter analyze` and the full `flutter test --concurrency=1` suite.
- Scoped Firestore project-directory reads to the assigned `console_access.projectIds` set so project-admin sessions no longer depend on broad collection reads and can run under strict document-level rules.
- Added and deployed `firestore.rules`, wired `firebase.json` to the Firestore ruleset, and documented the console bootstrap flow in `README.md`.
- Seeded the live console Firestore collections with `console_projects/zeaus-marketing` and `console_access/obsidian.infinitum@gmail.com`, then immediately restored the secure ruleset.
- Aligned the app-side developer-role fallback with the live Firestore bootstrap owner so the seeded bootstrap account is treated as a developer session even before Firebase custom claims are provisioned.
- Surfaced the real telemetry probe failure in the no-access messaging so blocked monitored projects now show the underlying read rejection instead of only a generic availability warning.
- Confirmed the live Google sign-in flow now completes successfully against the console Firebase project and reaches the post-auth shell.
- Added `tool/set_console_claims.sh` and `tool/set_console_claims.cjs` so Firebase Auth developer claims can be provisioned locally without introducing a tracked backend service just for bootstrap access.
- Documented the custom-claims workflow in `README.md`, including both Application Default Credentials and service-account JSON support.
- Validated the new helper with Node and shell syntax checks plus a clean `flutter analyze` run.

## Remaining work this session
- Decide how the console should access ARM telemetry for monitored projects whose own Firestore rules require that project's authenticated admin role.

## Definition of done
- [x] local `.env` values can drive console Firebase bootstrap without copying secrets into tracked files
- [x] the helper only forwards the console Firebase client fields and leaves unrelated `.env` entries untouched
- [x] live console bootstrap starts successfully from the `.env`-backed helper without runtime errors
- [x] post-sign-in Firestore bootstrap failures return the app to an explicit recoverable auth state instead of throwing an uncaught runtime error
- [x] live console Firestore rules exist and allow the console registry collections to be read under scoped access
- [x] the initial `console_projects` and `console_access` documents are seeded in the live Firebase project
- [x] the bootstrap owner email is treated consistently as a developer session in both Firestore rules and the app auth layer
- [x] interactive Google sign-in and post-auth shell access are manually smoke-validated against the live console Firebase project

## Next task after this one
Settle and implement the monitored-project telemetry access strategy so live ARM data can be read without depending on client-side cross-project admin identities.

## Blocked on / decisions needed
Live console auth/bootstrap is now working. The remaining architecture question is monitored-project telemetry access: the console currently uses browser-side Firestore reads against secondary Firebase projects, but Zeaus ARM telemetry is protected by the monitored project's own admin-role rules. Firebase Auth custom-claim bootstrap is now unblocked by the new local provisioning helper.
