import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/data/auth_gateway.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:arm_console/src/features/overview/data/overview_repository.dart';
import 'package:arm_console/src/features/overview/overview_page.dart';
import 'package:arm_console/src/features/projects/data/project_repository.dart';
import 'package:arm_console/src/features/projects/domain/project_models.dart';
import 'package:arm_console/src/features/projects/project_connection_validator.dart';
import 'package:arm_console/src/features/projects/project_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OverviewDashboardPage', () {
    testWidgets(
      'superuser view shows cross-project summary and urgent queues',
      (WidgetTester tester) async {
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
        addTearDown(authController.dispose);
        addTearDown(projectController.dispose);

        await authController.start();
        projectController.start();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: OverviewDashboardPage(
                projectController: projectController,
                repository: const InMemoryOverviewRepository(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cross-project view (superuser)'), findsOneWidget);
        expect(find.text('Critical issues'), findsOneWidget);
        expect(
          find.text('Repeated save failures in Core platform'),
          findsOneWidget,
        );
        expect(
          find.text('Session expiry loop in Customer portal'),
          findsOneWidget,
        );
      },
    );

    testWidgets('viewer view stays project-scoped', (
      WidgetTester tester,
    ) async {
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
      addTearDown(authController.dispose);
      addTearDown(projectController.dispose);

      await authController.start();
      projectController.start();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OverviewDashboardPage(
              projectController: projectController,
              repository: const InMemoryOverviewRepository(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Project-scoped view (viewer)'), findsOneWidget);
      expect(find.text('Core platform · Production'), findsOneWidget);
      expect(find.text('Session expiry loop in Customer portal'), findsNothing);
    });
  });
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
