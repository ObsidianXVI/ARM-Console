# DECISIONS

## Authentication and Access

1. ARM Console uses Firebase Auth on the client. Separate monitored projects will later be accessed by their own Firebase credentials from the client side instead of going through a proxy backend.

2. ARM Console is allowed to maintain its own Firestore data for console-specific configuration such as project registry records and scoped role assignments.

3. Superuser access is derived from Firebase Auth custom claims. The client will trust those claims for the current milestone.

4. Authorization remains client-side for now. If this proves too weak or impractical once multi-project reads are wired in, the backend option will be revisited.

## Data and Runtime Strategy

5. Separate Firebase app instances for monitored projects will be initialized on the client side as needed.

6. Cross-project aggregation is computed on demand in the client and cached in saved values between refreshes unless later query efficiency work changes that approach.

7. The repo keeps a commit-safe `lib/firebase_options.dart` provider that reads local build-time Firebase values instead of committing live credentials. Firestore rules remain the real security boundary.

8. The current superuser claim check accepts the truthy custom claim keys `arm_console_superuser`, `armConsoleSuperuser`, or `superuser`.

9. The current console-side scoped access lookup uses the Firestore collection `console_access`, keyed by normalized email, with canonical `developerProjectIds`, `viewerProjectIds`, and union `projectIds` arrays. Legacy `projectIds` or `projects` arrays are still read as viewer fallback.

10. The console-owned project registry is stored in the Firestore collection `console_projects`, keyed by a slug-style project id and containing the monitored Firebase client config, project-scoped `developerEmails` and `viewerEmails`, audit metadata, read-only posture flag, and latest connection-validation summary.

11. Saving a project updates its `console_projects` document and also merges canonical `developerProjectIds`, `viewerProjectIds`, and union `projectIds` arrays into the affected `console_access` documents so the registry and access index stay aligned.

12. Only the single superuser account, currently `obsidian.infinitum@gmail.com`, receives global cross-project access and project-directory write control. Project-scoped developers and viewers stay limited to assigned projects.

13. Local UI preview can be enabled explicitly with the build-time flag `ARM_CONSOLE_ENABLE_LOCAL_DEV_SESSION=true`, which boots a superuser-scoped in-memory session plus seeded project data when console Firebase credentials are absent.

14. Backend-backed issue routes will use a dedicated immutable `issueId` as the canonical URL identifier instead of relying on the display fingerprint string.

15. Explorer routes keep strict no-access behavior when a URL requests a project scope the current session cannot inspect; the app will not silently coerce the route into another allowed project.

16. Seeded explorer tables may use page-number pagination for now, but the eventual backend-backed explorer should move to cursor pagination before external links depend on numbered pages.
