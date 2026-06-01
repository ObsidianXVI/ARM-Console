# CURRENT TASK

## Release · Feature · Task
Release 1 · Backend Enablement · Production Smoke Validation

## Status
IN PROGRESS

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

## Remaining work this session
- Repeat the manual browser Google sign-in smoke check and verify post-auth shell/project access now that the console collections and rules are live.

## Definition of done
- [x] local `.env` values can drive console Firebase bootstrap without copying secrets into tracked files
- [x] the helper only forwards the console Firebase client fields and leaves unrelated `.env` entries untouched
- [x] live console bootstrap starts successfully from the `.env`-backed helper without runtime errors
- [x] post-sign-in Firestore bootstrap failures return the app to an explicit recoverable auth state instead of throwing an uncaught runtime error
- [x] live console Firestore rules exist and allow the console registry collections to be read under scoped access
- [x] the initial `console_projects` and `console_access` documents are seeded in the live Firebase project
- [ ] interactive Google sign-in and post-auth shell access are manually smoke-validated against the live console Firebase project

## Next task after this one
Repeat live interactive sign-in smoke validation for the console Firebase project now that Firestore collections and rules are live.

## Blocked on / decisions needed
No architecture blockers. The remaining unchecked step is a manual Google sign-in through the live app to confirm the post-auth shell loads correctly against the seeded console registry.
