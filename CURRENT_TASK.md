# CURRENT TASK

## Release · Feature · Task
Release 1 · Feature 1.6 · Case Detail, Snapshots & Evidence

## Status
IN PROGRESS

## What was done last session
Feature 1.5 was completed and committed. The console now has routed issue and case explorers with URL-backed filters, selected-record deep links, preserved auth redirects, and seeded investigative tables.

## What was done this session
- Completed Feature 1.6 with a routed case detail workspace, seeded evidence bundles, incident narrative panels, read-only trace/log/context viewers, structured snapshot inspection, and graceful missing-evidence states.
- Migrated explorer deep links from seeded issue fingerprints toward immutable `issueId` route identifiers while keeping legacy URL parsing backward compatible for local preview links.
- Added widget coverage for direct case-detail routing, case-list to detail navigation, expired evidence handling, and narrow-layout responsiveness.

## Remaining work this session
- Start Feature 1.7 — Reports & Cross-Project Insights.

## Definition of done
- [x] case detail pages summarize the incident clearly
- [x] traces, logs, and context data are readable and copyable
- [x] screenshots and other evidence assets can be inspected from the case page
- [x] snapshots are viewable in a structured read-only inspector
- [x] the case workspace handles missing evidence gracefully

## Next task after this one
Feature 1.7 — Reports & Cross-Project Insights

## Blocked on / decisions needed
No blockers. `DECISIONS_NEEDED.md` is currently clear.
