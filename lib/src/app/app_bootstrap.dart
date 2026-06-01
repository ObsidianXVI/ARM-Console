import 'package:arm_console/firebase_options.dart';
import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/data/auth_gateway.dart';
import 'package:arm_console/src/features/auth/data/firebase_auth_gateway.dart';
import 'package:arm_console/src/features/auth/data/firestore_access_repository.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class AppBootstrapper {
  const AppBootstrapper({this.firebaseOptions});

  final FirebaseOptions? firebaseOptions;

  Future<AuthController> createAuthController() async {
    final FirebaseOptions? options =
        firebaseOptions ?? DefaultFirebaseOptions.currentPlatform;

    if (options == null) {
      return _localController();
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }

      return AuthController(
        authGateway: FirebaseAuthGateway(),
        accessRepository: FirestoreAccessRepository(),
      );
    } on FirebaseException catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'app_bootstrap',
          context: ErrorDescription(
            'while initializing Firebase auth bootstrap',
          ),
        ),
      );
      return _localController();
    }
  }

  AuthController _localController() {
    return AuthController(
      authGateway: InMemoryAuthGateway(allowInteractiveSignIn: false),
      accessRepository: const InMemoryAccessRepository(),
    );
  }
}
