import 'dart:math' as math;

import 'package:arm_console/src/features/explorer/domain/explorer_models.dart';

abstract interface class ExplorerRepository {
  Future<IssuesResult> loadIssues({
    required IssuesQuery query,
    required Set<String> visibleProjectIds,
  });

  Future<CasesResult> loadCases({
    required CasesQuery query,
    required Set<String> visibleProjectIds,
  });
}

class InMemoryExplorerRepository implements ExplorerRepository {
  const InMemoryExplorerRepository();

  @override
  Future<IssuesResult> loadIssues({
    required IssuesQuery query,
    required Set<String> visibleProjectIds,
  }) async {
    final List<IssueRecord> filtered = _issues
        .where((IssueRecord issue) => visibleProjectIds.contains(issue.projectId))
        .where(
          (IssueRecord issue) =>
              query.projectId == null || issue.projectId == query.projectId,
        )
        .where(
          (IssueRecord issue) =>
              issue.lastSeenMinutesAgo <= query.range.maxAgeMinutes,
        )
        .where(
          (IssueRecord issue) => query.severityFilter.allows(issue.severity),
        )
        .where((IssueRecord issue) => query.status.allows(issue.status))
        .where((IssueRecord issue) => _matchesIssueSearch(issue, query.search))
        .toList();

    filtered.sort((IssueRecord left, IssueRecord right) {
      return switch (query.sort) {
        IssueSort.latestActivity =>
          left.lastSeenMinutesAgo.compareTo(right.lastSeenMinutesAgo),
        IssueSort.severity =>
          right.severity.rank.compareTo(left.severity.rank) != 0
              ? right.severity.rank.compareTo(left.severity.rank)
              : left.lastSeenMinutesAgo.compareTo(right.lastSeenMinutesAgo),
        IssueSort.firstSeen =>
          right.firstSeenMinutesAgo.compareTo(left.firstSeenMinutesAgo),
        IssueSort.caseCount => right.totalCases.compareTo(left.totalCases),
      };
    });

    final IssueRecord? selectedIssue = query.selectedIssue == null
        ? null
        : filtered.cast<IssueRecord?>().firstWhere(
            (IssueRecord? issue) => issue?.fingerprint == query.selectedIssue,
            orElse: () => null,
          );

    return IssuesResult(
      records: _slicePage(filtered, query.page, query.pageSize),
      totalCount: filtered.length,
      currentPage: _clampPage(filtered.length, query.page, query.pageSize),
      totalPages: _pageCount(filtered.length, query.pageSize),
      selectedIssue: selectedIssue,
    );
  }

  @override
  Future<CasesResult> loadCases({
    required CasesQuery query,
    required Set<String> visibleProjectIds,
  }) async {
    final List<CaseRecord> filtered = _cases
        .where((CaseRecord record) => visibleProjectIds.contains(record.projectId))
        .where(
          (CaseRecord record) =>
              query.projectId == null || record.projectId == query.projectId,
        )
        .where(
          (CaseRecord record) =>
              record.reportedMinutesAgo <= query.range.maxAgeMinutes,
        )
        .where(
          (CaseRecord record) => query.severityFilter.allows(record.severity),
        )
        .where(
          (CaseRecord record) =>
              query.issueFingerprint == null ||
              record.issueFingerprint == query.issueFingerprint,
        )
        .where((CaseRecord record) => _matchesCaseSearch(record, query.search))
        .toList();

    filtered.sort((CaseRecord left, CaseRecord right) {
      return switch (query.sort) {
        CaseSort.reportedAt =>
          left.reportedMinutesAgo.compareTo(right.reportedMinutesAgo),
        CaseSort.severity =>
          right.severity.rank.compareTo(left.severity.rank) != 0
              ? right.severity.rank.compareTo(left.severity.rank)
              : left.reportedMinutesAgo.compareTo(right.reportedMinutesAgo),
        CaseSort.caseId => right.caseId.compareTo(left.caseId),
      };
    });

    final CaseRecord? selectedCase = query.selectedCase == null
        ? null
        : filtered.cast<CaseRecord?>().firstWhere(
            (CaseRecord? record) => record?.caseId == query.selectedCase,
            orElse: () => null,
          );

    final IssueRecord? issueFilterIssue = query.issueFingerprint == null
        ? null
        : _issues.cast<IssueRecord?>().firstWhere(
            (IssueRecord? issue) =>
                issue != null &&
                visibleProjectIds.contains(issue.projectId) &&
                issue.fingerprint == query.issueFingerprint,
            orElse: () => null,
          );

    return CasesResult(
      records: _slicePage(filtered, query.page, query.pageSize),
      totalCount: filtered.length,
      currentPage: _clampPage(filtered.length, query.page, query.pageSize),
      totalPages: _pageCount(filtered.length, query.pageSize),
      selectedCase: selectedCase,
      issueFilterIssue: issueFilterIssue,
    );
  }
}

