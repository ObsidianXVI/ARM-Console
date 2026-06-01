# Decisions Needed

1. Issue deep links currently use the issue fingerprint string as the canonical route identifier because the seeded console data has no separate stable issue ID yet. Decide whether backend-backed issue routes should keep fingerprint-based URLs or introduce a dedicated immutable `issueId`.

2. The new explorer currently treats unauthorized `project` query parameters as an explicit no-access state instead of silently coercing the route into an allowed scope. Confirm whether that strict behavior should remain once real backend data replaces the in-memory explorer repository.

3. Feature 1.5 uses client-side page-number pagination (`page`) because the explorer is still seeded and in-memory. Decide whether future server-backed tables should preserve that URL contract or switch to cursor-based pagination before external links depend on it.
