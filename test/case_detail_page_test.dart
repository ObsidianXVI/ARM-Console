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
  group('CaseDetailPage', () {
    testWidgets('renders the direct case detail route with evidence panes', (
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
          initialLocation: '/cases/ARM-2026-00412',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ARM-2026-00412'), findsWidgets);
      expect(find.text('Incident narrative'), findsOneWidget);
      expect(find.text('Telemetry and traces'), findsOneWidget);
      expect(find.text('Snapshot inspector'), findsOneWidget);
      expect(find.text('Case evidence'), findsOneWidget);
      expect(find.text('Checkout screenshot'), findsOneWidget);

      await tester.ensureVisible(find.text('Checkout screenshot').first);
      await tester.tap(find.text('Checkout screenshot').first);
      await tester.pumpAndSettle();

      expect(find.text('Close'), findsOneWidget);
    });

    testWidgets('navigates from the cases table into the case detail route', (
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
          initialLocation: '/cases?issueId=issue-save-draft-timeout',
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('ARM-2026-00412').first);
      await tester.tap(find.text('ARM-2026-00412').first);
      await tester.pumpAndSettle();

      expect(find.text('Back to cases'), findsOneWidget);
      expect(find.text('Recovery hints'), findsOneWidget);
    });

    testWidgets('shows missing evidence gracefully when assets are expired', (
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
          initialLocation: '/cases/ARM-2026-00409',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Some evidence is unavailable'), findsOneWidget);
      expect(
        find.textContaining(
          'The primary screenshot evidence expired before ARM could confirm the upload.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Expired after 15 min'), findsOneWidget);
    });

    testWidgets('remains usable on narrow layouts', (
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
          initialLocation: '/cases/ARM-2026-00412',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Case evidence'), findsOneWidget);
      expect(find.text('Recovery hints'), findsOneWidget);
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