List<T> _slicePage<T>(List<T> values, int page, int pageSize) {
  if (values.isEmpty) {
    return <T>[];
  }
  final int currentPage = _clampPage(values.length, page, pageSize);
  final int start = (currentPage - 1) * pageSize;
  final int end = math.min(start + pageSize, values.length);
  return values.sublist(start, end);
}

int _pageCount(int totalCount, int pageSize) {
  if (totalCount == 0) {
    return 1;
  }
  return (totalCount / pageSize).ceil();
}

int _clampPage(int totalCount, int page, int pageSize) {
  final int totalPages = _pageCount(totalCount, pageSize);
  return page.clamp(1, totalPages);
}

bool _matchesIssueSearch(IssueRecord issue, String search) {
  if (search.isEmpty) {
    return true;
  }
  final String normalized = search.toLowerCase();
  return issue.fingerprint.toLowerCase().contains(normalized) ||
      issue.title.toLowerCase().contains(normalized) ||
      issue.projectLabel.toLowerCase().contains(normalized);
}

bool _matchesCaseSearch(CaseRecord record, String search) {
  if (search.isEmpty) {
    return true;
  }
  final String normalized = search.toLowerCase();
  return record.caseId.toLowerCase().contains(normalized) ||
      record.followUpId.toLowerCase().contains(normalized) ||
      record.issueFingerprint.toLowerCase().contains(normalized) ||
      record.issueTitle.toLowerCase().contains(normalized);
}

const List<IssueRecord> _issues = <IssueRecord>[
  IssueRecord(
    fingerprint: 'saveDraft/network-timeout',
    title: 'Repeated save failures in Core platform',
    projectId: 'core-platform',
    projectLabel: 'Core platform · Production',
    severity: ExplorerSeverity.critical,
    status: IssueLifecycle.open,
    firstSeenMinutesAgo: 3 * 24 * 60,
    lastSeenMinutesAgo: 4,
    totalCases: 11,
    urgencyLabel: 'Immediate',
  ),
  IssueRecord(
    fingerprint: 'auth/session-expired',
    title: 'Session expiry loop in Customer portal',
    projectId: 'customer-portal',
    projectLabel: 'Customer portal · Production',
    severity: ExplorerSeverity.high,
    status: IssueLifecycle.investigating,
    firstSeenMinutesAgo: 2 * 24 * 60,
    lastSeenMinutesAgo: 14,
    totalCases: 8,
    urgencyLabel: 'Elevated',
  ),
  IssueRecord(
    fingerprint: 'checkout/missing-snapshot',
    title: 'Snapshot recovery gap in Checkout',
    projectId: 'core-platform',
    projectLabel: 'Core platform · Production',
    severity: ExplorerSeverity.high,
    status: IssueLifecycle.open,
    firstSeenMinutesAgo: 18 * 60,
    lastSeenMinutesAgo: 39,
    totalCases: 4,
    urgencyLabel: 'Elevated',
  ),
  IssueRecord(
    fingerprint: 'profile/invalid-country',
    title: 'Profile form rejects a valid country payload',
    projectId: 'customer-portal',
    projectLabel: 'Customer portal · Production',
    severity: ExplorerSeverity.medium,
    status: IssueLifecycle.monitoring,
    firstSeenMinutesAgo: 6 * 24 * 60,
    lastSeenMinutesAgo: 5 * 60,
    totalCases: 3,
    urgencyLabel: 'Watching',
  ),
  IssueRecord(
    fingerprint: 'sandbox/replay-desync',
    title: 'Replay desync in QA sandbox validation runs',
    projectId: 'qa-sandbox',
    projectLabel: 'QA sandbox · Staging',
    severity: ExplorerSeverity.medium,
    status: IssueLifecycle.monitoring,
    firstSeenMinutesAgo: 8 * 24 * 60,
    lastSeenMinutesAgo: 9 * 60,
    totalCases: 2,
    urgencyLabel: 'Watching',
  ),
  IssueRecord(
    fingerprint: 'billing/export-timeout',
    title: 'Billing export times out before CSV generation',
    projectId: 'customer-portal',
    projectLabel: 'Customer portal · Production',
    severity: ExplorerSeverity.high,
    status: IssueLifecycle.investigating,
    firstSeenMinutesAgo: 26 * 60,
    lastSeenMinutesAgo: 2 * 60,
    totalCases: 5,
    urgencyLabel: 'Elevated',
  ),
];

