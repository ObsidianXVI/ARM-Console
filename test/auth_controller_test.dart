import 'dart:async';

import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/data/auth_gateway.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthController', () {
    test('resolves signed-out when there is no current identity', () async {
      final InMemoryAuthGateway authGateway = InMemoryAuthGateway(
        allowInteractiveSignIn: false,
      );
      final AuthController controller = AuthController(
        authGateway: authGateway,
        accessRepository: const InMemoryAccessRepository(),
      );
      addTearDown(authGateway.dispose);
      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.session.stage, AuthStage.signedOut);
    });

    test('authenticates developer users from superuser claims', () async {
      final InMemoryAuthGateway authGateway = InMemoryAuthGateway(
        initialIdentity: const AuthIdentity(
          uid: 'developer-uid',
          email: 'dev@example.com',
          claims: <String, Object?>{'arm_console_superuser': true},
        ),
      );
      final AuthController controller = AuthController(
        authGateway: authGateway,
        accessRepository: const InMemoryAccessRepository(),
      );
      addTearDown(authGateway.dispose);
      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.session.stage, AuthStage.authenticated);
      expect(controller.session.role, AuthRole.developer);
      expect(controller.session.email, 'dev@example.com');
    });

    test('authenticates admin users with scoped project access', () async {
      final InMemoryAuthGateway authGateway = InMemoryAuthGateway(
        initialIdentity: const AuthIdentity(
          uid: 'admin-uid',
          email: 'admin@example.com',
          claims: <String, Object?>{},
        ),
      );
      final AuthController controller = AuthController(
        authGateway: authGateway,
        accessRepository: const InMemoryAccessRepository(
          projectScopesByEmail: <String, Set<String>>{
            'admin@example.com': <String>{'project-a', 'project-b'},
          },
        ),
      );
      addTearDown(authGateway.dispose);
      addTearDown(controller.dispose);

      await controller.start();

      expect(controller.session.stage, AuthStage.authenticated);
      expect(controller.session.role, AuthRole.projectAdmin);
      expect(
        controller.session.allowedProjectIds,
        equals(<String>{'project-a', 'project-b'}),
      );
    });

    test(
      'marks signed-in users without access mapping as unauthorized',
      () async {
        final InMemoryAuthGateway authGateway = InMemoryAuthGateway(
          initialIdentity: const AuthIdentity(
            uid: 'admin-uid',
            email: 'admin@example.com',
            claims: <String, Object?>{},
          ),
        );
        final AuthController controller = AuthController(
          authGateway: authGateway,
          accessRepository: const InMemoryAccessRepository(),
        );
        addTearDown(authGateway.dispose);
        addTearDown(controller.dispose);

        await controller.start();

        expect(controller.session.stage, AuthStage.unauthorized);
        expect(controller.session.role, AuthRole.projectAdmin);
      },
    );

    test(
      'handles sign-in transition from signed-out to authenticated',
      () async {
        final InMemoryAuthGateway authGateway = InMemoryAuthGateway();
        final AuthController controller = AuthController(
          authGateway: authGateway,
          accessRepository: const InMemoryAccessRepository(
            projectScopesByEmail: <String, Set<String>>{
              'developer@local.test': <String>{'project-dev'},
            },
          ),
        );
        addTearDown(authGateway.dispose);
        addTearDown(controller.dispose);

        await controller.start();
        expect(controller.session.stage, AuthStage.signedOut);

        await controller.signInWithGoogle();
        await Future<void>.delayed(Duration.zero);

        expect(controller.session.stage, AuthStage.authenticated);
        expect(controller.session.email, 'developer@local.test');
      },
    );

    test(
      'moves to session-expired when auth gateway reports token expiry',
      () async {
        final AuthController controller = AuthController(
          authGateway: _ThrowingAuthGateway(),
          accessRepository: const InMemoryAccessRepository(),
        );
        addTearDown(controller.dispose);

        await controller.start();
        await controller.signInWithGoogle();

        expect(controller.session.stage, AuthStage.sessionExpired);
      },
    );
  });
}

class _ThrowingAuthGateway implements AuthGateway {
  final StreamController<AuthIdentity?> _controller =
      StreamController<AuthIdentity?>.broadcast();

  @override
  bool get canInteractiveSignIn => true;

  @override
  String? get unavailableReason => null;

  @override
  Stream<AuthIdentity?> authStateChanges() => _controller.stream;

  @override
  Future<AuthIdentity?> getCurrentIdentity() async => null;

  @override
  Future<void> signInWithGoogle() async {
    throw const AuthGatewayException(
      AuthFailureType.sessionExpired,
      'Session expired',
    );
  }

  @override
  Future<void> signOut() async {
    _controller.add(null);
  }
}
