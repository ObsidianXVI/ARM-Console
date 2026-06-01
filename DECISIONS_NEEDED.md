# Decisions Needed

## Monitored-Project Telemetry Auth Model

The console can now sign into its own Firebase project and read the console registry, but Zeaus telemetry is still blocked because the monitored project's Firestore rules only allow `armIssues` list reads and `armCases` reads for that project's own admin role.

Current console behavior:
- The console reads monitored ARM data directly from the browser using a secondary Firebase app per project.
- That means the console is not automatically authenticated inside the monitored Firebase project just because the user signed into `arm-console`.
- For Zeaus, the monitored-project rules require `isAdminRole()` on that project, so the console telemetry probe fails and the UI correctly reports telemetry as unavailable.

Decision needed:
- Should monitored projects relax their ARM telemetry rules to explicitly trust the console's read path?
- Should the console move telemetry reads to a backend proxy/service account instead of browser-side Firestore access?
- Or should the console implement cross-project auth bridging so the same Google user is also signed into each monitored Firebase project?

Recommendation:
- Use a backend proxy/service account for telemetry reads.
- It avoids weakening monitored-project rules and avoids brittle multi-project client-auth synchronization.