const List<CaseRecord> _cases = <CaseRecord>[
  CaseRecord(
    caseId: 'ARM-2026-00412',
    issueFingerprint: 'saveDraft/network-timeout',
    issueTitle: 'Repeated save failures in Core platform',
    projectId: 'core-platform',
    projectLabel: 'Core platform · Production',
    severity: ExplorerSeverity.critical,
    reportedMinutesAgo: 2,
    status: CaseTriageStatus.newCase,
    followUpId: 'SUP-2218',
    evidenceCount: 5,
  ),
  CaseRecord(
    caseId: 'ARM-2026-00411',
    issueFingerprint: 'saveDraft/network-timeout',
    issueTitle: 'Repeated save failures in Core platform',
    projectId: 'core-platform',
    projectLabel: 'Core platform · Production',
    severity: ExplorerSeverity.critical,
    reportedMinutesAgo: 7,
    status: CaseTriageStatus.triaging,
    followUpId: 'SUP-2217',
    evidenceCount: 4,
  ),
  CaseRecord(
    caseId: 'ARM-2026-00410',
    issueFingerprint: 'auth/session-expired',
    issueTitle: 'Session expiry loop in Customer portal',
    projectId: 'customer-portal',
    projectLabel: 'Customer portal · Production',
    severity: ExplorerSeverity.high,
    reportedMinutesAgo: 21,
    status: CaseTriageStatus.triaging,
    followUpId: 'SUP-2216',
    evidenceCount: 3,
  ),
  CaseRecord(
    caseId: 'ARM-2026-00409',
    issueFingerprint: 'checkout/missing-snapshot',
    issueTitle: 'Snapshot recovery gap in Checkout',
    projectId: 'core-platform',
    projectLabel: 'Core platform · Production',
    severity: ExplorerSeverity.high,
    reportedMinutesAgo: 54,
    status: CaseTriageStatus.awaitingFollowUp,
    followUpId: 'SUP-2215',
    evidenceCount: 7,
  ),
  CaseRecord(
    caseId: 'ARM-2026-00408',
    issueFingerprint: 'billing/export-timeout',
    issueTitle: 'Billing export times out before CSV generation',
    projectId: 'customer-portal',
    projectLabel: 'Customer portal · Production',
    severity: ExplorerSeverity.high,
    reportedMinutesAgo: 79,
    status: CaseTriageStatus.triaging,
    followUpId: 'SUP-2214',
    evidenceCount: 2,
  ),
  CaseRecord(
    caseId: 'ARM-2026-00407',
    issueFingerprint: 'auth/session-expired',
    issueTitle: 'Session expiry loop in Customer portal',
    projectId: 'customer-portal',
    projectLabel: 'Customer portal · Production',
    severity: ExplorerSeverity.high,
    reportedMinutesAgo: 3 * 60,
    status: CaseTriageStatus.awaitingFollowUp,
    followUpId: 'SUP-2213',
    evidenceCount: 4,
  ),
  CaseRecord(
    caseId: 'ARM-2026-00406',
    issueFingerprint: 'profile/invalid-country',
    issueTitle: 'Profile form rejects a valid country payload',
    projectId: 'customer-portal',
    projectLabel: 'Customer portal · Production',
    severity: ExplorerSeverity.medium,
    reportedMinutesAgo: 6 * 60,
    status: CaseTriageStatus.stale,
    followUpId: 'SUP-2212',
    evidenceCount: 2,
  ),
  CaseRecord(
    caseId: 'ARM-2026-00405',
    issueFingerprint: 'sandbox/replay-desync',
    issueTitle: 'Replay desync in QA sandbox validation runs',
    projectId: 'qa-sandbox',
    projectLabel: 'QA sandbox · Staging',
    severity: ExplorerSeverity.medium,
    reportedMinutesAgo: 13 * 60,
    status: CaseTriageStatus.stale,
    followUpId: 'SUP-2211',
    evidenceCount: 1,
  ),
  CaseRecord(
    caseId: 'ARM-2026-00404',
    issueFingerprint: 'billing/export-timeout',
    issueTitle: 'Billing export times out before CSV generation',
    projectId: 'customer-portal',
    projectLabel: 'Customer portal · Production',
    severity: ExplorerSeverity.high,
    reportedMinutesAgo: 26 * 60,
    status: CaseTriageStatus.awaitingFollowUp,
    followUpId: 'SUP-2210',
    evidenceCount: 3,
  ),
];
