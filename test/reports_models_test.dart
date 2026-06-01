import 'package:arm_console/src/features/explorer/domain/explorer_models.dart';
import 'package:arm_console/src/features/reports/domain/reports_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ReportsQuery', () {
    test('restores route state from query parameters', () {
      final ReportsQuery query = ReportsQuery.fromUri(
        Uri.parse(
          '/reports?project=core-platform&range=30d&severity=critical-high&environment=prod',
        ),
      );

      expect(query.projectId, 'core-platform');
      expect(query.range, ExplorerDateRange.last30Days);
      expect(query.severityFilter, ExplorerSeverityFilter.criticalAndHigh);
      expect(query.environmentFilter, ReportEnvironmentFilter.production);
    });

    test('omits defaults when encoding a location', () {
      expect(const ReportsQuery().toLocation(), '/reports');
      expect(
        const ReportsQuery(
          range: ExplorerDateRange.last24Hours,
          severityFilter: ExplorerSeverityFilter.criticalOnly,
        ).toLocation(),
        '/reports?range=24h&severity=critical',
      );
    });
  });
}
