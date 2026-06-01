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

## Remaining work this session
- Complete a manual browser Google sign-in against the live console Firebase project and verify post-auth shell/project access behavior.

## Definition of done
- [x] local `.env` values can drive console Firebase bootstrap without copying secrets into tracked files
- [x] the helper only forwards the console Firebase client fields and leaves unrelated `.env` entries untouched
- [x] live console bootstrap starts successfully from the `.env`-backed helper without runtime errors
- [ ] interactive Google sign-in and post-auth shell access are manually smoke-validated against the live console Firebase project

## Next task after this one
Complete live interactive sign-in smoke validation for the console Firebase project.

## Blocked on / decisions needed
No architecture blockers. Manual browser sign-in is still pending because it requires an interactive Google auth flow.
