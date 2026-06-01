import 'dart:math' as math;

import 'package:arm_console/src/features/cases/case_detail_models.dart';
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

  Future<CaseDetailRecord?> loadCaseDetail({
    required String caseId,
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

    final IssueRecord? selectedIssue = query.selectedIssueId == null
        ? null
        : filtered.cast<IssueRecord?>().firstWhere(
            (IssueRecord? issue) => issue?.issueId == query.selectedIssueId,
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
              query.issueId == null || record.issueId == query.issueId,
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

    final IssueRecord? issueFilterIssue = query.issueId == null
        ? null
        : _issues.cast<IssueRecord?>().firstWhere(
            (IssueRecord? issue) =>
                issue != null &&
                visibleProjectIds.contains(issue.projectId) &&
                issue.issueId == query.issueId,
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

  @override
  Future<CaseDetailRecord?> loadCaseDetail({
    required String caseId,
    required Set<String> visibleProjectIds,
  }) async {
    final CaseRecord? caseRecord = _cases.cast<CaseRecord?>().firstWhere(
      (CaseRecord? record) =>
          record != null &&
          visibleProjectIds.contains(record.projectId) &&
          record.caseId == caseId,
      orElse: () => null,
    );
    if (caseRecord == null) {
      return null;
    }

    final IssueRecord issueRecord = _issues.firstWhere(
      (IssueRecord issue) => issue.issueId == caseRecord.issueId,
    );
    final _CaseDetailSeed? seed = _caseDetails[caseId];
    if (seed == null) {
      return _fallbackCaseDetail(caseRecord, issueRecord);
    }

    return CaseDetailRecord(
      caseRecord: caseRecord,
      issueRecord: issueRecord,
      environmentLabel: seed.environmentLabel,
      detectedLabel: seed.detectedLabel,
      lastUpdatedLabel: seed.lastUpdatedLabel,
      customerImpact: seed.customerImpact,
      narrative: seed.narrative,
      traceSummary: seed.traceSummary,
      traceBody: seed.traceBody,
      consoleLogs: seed.consoleLogs,
      contextFields: seed.contextFields,
      snapshotTitle: seed.snapshotTitle,
      snapshotJson: seed.snapshotJson,
      recoveryHints: seed.recoveryHints,
      evidenceAssets: seed.evidenceAssets,
      missingEvidenceNotes: seed.missingEvidenceNotes,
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
    issueId: 'issue-save-draft-timeout',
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
    issueId: 'issue-auth-session-expired',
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
    issueId: 'issue-checkout-missing-snapshot',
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
    issueId: 'issue-profile-invalid-country',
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
    issueId: 'issue-sandbox-replay-desync',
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
    issueId: 'issue-billing-export-timeout',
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
    issueId: 'issue-save-draft-timeout',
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
    issueId: 'issue-save-draft-timeout',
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
    issueId: 'issue-auth-session-expired',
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
    issueId: 'issue-checkout-missing-snapshot',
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
    issueId: 'issue-billing-export-timeout',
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
    issueId: 'issue-auth-session-expired',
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
    issueId: 'issue-profile-invalid-country',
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
    issueId: 'issue-sandbox-replay-desync',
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
    issueId: 'issue-billing-export-timeout',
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

class _CaseDetailSeed {
  const _CaseDetailSeed({
    required this.environmentLabel,
    required this.detectedLabel,
    required this.lastUpdatedLabel,
    required this.customerImpact,
    required this.narrative,
    required this.traceSummary,
    required this.traceBody,
    required this.consoleLogs,
    required this.contextFields,
    required this.snapshotTitle,
    required this.snapshotJson,
    required this.recoveryHints,
    required this.evidenceAssets,
    required this.missingEvidenceNotes,
  });

  final String environmentLabel;
  final String detectedLabel;
  final String lastUpdatedLabel;
  final String customerImpact;
  final List<CaseNarrativeStep> narrative;
  final String traceSummary;
  final String traceBody;
  final List<CaseLogEntry> consoleLogs;
  final List<CaseContextField> contextFields;
  final String snapshotTitle;
  final String snapshotJson;
  final List<String> recoveryHints;
  final List<CaseEvidenceAsset> evidenceAssets;
  final List<String> missingEvidenceNotes;
}

const Map<String, _CaseDetailSeed> _caseDetails = <String, _CaseDetailSeed>{
  'ARM-2026-00412': _CaseDetailSeed(
    environmentLabel: 'Production',
    detectedLabel: 'Detected 2 min ago',
    lastUpdatedLabel: 'Last updated 1 min ago',
    customerImpact:
        'Save attempts are timing out before the draft mutation completes, blocking checkout-side recovery for active sessions.',
    narrative: <CaseNarrativeStep>[
      CaseNarrativeStep(
        label: '08:42',
        title: 'First timeout reported',
        description:
            'The client retried three times before surfacing the ARM case and capturing browser plus API evidence.',
      ),
      CaseNarrativeStep(
        label: '08:43',
        title: 'Recovery snapshot captured',
        description:
            'The console recorded the unsaved draft payload and user session metadata to preserve a recovery path.',
      ),
      CaseNarrativeStep(
        label: '08:44',
        title: 'Repeated cluster matched',
        description:
            'The case linked into the existing saveDraft issue after the request signature matched the current critical fingerprint.',
      ),
    ],
    traceSummary: 'DioException timeout while awaiting draft persistence.',
    traceBody:
        'DioException [connection timeout]: The request connection took longer than 5000ms.\n'
        '#0      DraftRepository.saveDraft (package:customer_portal/src/data/draft_repository.dart:91)\n'
        '#1      CheckoutController.persistDraft (package:customer_portal/src/features/checkout/checkout_controller.dart:144)\n'
        '#2      CheckoutController._flushAutosaveQueue (package:customer_portal/src/features/checkout/checkout_controller.dart:209)\n'
        '#3      _RootZone.runUnaryGuarded (dart:async/zone.dart:1778)\n',
    consoleLogs: <CaseLogEntry>[
      CaseLogEntry(
        timeLabel: '08:42:13',
        level: CaseLogLevel.error,
        message: 'POST /drafts/save timed out after 5000ms',
      ),
      CaseLogEntry(
        timeLabel: '08:42:13',
        level: CaseLogLevel.warning,
        message: 'Autosave queue retained 1 pending draft for recovery',
      ),
      CaseLogEntry(
        timeLabel: '08:42:14',
        level: CaseLogLevel.info,
        message: 'ARM evidence upload completed with screenshot and snapshot payload',
      ),
    ],
    contextFields: <CaseContextField>[
      CaseContextField(label: 'User', value: 'customer-1024'),
      CaseContextField(label: 'Checkout step', value: 'Shipping method'),
      CaseContextField(label: 'Browser', value: 'Chrome 137 on macOS'),
      CaseContextField(label: 'Release', value: 'customer-portal@2026.06.01+14'),
      CaseContextField(label: 'Region', value: 'asia-southeast1'),
    ],
    snapshotTitle: 'Recovered draft snapshot',
    snapshotJson:
        '{\n'
        '  "draftId": "draft-88412",\n'
        '  "cartId": "cart-4881",\n'
        '  "step": "shipping_method",\n'
        '  "lineItems": 3,\n'
        '  "retryable": true,\n'
        '  "network": {\n'
        '    "attempt": 4,\n'
        '    "timeoutMs": 5000,\n'
        '    "endpoint": "/drafts/save"\n'
        '  }\n'
        '}',
    recoveryHints: <String>[
      'Replay the saved draft payload before asking support to rebuild the cart manually.',
      'Check the draft persistence service in asia-southeast1 for elevated connection timeout rates.',
      'Do not clear the user session until the follow-up confirms the draft was restored.',
    ],
    evidenceAssets: <CaseEvidenceAsset>[
      CaseEvidenceAsset(
        id: 'asset-checkout-screenshot',
        label: 'Checkout screenshot',
        caption: 'Customer was stuck on the shipping method step after the autosave toast disappeared.',
        type: CaseAssetType.screenshot,
        status: CaseAssetStatus.available,
        capturedLabel: 'Captured 08:42',
        sourceLabel: 'Chrome web capture',
      ),
      CaseEvidenceAsset(
        id: 'asset-network-har',
        label: 'Request evidence bundle',
        caption: 'Sanitized request/response metadata for the timed-out draft mutation.',
        type: CaseAssetType.attachment,
        status: CaseAssetStatus.available,
        capturedLabel: 'Captured 08:42',
        sourceLabel: 'ARM collector',
      ),
    ],
    missingEvidenceNotes: <String>[],
  ),
  'ARM-2026-00409': _CaseDetailSeed(
    environmentLabel: 'Production',
    detectedLabel: 'Detected 54 min ago',
    lastUpdatedLabel: 'Last updated 29 min ago',
    customerImpact:
        'The recovery snapshot was partially written, leaving support without a complete payload for replay.',
    narrative: <CaseNarrativeStep>[
      CaseNarrativeStep(
        label: '07:51',
        title: 'Snapshot capture started',
        description:
            'The checkout recovery job attempted to persist a snapshot after the payment retry failed.',
      ),
      CaseNarrativeStep(
        label: '07:52',
        title: 'Storage write interrupted',
        description:
            'The case retained trace metadata but the screenshot object expired before ARM could confirm upload.',
      ),
      CaseNarrativeStep(
        label: '08:16',
        title: 'Support follow-up requested',
        description:
            'A manual replay is still possible, but only with the partial recovery fields preserved in ARM.',
      ),
    ],
    traceSummary: 'Recovery snapshot write aborted while finalizing object metadata.',
    traceBody:
        'StateError: Snapshot metadata missing storage generation.\n'
        '#0      RecoverySnapshotWriter.finalize (package:core_platform/src/recovery/snapshot_writer.dart:133)\n'
        '#1      CheckoutRecoveryService.capture (package:core_platform/src/recovery/checkout_recovery_service.dart:74)\n'
        '#2      _RootZone.runUnaryGuarded (dart:async/zone.dart:1778)\n',
    consoleLogs: <CaseLogEntry>[
      CaseLogEntry(
        timeLabel: '07:52:08',
        level: CaseLogLevel.warning,
        message: 'Screenshot asset upload expired before metadata finalize',
      ),
      CaseLogEntry(
        timeLabel: '07:52:08',
        level: CaseLogLevel.error,
        message: 'Snapshot finalize aborted: missing storage generation',
      ),
    ],
    contextFields: <CaseContextField>[
      CaseContextField(label: 'Project', value: 'Core platform'),
      CaseContextField(label: 'Recovery mode', value: 'Payment retry'),
      CaseContextField(label: 'Region', value: 'us-central1'),
      CaseContextField(label: 'Release', value: 'core-platform@2026.06.01+11'),
    ],
    snapshotTitle: 'Partial recovery snapshot',
    snapshotJson:
        '{\n'
        '  "snapshotId": "snap-55219",\n'
        '  "status": "partial",\n'
        '  "missing": ["screenshot", "storageGeneration"],\n'
        '  "recovery": {\n'
        '    "customerId": "customer-771",\n'
        '    "cartId": "cart-9821"\n'
        '  }\n'
        '}',
    recoveryHints: <String>[
      'Use the partial recovery object to locate the affected cart before retrying screenshot capture.',
      'Check Cloud Storage object lifecycle settings for early expiration on recovery captures.',
    ],
    evidenceAssets: <CaseEvidenceAsset>[
      CaseEvidenceAsset(
        id: 'asset-partial-snapshot',
        label: 'Snapshot payload',
        caption: 'The snapshot JSON is intact even though the screenshot upload expired.',
        type: CaseAssetType.snapshot,
        status: CaseAssetStatus.available,
        capturedLabel: 'Captured 07:52',
        sourceLabel: 'Checkout recovery',
      ),
      CaseEvidenceAsset(
        id: 'asset-expired-screenshot',
        label: 'Checkout screenshot',
        caption: 'The storage object expired before the console could reopen it.',
        type: CaseAssetType.screenshot,
        status: CaseAssetStatus.expired,
        capturedLabel: 'Expired after 15 min',
        sourceLabel: 'Cloud Storage',
      ),
    ],
    missingEvidenceNotes: <String>[
      'The primary screenshot evidence expired before ARM could confirm the upload.',
      'Only partial snapshot metadata is available for replay.',
    ],
  ),
};

CaseDetailRecord _fallbackCaseDetail(
  CaseRecord caseRecord,
  IssueRecord issueRecord,
) {
  return CaseDetailRecord(
    caseRecord: caseRecord,
    issueRecord: issueRecord,
    environmentLabel: caseRecord.projectLabel,
    detectedLabel: 'Detected ${caseRecord.reportedLabel}',
    lastUpdatedLabel: 'Last updated ${caseRecord.reportedLabel}',
    customerImpact:
        'Detailed evidence has not been hydrated for this seeded case yet, but the case remains visible for routing and read-only validation.',
    narrative: <CaseNarrativeStep>[
      CaseNarrativeStep(
        label: 'Pending',
        title: 'Detail payload unavailable',
        description:
            'The case metadata loaded successfully, but the full detail bundle has not been generated in the seeded repository.',
      ),
    ],
    traceSummary: 'No detailed trace was captured for this seeded case.',
    traceBody: 'No stack trace available.',
    consoleLogs: const <CaseLogEntry>[],
    contextFields: <CaseContextField>[
      CaseContextField(label: 'Issue', value: issueRecord.fingerprint),
      CaseContextField(label: 'Follow-up ID', value: caseRecord.followUpId),
    ],
    snapshotTitle: 'No snapshot captured',
    snapshotJson: '{\n  "status": "unavailable"\n}',
    recoveryHints: const <String>[
      'Use the linked issue and follow-up ID to continue investigation until the full evidence bundle is available.',
    ],
    evidenceAssets: const <CaseEvidenceAsset>[],
    missingEvidenceNotes: const <String>[
      'No seeded screenshot or attachment assets are available for this case.',
    ],
  );
}
