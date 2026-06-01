import 'dart:async';

import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/data/auth_gateway.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:firebase_core/firebase_core.dart';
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

    test(
      'authenticates bootstrap developer email without custom claims',
      () async {
        final InMemoryAuthGateway authGateway = InMemoryAuthGateway(
          initialIdentity: const AuthIdentity(
            uid: 'bootstrap-developer-uid',
            email: 'obsidian.infinitum@gmail.com',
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

        expect(controller.session.stage, AuthStage.authenticated);
        expect(controller.session.role, AuthRole.developer);
        expect(controller.session.email, 'obsidian.infinitum@gmail.com');
      },
    );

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

    test(
      'signs the user back out when console access lookup is unavailable',
      () async {
        final _ProjectAdminAuthGateway authGateway = _ProjectAdminAuthGateway();
        final AuthController controller = AuthController(
          authGateway: authGateway,
          accessRepository: _ThrowingAccessRepository(
            FirebaseException(
              plugin: 'cloud_firestore',
              code: 'unavailable',
              message: 'Failed to get document because the client is offline.',
            ),
          ),
        );
        addTearDown(authGateway.dispose);
        addTearDown(controller.dispose);

        await controller.start();
        await controller.signInWithGoogle();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(controller.session.stage, AuthStage.signedOut);
        expect(controller.session.isActionInProgress, isFalse);
        expect(
          controller.session.message,
          'Signed in successfully, but the console could not reach Firestore to load your access scope. Check the Firestore database and your network access, then try again.',
        );
        expect(await authGateway.getCurrentIdentity(), isNull);
      },
    );
  });
}

class _ThrowingAccessRepository implements AccessRepository {
  const _ThrowingAccessRepository(this.error);

  final Object error;

  @override
  Future<UserProjectAccess> getAccessForEmail(String email) async {
    throw error;
  }
}

class _ProjectAdminAuthGateway implements AuthGateway {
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
      uid: 'project-admin-user',
      email: 'admin@example.com',
      claims: <String, Object?>{},
    );
    _controller.add(_currentIdentity);
  }

  @override
  Future<void> signOut() async {
    _currentIdentity = null;
    _controller.add(null);
  }

  Future<void> dispose() async {
    await _controller.close();
  }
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
