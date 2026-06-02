import 'dart:async';

import 'package:arm_console/src/app/arm_console_app.dart';
import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/data/auth_gateway.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:arm_console/src/features/projects/data/project_repository.dart';
import 'package:arm_console/src/features/projects/domain/project_models.dart';
import 'package:arm_console/src/features/projects/project_connection_validator.dart';
import 'package:arm_console/src/features/projects/project_controller.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:arm_console/src/ui/console_primitives.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Auth routing', () {
    testWidgets('signed-out users are redirected to sign-in', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1280, 960));

      final AuthController controller = AuthController(
        authGateway: InMemoryAuthGateway(allowInteractiveSignIn: false),
        accessRepository: const InMemoryAccessRepository(),
      );

      await tester.pumpWidget(ArmConsoleApp(authController: controller));
      await tester.pumpAndSettle();

      expect(find.text('ARM Console sign in'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(
        find.text(
          'Sign-in is unavailable because Firebase credentials are not configured.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Continue with Google'),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('superuser claim reaches the routed shell', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final AuthController controller = AuthController(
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
        controller,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: controller,
          projectController: projectController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ARM Console'), findsOneWidget);
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.text('All projects'), findsAtLeastNWidgets(1));
      expect(find.text('Critical issues'), findsOneWidget);
    });

    testWidgets('project-scoped users stay scoped to assigned projects', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final AuthController controller = AuthController(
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
              'customer-portal': ProjectAccessRole.viewer,
            },
          },
        ),
      );
      final ProjectController projectController = _buildProjectController(
        controller,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: controller,
          projectController: projectController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Core platform · Production'), findsWidgets);
      expect(find.text('Projects'), findsAtLeastNWidgets(1));
    });

    testWidgets('unmapped accounts land on explicit unauthorized UX', (
      WidgetTester tester,
    ) async {
      final AuthController controller = AuthController(
        authGateway: InMemoryAuthGateway(
          initialIdentity: const AuthIdentity(
            uid: 'admin-2',
            email: 'blocked@example.com',
            claims: <String, Object?>{},
          ),
          allowInteractiveSignIn: false,
        ),
        accessRepository: const InMemoryAccessRepository(),
      );

      await tester.pumpWidget(ArmConsoleApp(authController: controller));
      await tester.pumpAndSettle();

      expect(find.text('Unauthorized account'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
    });

    testWidgets('session expiry gets its own recovery page', (
      WidgetTester tester,
    ) async {
      final AuthController controller = AuthController(
        authGateway: _ExpiredSessionAuthGateway(),
        accessRepository: const InMemoryAccessRepository(),
      );

      await tester.pumpWidget(ArmConsoleApp(authController: controller));
      await tester.pumpAndSettle();

      expect(find.text('Session expired'), findsOneWidget);
      expect(find.text('Return to sign in'), findsOneWidget);
    });

    testWidgets('sign-in action transitions from sign-in to shell', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final InMemoryAuthGateway gateway = InMemoryAuthGateway();
      final AuthController controller = AuthController(
        authGateway: gateway,
        accessRepository: const InMemoryAccessRepository(),
      );
      final ProjectController projectController = _buildProjectController(
        controller,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: controller,
          projectController: projectController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.text('ARM Console'), findsOneWidget);
      expect(find.text('All projects'), findsAtLeastNWidgets(1));
    });

    testWidgets('sign-in failure returns to recoverable Firestore error state', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final _ProjectAdminSignInAuthGateway gateway =
          _ProjectAdminSignInAuthGateway();
      final AuthController controller = AuthController(
        authGateway: gateway,
        accessRepository: _UnavailableAccessRepository(),
      );

      await tester.pumpWidget(ArmConsoleApp(authController: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.text('ARM Console sign in'), findsOneWidget);
      expect(
        find.text(
          'Signed in successfully, but the console could not reach Firestore to load your access scope. Check the Firestore database and your network access, then try again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Signing in...'), findsNothing);
    });

    testWidgets('superuser can change shell project scope from the switcher', (
      WidgetTester tester,
    ) async {
      await _setSurfaceSize(tester, const Size(1440, 1100));

      final AuthController controller = AuthController(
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
        controller,
      );

      await tester.pumpWidget(
        ArmConsoleApp(
          authController: controller,
          projectController: projectController,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Project scope').first);
      await tester.pumpAndSettle();
      expect(find.text('Customer portal'), findsWidgets);
      await tester.tap(find.text('Customer portal').first, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.text('Customer portal · Production'), findsWidgets);
    });
  });

  group('Shared states', () {
    testWidgets('shared loading, empty, error, and no-access states render', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: const <Widget>[
                  SizedBox(height: 320, child: ConsoleStateView.loading()),
                  SizedBox(
                    height: 320,
                    child: ConsoleStateView.empty(
                      title: 'Nothing queued',
                      message: 'No matching cases were found.',
                    ),
                  ),
                  SizedBox(
                    height: 320,
                    child: ConsoleStateView.error(
                      title: 'Query failed',
                      message: 'The issue stream could not be loaded.',
                    ),
                  ),
                  SizedBox(
                    height: 320,
                    child: ConsoleStateView.noAccess(
                      title: 'Access denied',
                      message: 'Your account does not own this project.',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Loading data'), findsOneWidget);
      expect(find.text('Nothing queued'), findsOneWidget);
      expect(find.text('Query failed'), findsOneWidget);
      expect(find.text('Access denied'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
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
          developerEmails: <String>['lead@example.com'],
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
          viewerEmails: <String>['ops@example.com'],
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
  addTearDown(tester.view.reset);
}

class _ExpiredSessionAuthGateway implements AuthGateway {
  @override
  bool get canInteractiveSignIn => true;

  @override
  String? get unavailableReason => null;

  @override
  Stream<AuthIdentity?> authStateChanges() =>
      const Stream<AuthIdentity?>.empty();

  @override
  Future<AuthIdentity?> getCurrentIdentity() {
    return Future<AuthIdentity?>.error(
      const AuthGatewayException(
        AuthFailureType.sessionExpired,
        'Stored credentials are no longer valid.',
      ),
    );
  }

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signOut() async {}
}

class _UnavailableAccessRepository implements AccessRepository {
  @override
  Future<UserProjectAccess> getAccessForEmail(String email) async {
    throw FirebaseException(
      plugin: 'cloud_firestore',
      code: 'unavailable',
      message: 'Failed to get document because the client is offline.',
    );
  }
}

class _ProjectAdminSignInAuthGateway implements AuthGateway {
  final StreamController<AuthIdentity?> _controller =
      StreamController<AuthIdentity?>.broadcast();
  AuthIdentity? _currentIdentity;

  @override
  bool get canInteractiveSignIn => true;

  @override
  String? get unavailableReason => null;

  @override
  Stream<AuthIdentity?> authStateChanges() => _controller.stream;

  @override
  Future<AuthIdentity?> getCurrentIdentity() async => _currentIdentity;

  @override
  Future<void> signInWithGoogle() async {
    _currentIdentity = const AuthIdentity(
      uid: 'project-viewer-user',
      email: 'ops@example.com',
      claims: <String, Object?>{},
    );
    _controller.add(_currentIdentity);
  }

  @override
  Future<void> signOut() async {
    _currentIdentity = null;
    _controller.add(null);
  }
}
