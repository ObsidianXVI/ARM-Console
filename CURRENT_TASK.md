# CURRENT TASK

## Release · Feature · Task
Release 1 · Feature 1.5 · Issues & Cases Explorer

## Status
COMPLETED

## What was done last session
Feature 1.4 was completed and committed. The console now has a scoped overview dashboard with urgent triage panels, role-aware scope messaging, filter-driven summary cards, and local seeded data for investigation flows.

## What was done this session
- Replaced the placeholder investigation tables with dedicated issue and case explorer pages backed by deterministic seeded data, URL-driven filters, pagination, and selected-record deep links.
- Preserved issue and case deep links through auth bootstrap and sign-in redirects so route state survives refresh and routed entry instead of collapsing back to the overview page.
- Added explorer query/model tests plus routed widget coverage for filter restoration, issue-to-case navigation, parent-issue links, scoped no-access handling, and narrow-layout validation.

## Remaining work this session
None.

## Definition of done
- [x] issues and cases each have dedicated explorer views
- [x] filters, sorting, and search are available on the main tables
- [x] URL state preserves investigative context
- [x] issue-to-case navigation is explicit and reliable
- [x] table behavior is covered by tests and responsive validation

## Next task after this one
Feature 1.6 — Case Detail, Snapshots & Evidence

## Blocked on / decisions needed
No blockers. Follow-on backend-facing route decisions were recorded in `DECISIONS_NEEDED.md`.
