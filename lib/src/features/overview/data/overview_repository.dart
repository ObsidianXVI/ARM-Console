import 'package:arm_console/src/features/overview/domain/overview_models.dart';

abstract interface class OverviewRepository {
  Future<OverviewSnapshot> load({
    required OverviewQuery query,
    required List<OverviewProjectReference> activeProjects,
  });
}

class InMemoryOverviewRepository implements OverviewRepository {
  const InMemoryOverviewRepository();

  @override
  Future<OverviewSnapshot> load({
    required OverviewQuery query,
    required List<OverviewProjectReference> activeProjects,
  }) async {
    final int multiplier = query.dateRange.multiplier;
    int criticalIssues = 0;
    int openCases = 0;
    int freshIncidents = 0;
    int healthyProjects = 0;
    int criticalMix = 0;
    int highMix = 0;
    int mediumMix = 0;

    final List<OverviewQueueItem> queueItems = <OverviewQueueItem>[];
    final List<OverviewPostureCard> postureCards = <OverviewPostureCard>[];
    final List<int> issueTrendValues = <int>[0, 0, 0, 0, 0, 0, 0];
    final List<int> severityTrendValues = <int>[0, 0, 0, 0, 0, 0, 0];

    for (final OverviewProjectReference project in activeProjects) {
      final _ProjectSeed seed = _projectSeeds[project.id] ?? _emptySeed(project.id);
      criticalIssues += seed.criticalIssues * multiplier;
      openCases += seed.openCases * multiplier;
      freshIncidents += seed.freshIncidents * multiplier;
      if (seed.criticalIssues == 0) {
        healthyProjects += 1;
      }

      criticalMix += seed.severityMix.critical * multiplier;
      highMix += seed.severityMix.high * multiplier;
      mediumMix += seed.severityMix.medium * multiplier;

      if (_allowsSeverity(query.severityFilter, seed.primarySeverity)) {
        queueItems.addAll(
          seed.queueItems.map(
            (_QueueSeed queue) => OverviewQueueItem(
              title: queue.title,
              subtitle: '${queue.subtitle} · ${query.dateRange.label}',
              projectLabel: project.name,
              severity: queue.severity,
              routePath: queue.routePath,
              incidentCount: queue.incidentCount * multiplier,
            ),
          ),
        );
      }

      postureCards.addAll(
        seed.postureCards.map(
          (_PostureSeed posture) => OverviewPostureCard(
            title: posture.title,
            description: posture.description,
            targetPath: posture.targetPath,
            tone: posture.tone,
          ),
        ),
      );

      for (int index = 0; index < issueTrendValues.length; index++) {
        issueTrendValues[index] += seed.issueTrend[index] * multiplier;
        severityTrendValues[index] += seed.severityTrend[index] * multiplier;
      }
    }

    final List<OverviewQueueItem> filteredQueueItems = queueItems
        .where(
          (OverviewQueueItem item) =>
              _allowsSeverity(query.severityFilter, item.severity),
        )
        .toList()
      ..sort((OverviewQueueItem left, OverviewQueueItem right) {
        final int severityCompare = _severityRank(right.severity).compareTo(
          _severityRank(left.severity),
        );
        if (severityCompare != 0) {
          return severityCompare;
        }
        return right.incidentCount.compareTo(left.incidentCount);
      });

    final OverviewSeverityMix severityMix = switch (query.severityFilter) {
      OverviewSeverityFilter.criticalOnly => OverviewSeverityMix(
        critical: criticalMix,
        high: 0,
        medium: 0,
      ),
      OverviewSeverityFilter.criticalAndHigh => OverviewSeverityMix(
        critical: criticalMix,
        high: highMix,
        medium: mediumMix,
      ),
    };

    return OverviewSnapshot(
      query: query,
      activeProjects: activeProjects,
      counts: OverviewCounts(
        criticalIssues: criticalIssues,
        openCases: openCases,
        freshIncidents: freshIncidents,
        healthyProjects: healthyProjects,
      ),
      urgentItems: filteredQueueItems.take(5).toList(),
      postureCards: postureCards.take(4).toList(),
      issueVolumeTrend: OverviewTrendSeries(
        title: 'Issue volume',
        subtitle: 'Escalation-worthy fingerprints by day.',
        targetPath: '/issues',
        points: _toTrendPoints(issueTrendValues),
      ),
      severityTrend: OverviewTrendSeries(
        title: 'Severity pressure',
        subtitle: 'Critical and high-severity case pressure over time.',
        targetPath: '/reports',
        points: _toTrendPoints(severityTrendValues),
      ),
      severityMix: severityMix,
      overloaded: filteredQueueItems.length >= 4 || criticalIssues >= 10,
    );
  }

  bool _allowsSeverity(
    OverviewSeverityFilter filter,
    OverviewSeverity severity,
  ) {
    return switch (filter) {
      OverviewSeverityFilter.criticalOnly =>
        severity == OverviewSeverity.critical,
      OverviewSeverityFilter.criticalAndHigh =>
        severity != OverviewSeverity.medium,
    };
  }

  int _severityRank(OverviewSeverity severity) {
    return switch (severity) {
      OverviewSeverity.critical => 3,
      OverviewSeverity.high => 2,
      OverviewSeverity.medium => 1,
    };
  }

  List<OverviewTrendPoint> _toTrendPoints(List<int> values) {
    return List<OverviewTrendPoint>.generate(values.length, (int index) {
      return OverviewTrendPoint(label: 'Day ${index + 1}', value: values[index]);
    });
  }
}

