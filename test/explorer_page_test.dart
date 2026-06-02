import 'dart:ui';

import 'package:arm_console/src/app/arm_console_app.dart';
import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/data/auth_gateway.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:arm_console/src/features/projects/data/project_repository.dart';
import 'package:arm_console/src/features/projects/domain/project_models.dart';
import 'package:arm_console/src/features/projects/project_connection_validator.dart';
import 'package:arm_console/src/features/projects/project_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Explorer routes', () {
    testWidgets('issues route restores selected issue from URL state', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final AuthController authController = _developerAuthController();
      final ProjectController projectController = _buildProjectController(
        authController,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: authController,
          projectController: projectController,
          initialLocation:
              '/issues?severity=critical&status=open&q=saveDraft%2Fnetwork-timeout&issueId=issue-save-draft-timeout',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Selected issue'), findsOneWidget);
      expect(find.text('saveDraft/network-timeout'), findsWidgets);
      expect(find.text('Session expiry loop in Customer portal'), findsNothing);
    });

    testWidgets('severity filtering updates the issues table', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final AuthController authController = _developerAuthController();
      final ProjectController projectController = _buildProjectController(
        authController,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: authController,
          projectController: projectController,
          initialLocation: '/issues',
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Severity').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Critical only').last);
      await tester.pumpAndSettle();

      expect(
        find.text('Repeated save failures in Core platform'),
        findsOneWidget,
      );
      expect(find.text('Session expiry loop in Customer portal'), findsNothing);
      expect(find.text('Critical only'), findsOneWidget);
    });

    testWidgets('issue rows navigate into filtered cases', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final AuthController authController = _developerAuthController();
      final ProjectController projectController = _buildProjectController(
        authController,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: authController,
          projectController: projectController,
          initialLocation: '/issues',
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('View cases').first);
      await tester.tap(find.text('View cases').first);
      await tester.pumpAndSettle();

      expect(find.text('Filtered to issue'), findsOneWidget);
      expect(find.text('saveDraft/network-timeout'), findsWidgets);
      expect(find.text('ARM-2026-00412'), findsOneWidget);
    });

    testWidgets('case rows link back to the parent issue', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final AuthController authController = _developerAuthController();
      final ProjectController projectController = _buildProjectController(
        authController,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: authController,
          projectController: projectController,
          initialLocation: '/cases?issueId=issue-auth-session-expired',
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Open parent issue').first);
      await tester.tap(find.text('Open parent issue').first);
      await tester.pumpAndSettle();

      expect(find.text('Selected issue'), findsOneWidget);
      expect(find.text('auth/session-expired'), findsWidgets);
    });

    testWidgets('viewer deep links cannot escape the assigned project scope', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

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

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: authController,
          projectController: projectController,
          initialLocation: '/issues?project=customer-portal',
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Requested issue scope is not available'),
        findsOneWidget,
      );
    });

    testWidgets('cases table remains usable on narrow layouts', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(430, 900));

      final AuthController authController = _developerAuthController();
      final ProjectController projectController = _buildProjectController(
        authController,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: authController,
          projectController: projectController,
          initialLocation: '/cases?issueId=issue-save-draft-timeout',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Recent cases'), findsOneWidget);
      expect(find.text('Filtered to issue'), findsOneWidget);
    });
  });
}

AuthController _developerAuthController() {
  return AuthController(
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
        ConsoleProject(
          id: 'qa-sandbox',
          name: 'QA sandbox',
          environment: ProjectEnvironment.staging,
          firebaseConfig: ProjectFirebaseConfig(
            apiKey: 'api-key',
            appId: 'app-id',
            messagingSenderId: 'sender-id',
            projectId: 'qa-sandbox',
          ),
          developerEmails: <String>[],
          viewerEmails: <String>['qa@example.com'],
          isReadOnlyConsole: true,
          connectionState: ProjectConnectionState.unknown(),
        ),
      ],
    ),
    connectionValidator: const InMemoryProjectConnectionValidator(),
  );
}

Future<void> _setSurfaceSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
