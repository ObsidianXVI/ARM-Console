import 'package:arm_console/src/features/explorer/domain/explorer_models.dart';
import 'package:arm_console/src/features/reports/data/reports_repository.dart';
import 'package:arm_console/src/features/reports/domain/reports_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const InMemoryReportsRepository repository = InMemoryReportsRepository();

  group('InMemoryReportsRepository', () {
    test('aggregates cross-project hotspots and repeat offenders', () async {
      final ReportsSnapshot snapshot = await repository.load(
        query: const ReportsQuery(),
        activeProjects: const <ReportProjectReference>[
          ReportProjectReference(
            id: 'core-platform',
            name: 'Core platform',
            environmentLabel: 'Production',
          ),
          ReportProjectReference(
            id: 'customer-portal',
            name: 'Customer portal',
            environmentLabel: 'Production',
          ),
        ],
      );

      expect(snapshot.crossProjectComparisonAvailable, isTrue);
      expect(snapshot.hotspots.first.projectId, 'core-platform');
      expect(
        snapshot.repeatOffenders.map((ReportRepeatOffender item) => item.fingerprint),
        contains('saveDraft/network-timeout'),
      );
    });

    test('respects severity filtering for buckets and offenders', () async {
      final ReportsSnapshot snapshot = await repository.load(
        query: const ReportsQuery(
          severityFilter: ExplorerSeverityFilter.mediumOnly,
        ),
        activeProjects: const <ReportProjectReference>[
          ReportProjectReference(
            id: 'core-platform',
            name: 'Core platform',
            environmentLabel: 'Production',
          ),
          ReportProjectReference(
            id: 'qa-sandbox',
            name: 'QA sandbox',
            environmentLabel: 'Staging',
          ),
        ],
      );

      expect(snapshot.severityDistribution, hasLength(1));
      expect(snapshot.severityDistribution.first.label, 'Medium');
      expect(
        snapshot.repeatOffenders.every(
          (ReportRepeatOffender offender) =>
              offender.severity == ExplorerSeverity.medium,
        ),
        isTrue,
      );
    });
  });
}
