# Decisions Needed

## Authentication and Access Architecture

1. How should ARM Console obtain read access to Firestore and Storage across multiple target Firebase projects?
   Options include per-project users, a backend that mints project-specific access, or a proxy/aggregation backend.
   This blocks Feature 1.2 auth design and every later data feature.

2. Where will the console's own project registry and per-project admin allowlists be persisted?
   README says the console should not require its own monitored-project Firestore/Storage setup, but Features 1.2 and 1.3 need a source of truth for project configs and admin scopes.

3. What is the source of truth for developer-level superuser access?
   Decide whether this lives in Auth custom claims, console-managed config, or another trusted backend.

4. Will authorization remain client-side only, or should a backend validate allowlists and proxy sensitive cross-project reads?
   This affects security, feasibility, and how route guards should be designed in Feature 1.2.

## Platform and Data Strategy

5. Should the app initialize multiple `FirebaseApp` instances client-side, or should all project reads flow through a backend?
   This shapes project switching, caching, and cross-project dashboards.

6. How should cross-project reporting and aggregation be computed?
   Decide between client fan-out, pre-aggregated backend queries, or another reporting pipeline before Features 1.4 and 1.7.

7. How should environment configuration be loaded for Flutter web?
   Decide between `--dart-define`, hosted runtime config, or a hybrid approach for `.env`-backed values.