class _ProjectSeed {
  const _ProjectSeed({
    required this.criticalIssues,
    required this.openCases,
    required this.freshIncidents,
    required this.severityMix,
    required this.primarySeverity,
    required this.queueItems,
    required this.postureCards,
    required this.issueTrend,
    required this.severityTrend,
  });

  final int criticalIssues;
  final int openCases;
  final int freshIncidents;
  final OverviewSeverityMix severityMix;
  final OverviewSeverity primarySeverity;
  final List<_QueueSeed> queueItems;
  final List<_PostureSeed> postureCards;
  final List<int> issueTrend;
  final List<int> severityTrend;
}

class _QueueSeed {
  const _QueueSeed({
    required this.title,
    required this.subtitle,
    required this.severity,
    required this.routePath,
    required this.incidentCount,
  });

  final String title;
  final String subtitle;
  final OverviewSeverity severity;
  final String routePath;
  final int incidentCount;
}

class _PostureSeed {
  const _PostureSeed({
    required this.title,
    required this.description,
    required this.targetPath,
    required this.tone,
  });

  final String title;
  final String description;
  final String targetPath;
  final OverviewPostureTone tone;
}

const Map<String, _ProjectSeed> _projectSeeds = <String, _ProjectSeed>{
  'core-platform': _ProjectSeed(
    criticalIssues: 4,
    openCases: 11,
    freshIncidents: 3,
    severityMix: OverviewSeverityMix(critical: 4, high: 5, medium: 2),
    primarySeverity: OverviewSeverity.critical,
    queueItems: <_QueueSeed>[
      _QueueSeed(
        title: 'Repeated save failures in Core platform',
        subtitle: 'Integrity-risking cases are still open',
        severity: OverviewSeverity.critical,
        routePath:
            '/issues?q=saveDraft%2Fnetwork-timeout&issueId=issue-save-draft-timeout',
        incidentCount: 11,
      ),
      _QueueSeed(
        title: 'Snapshot recovery gap in Checkout',
        subtitle: 'Recovery payloads missing in recent cases',
        severity: OverviewSeverity.high,
        routePath: '/cases?issueId=issue-checkout-missing-snapshot',
        incidentCount: 4,
      ),
    ],
    postureCards: <_PostureSeed>[
      _PostureSeed(
        title: 'Fresh incident spike',
        description: 'Case volume doubled after the latest release window.',
        targetPath: '/reports',
        tone: OverviewPostureTone.attention,
      ),
      _PostureSeed(
        title: 'Data integrity watch',
        description: 'Recovery hints exist, but unresolved cases are still stacked.',
        targetPath: '/cases?issueId=issue-checkout-missing-snapshot',
        tone: OverviewPostureTone.critical,
      ),
    ],
    issueTrend: <int>[2, 3, 5, 4, 6, 7, 5],
    severityTrend: <int>[1, 2, 3, 3, 4, 5, 4],
  ),
  'customer-portal': _ProjectSeed(
    criticalIssues: 2,
    openCases: 8,
    freshIncidents: 2,
    severityMix: OverviewSeverityMix(critical: 2, high: 4, medium: 3),
    primarySeverity: OverviewSeverity.high,
    queueItems: <_QueueSeed>[
      _QueueSeed(
        title: 'Session expiry loop in Customer portal',
        subtitle: 'Users are bouncing back to sign-in repeatedly',
        severity: OverviewSeverity.high,
        routePath:
            '/issues?q=auth%2Fsession-expired&issueId=issue-auth-session-expired',
        incidentCount: 8,
      ),
    ],
    postureCards: <_PostureSeed>[
      _PostureSeed(
        title: 'Stale unresolved cases',
        description: 'High-priority incidents have not been revisited this morning.',
        targetPath: '/cases?issueId=issue-auth-session-expired',
        tone: OverviewPostureTone.attention,
      ),
    ],
    issueTrend: <int>[1, 2, 2, 3, 3, 4, 3],
    severityTrend: <int>[1, 1, 2, 2, 2, 3, 2],
  ),
  'qa-sandbox': _ProjectSeed(
    criticalIssues: 0,
    openCases: 1,
    freshIncidents: 0,
    severityMix: OverviewSeverityMix(critical: 0, high: 0, medium: 1),
    primarySeverity: OverviewSeverity.medium,
    queueItems: <_QueueSeed>[],
    postureCards: <_PostureSeed>[
      _PostureSeed(
        title: 'Calm validation workspace',
        description: 'No high-severity alerts are active in the current window.',
        targetPath: '/reports',
        tone: OverviewPostureTone.positive,
      ),
    ],
    issueTrend: <int>[0, 0, 1, 0, 1, 0, 0],
    severityTrend: <int>[0, 0, 0, 0, 1, 0, 0],
  ),
};

_ProjectSeed _emptySeed(String id) {
  return const _ProjectSeed(
    criticalIssues: 0,
    openCases: 0,
    freshIncidents: 0,
    severityMix: OverviewSeverityMix(critical: 0, high: 0, medium: 0),
    primarySeverity: OverviewSeverity.medium,
    queueItems: <_QueueSeed>[],
    postureCards: <_PostureSeed>[],
    issueTrend: <int>[0, 0, 0, 0, 0, 0, 0],
    severityTrend: <int>[0, 0, 0, 0, 0, 0, 0],
  );
}
