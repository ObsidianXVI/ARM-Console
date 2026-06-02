import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/data/auth_gateway.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:arm_console/src/features/overview/data/overview_repository.dart';
import 'package:arm_console/src/features/overview/domain/overview_models.dart';
import 'package:arm_console/src/features/overview/overview_controller.dart';
import 'package:arm_console/src/features/projects/data/project_repository.dart';
import 'package:arm_console/src/features/projects/domain/project_models.dart';
import 'package:arm_console/src/features/projects/project_connection_validator.dart';
import 'package:arm_console/src/features/projects/project_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OverviewController', () {
    test(
      'superuser sessions aggregate all visible projects by default',
      () async {
        final AuthController authController = AuthController(
          authGateway: InMemoryAuthGateway(
            initialIdentity: const AuthIdentity(
              uid: 'developer-1',
              email: 'dev@example.com',
              claims: <String, Object?>{'arm_console_superuser': true},
            ),
            allowInteractiveSignIn: false,
          ),
          accessRepository: const InMemoryAccessRepository(),
        );
        final ProjectController projectController = _buildProjectController(
          authController,
        );
        final OverviewController overviewController = OverviewController(
          projectController: projectController,
          repository: const InMemoryOverviewRepository(),
        );
        addTearDown(authController.dispose);
        addTearDown(projectController.dispose);
        addTearDown(overviewController.dispose);

        await authController.start();
        projectController.start();
        overviewController.start();
        await _settleOverview();

        expect(overviewController.query.scope.isAllProjects, isTrue);
        expect(overviewController.snapshot?.counts.criticalIssues, 6);
        expect(overviewController.snapshot?.counts.openCases, 19);
      },
    );

    test(
      'project-scoped viewer sessions stay locked to the selected project scope',
      () async {
        final AuthController authController = AuthController(
          authGateway: InMemoryAuthGateway(
            initialIdentity: const AuthIdentity(
              uid: 'admin-1',
              email: 'ops@example.com',
              claims: <String, Object?>{},
            ),
            allowInteractiveSignIn: false,
          ),
          accessRepository: const InMemoryAccessRepository(
            projectRolesByEmail: <String, Map<String, ProjectAccessRole>>{
              'ops@example.com': <String, ProjectAccessRole>{
                'core-platform': ProjectAccessRole.viewer,
              },
            },
          ),
        );
        final ProjectController projectController = _buildProjectController(
          authController,
        );
        final OverviewController overviewController = OverviewController(
          projectController: projectController,
          repository: const InMemoryOverviewRepository(),
        );
        addTearDown(authController.dispose);
        addTearDown(projectController.dispose);
        addTearDown(overviewController.dispose);

        await authController.start();
        projectController.start();
        overviewController.start();
        await _settleOverview();

        expect(overviewController.query.scope.isAllProjects, isFalse);
        expect(overviewController.query.scope.projectId, 'core-platform');
        expect(overviewController.snapshot?.counts.criticalIssues, 4);
        expect(
          overviewController.scopeDescription,
          'Project-scoped view (viewer)',
        );
      },
    );

    test(
      'date and severity filters refresh the snapshot deterministically',
      () async {
        final AuthController authController = AuthController(
          authGateway: InMemoryAuthGateway(
            initialIdentity: const AuthIdentity(
              uid: 'developer-2',
              email: 'dev@example.com',
              claims: <String, Object?>{'arm_console_superuser': true},
            ),
            allowInteractiveSignIn: false,
          ),
          accessRepository: const InMemoryAccessRepository(),
        );
        final ProjectController projectController = _buildProjectController(
          authController,
        );
        final OverviewController overviewController = OverviewController(
          projectController: projectController,
          repository: const InMemoryOverviewRepository(),
        );
        addTearDown(authController.dispose);
        addTearDown(projectController.dispose);
        addTearDown(overviewController.dispose);

        await authController.start();
        projectController.start();
        overviewController.start();
        await _settleOverview();

        overviewController.setDateRange(OverviewDateRange.last7Days);
        await _settleOverview();
        expect(overviewController.snapshot?.counts.criticalIssues, 18);

        overviewController.setSeverityFilter(
          OverviewSeverityFilter.criticalOnly,
        );
        await _settleOverview();
        expect(
          overviewController.snapshot?.urgentItems.every(
            (OverviewQueueItem item) =>
                item.severity == OverviewSeverity.critical,
          ),
          isTrue,
        );
      },
    );
  });
}

Future<void> _settleOverview() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

ProjectController _buildProjectController(AuthController authController) {
  return ProjectController(
    authController: authController,
    projectRepository: InMemoryProjectRepository(
      initialProjects: const <ConsoleProject>[
        ConsoleProject(
          id: 'core-platform',
          name: 'Core platform',
          environment: ProjectEnvironment.production,
          firebaseConfig: ProjectFirebaseConfig(
            apiKey: 'api-key',
            appId: 'app-id',
            messagingSenderId: 'sender-id',
            projectId: 'core-platform-prod',
          ),
          developerEmails: <String>[],
          viewerEmails: <String>['ops@example.com'],
          isReadOnlyConsole: true,
          connectionState: ProjectConnectionState.unknown(),
        ),
        ConsoleProject(
          id: 'customer-portal',
          name: 'Customer portal',
          environment: ProjectEnvironment.production,
          firebaseConfig: ProjectFirebaseConfig(
            apiKey: 'api-key',
            appId: 'app-id',
            messagingSenderId: 'sender-id',
            projectId: 'customer-portal-prod',
          ),
          developerEmails: <String>[],
          viewerEmails: <String>['portal-admin@example.com'],
          isReadOnlyConsole: true,
          connectionState: ProjectConnectionState.unknown(),
        ),
      ],
    ),
    connectionValidator: const InMemoryProjectConnectionValidator(),
  );
}
