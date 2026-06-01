# ARM Console

This project is a Flutter web app designed to be used to view logs, telemetry, issues, and cases recorded by the ARM Tooling package, which is located at: https://pub.dev/packages/arm_tooling.

## Automated Remote Monitoring (ARM) Tooling

ARM Tooling is a feature that I use for deployed web apps, to allow telemetry collection and for automated error or bug reporting. It can:
- trace errors or bugs down to the specific file and method (which is usually not possible in production due to o0bfuscation)
- log those traces, console logs and errors whenever an issue occurs to Firestore
- collect relevant state/context information
- if the issue is pertaining a visual/UI problem, capture a screenshot and store in GCS
- stack related or the same problems together. so if it sees the same issue is already logged in Firestore, then the telemetry just gets added as evidence, and reported as a separate case, not separate issue.
- when a moderate-to-serious issue occurs (pertaining data integrity), the case ID is displayed to the end-user so they can follow up.
- prevent data corruption or loss perhaps through periodic snapshots or by saving snapshots of the relevant data only when an issue is detected. e.g if the user is inputting a student's onboarding details via the form and an error occurs with network or the server, the inputted data is snapshotted and logged in Firestore for recovery later, with the respective context and instructions
- minimise the bloat, compute overhead, and latency added to the app itself

## The ARM Console for Admin/Dev Use

The ARM console will provide a UI for the dev (myself) as well as specific project admins to log in and view:
- logged cases
- reports/dashboards/metrics
- snapshots/screenshots and supporting data for logged cases

It will not modify monitored project telemetry or evidence data. However, the console now maintains its own Firebase Auth and Firestore setup for console-specific data such as project registry records and admin access scopes. Every monitored project still stores its own ARM data in its own Firestore collections (see the package docs for collection and data shapes).

The app will allow me to add projects:
- each project configuration that I input will have the Firebase creds to access and pull ARM data from that project's Firestore/Storage
- i can configure the admin email accounts for each project. only these emails will be allowed login/sign up to ARM Console (whose auth is managed via Firebase Auth). Admins can only view their own projects. I (dev) can access all projects and data.

Ensure I have a bird's eye view when needed (not just meaningless metrics) to keep urgent information topmost, but also can dive into specific object data.

## Console Auth Setup

Feature 1.2 uses Firebase Auth for sign-in and a console-owned Firestore collection for admin project scope lookup.

### Required local Firebase values

Provide these through local build configuration so `lib/firebase_options.dart` can construct `FirebaseOptions` safely:

- `ARM_CONSOLE_FIREBASE_API_KEY`
- `ARM_CONSOLE_FIREBASE_APP_ID`
- `ARM_CONSOLE_FIREBASE_MESSAGING_SENDER_ID`
- `ARM_CONSOLE_FIREBASE_PROJECT_ID`

Optional values:

- `ARM_CONSOLE_FIREBASE_AUTH_DOMAIN`
- `ARM_CONSOLE_FIREBASE_DATABASE_URL`
- `ARM_CONSOLE_FIREBASE_STORAGE_BUCKET`
- `ARM_CONSOLE_FIREBASE_MEASUREMENT_ID`
- `ARM_CONSOLE_FIREBASE_IOS_BUNDLE_ID`
- `ARM_CONSOLE_FIREBASE_ANDROID_CLIENT_ID`
- `ARM_CONSOLE_FIREBASE_IOS_CLIENT_ID`

If these values are absent, the app stays in a local fallback mode and shows an explicit sign-in unavailable message instead of crashing.

### Current access model

- Google Sign-In is the initial provider for console access.
- Developer superuser access is granted by a Firebase Auth custom claim. The current client implementation treats any of `arm_console_superuser`, `armConsoleSuperuser`, or `superuser` as the developer flag when truthy.
- Project-admin scope is read from the console Firestore collection `console_access`.
- The current document shape is keyed by normalized email and expects a `projectIds` or `projects` array of project ids.
