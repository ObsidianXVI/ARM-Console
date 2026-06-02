import 'package:arm_console/src/features/arm_data/data/arm_telemetry_gateway.dart';
import 'package:arm_console/src/features/explorer/data/explorer_repository.dart';
import 'package:arm_console/src/features/explorer/domain/explorer_models.dart';
import 'package:arm_console/src/features/projects/domain/project_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdaptiveExplorerRepository', () {
    final ConsoleProject remoteProject = ConsoleProject(
      id: 'zeaus-marketing',
      name: 'Zeaus Marketing',
      environment: ProjectEnvironment.production,
      firebaseConfig: const ProjectFirebaseConfig(
        apiKey: 'AIza-test-key',
        appId: '1:123:web:abc',
        messagingSenderId: '123',
        projectId: 'zeaus-co',
      ),
      developerEmails: const <String>[],
      viewerEmails: const <String>[],
      isReadOnlyConsole: true,
      connectionState: ProjectConnectionState.unknown(),
    );

    test('maps remote issues and cases into explorer records', () async {
      final AdaptiveExplorerRepository repository = AdaptiveExplorerRepository(
        gateway: _FakeTelemetryGateway(),
      );

      final IssuesResult issues = await repository.loadIssues(
        query: const IssuesQuery(selectedIssueId: 'issue_abc123'),
        visibleProjects: <ConsoleProject>[remoteProject],
      );
      final CasesResult cases = await repository.loadCases(
        query: const CasesQuery(issueId: 'issue_abc123'),
        visibleProjects: <ConsoleProject>[remoteProject],
      );

      expect(issues.records, hasLength(1));
      expect(issues.selectedIssue?.fingerprint, 'checkout/submit-order');
      expect(issues.selectedIssue?.severity, ExplorerSeverity.critical);
      expect(
        issues.selectedIssue?.projectLabel,
        'Zeaus Marketing · Production',
      );
      expect(cases.records, hasLength(1));
      expect(cases.records.single.followUpId, 'session-42');
      expect(cases.records.single.status, CaseTriageStatus.awaitingFollowUp);
    });

    test('maps remote case detail into the routed workspace shape', () async {
      final AdaptiveExplorerRepository repository = AdaptiveExplorerRepository(
        gateway: _FakeTelemetryGateway(),
      );

      final detail = await repository.loadCaseDetail(
        caseId: 'ARM-20260601-ABCDEF12',
        visibleProjects: <ConsoleProject>[remoteProject],
      );

      expect(detail, isNotNull);
      expect(detail!.environmentLabel, 'Production');
      expect(detail.caseRecord.caseId, 'ARM-20260601-ABCDEF12');
      expect(detail.caseRecord.followUpId, 'session-42');
      expect(detail.issueRecord.issueId, 'issue_abc123');
      expect(detail.evidenceAssets, isNotEmpty);
      expect(
        detail.contextFields.any((field) => field.label == 'route'),
        isTrue,
      );
    });
  });
}

class _FakeTelemetryGateway implements ArmTelemetryGateway {
  @override
  Future<ArmCaseDetailBundle?> loadCaseDetail({
    required List<ArmMonitoredProject> projects,
    required String caseId,
  }) async {
    if (projects.isEmpty || caseId != 'ARM-20260601-ABCDEF12') {
      return null;
    }
    final ArmMonitoredProject project = projects.single;
    return ArmCaseDetailBundle(
      project: project,
      issue: _issue,
      caseDocument: _caseDocument,
    );
  }

  @override
  Future<List<ArmProjectTelemetry>> loadProjectTelemetry({
    required List<ArmMonitoredProject> projects,
    required DateTime issueSince,
    required DateTime caseSince,
  }) async {
    return projects
        .map(
          (ArmMonitoredProject project) => ArmProjectTelemetry(
            project: project,
            issues: <ArmIssueDocument>[_issue],
            cases: <ArmCaseDocument>[_caseDocument],
          ),
        )
        .toList();
  }

  @override
  Future<List<ArmProjectAccessResult>> probeProjectAccess({
    required List<ArmMonitoredProject> projects,
  }) async {
    return projects
        .map(
          (ArmMonitoredProject project) =>
              ArmProjectAccessResult(project: project, canReadTelemetry: true),
        )
        .toList();
  }
}

final ArmIssueDocument _issue = ArmIssueDocument(
  issueId: 'issue_abc123',
  severity: 'serious',
  category: 'checkout',
  feature: 'checkout',
  operation: 'submit-order',
  firstSeenAt: DateTime.now().subtract(const Duration(hours: 6)),
  lastSeenAt: DateTime.now().subtract(const Duration(minutes: 20)),
  caseCount: 4,
  firstCaseId: 'ARM-20260601-ABCDEF12',
  lastCaseId: 'ARM-20260601-ABCDEF12',
);

final ArmCaseDocument _caseDocument = ArmCaseDocument(
  caseId: 'ARM-20260601-ABCDEF12',
  issueId: 'issue_abc123',
  fingerprint: 'checkout/submit-order',
  severity: 'serious',
  category: 'checkout',
  feature: 'checkout',
  operation: 'submit-order',
  message: 'Checkout submission failed after the final confirmation step.',
  errorType: 'StateError',
  stackTrace: 'StateError: invalid state\n#0 submitOrder',
  sessionId: 'session-42',
  handled: true,
  context: <String, Object?>{
    'environment': 'production',
    'route': '/checkout/review',
  },
  tags: <String, Object?>{'region': 'sg'},
  breadcrumbs: <Map<String, Object?>>[
    <String, Object?>{
      'message': 'Checkout review opened',
      'level': 'info',
      'timestamp': '2026-06-01T01:00:00.000Z',
    },
  ],
  recoverySnapshot: <String, Object?>{'cartId': 'cart-1'},
  screenshot: <String, Object?>{
    'path': 'arm/cases/issue_abc123/ARM-20260601-ABCDEF12/screenshot.png',
    'contentType': 'image/png',
  },
  createdAt: DateTime.now().subtract(const Duration(hours: 2)),
);
