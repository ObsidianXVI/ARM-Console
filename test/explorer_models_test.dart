import 'package:arm_console/src/features/explorer/domain/explorer_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('IssuesQuery', () {
    test('restores route state from query parameters', () {
      final IssuesQuery query = IssuesQuery.fromUri(
        Uri.parse(
          '/issues?project=customer-portal&severity=critical&range=24h&status=open&sort=caseCount&page=2&q=session&issueId=issue-auth-session-expired',
        ),
      );

      expect(query.projectId, 'customer-portal');
      expect(query.severityFilter, ExplorerSeverityFilter.criticalOnly);
      expect(query.range, ExplorerDateRange.last24Hours);
      expect(query.status, IssueStatusFilter.open);
      expect(query.sort, IssueSort.caseCount);
      expect(query.page, 2);
      expect(query.search, 'session');
      expect(query.selectedIssueId, 'issue-auth-session-expired');
    });

    test('omits default values when encoding a location', () {
      const IssuesQuery query = IssuesQuery();

      expect(query.toLocation(), '/issues');
    });
  });

  group('CasesQuery', () {
    test('falls back to defaults when query parameters are invalid', () {
      final CasesQuery query = CasesQuery.fromUri(
        Uri.parse('/cases?severity=unknown&range=nope&sort=broken&page=-3'),
      );

      expect(query.severityFilter, ExplorerSeverityFilter.all);
      expect(query.range, ExplorerDateRange.last7Days);
      expect(query.sort, CaseSort.reportedAt);
      expect(query.page, 1);
      expect(query.toLocation(), '/cases');
    });
  });
}
