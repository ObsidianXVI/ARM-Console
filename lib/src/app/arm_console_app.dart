import 'package:arm_console/src/app/app_bootstrap.dart';
import 'package:arm_console/src/app/app_router.dart';
import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/ui/console_theme.dart';
import 'package:flutter/material.dart';

class ArmConsoleApp extends StatefulWidget {
  const ArmConsoleApp({
    super.key,
    this.bootstrapper = const AppBootstrapper(),
    this.authController,
    this.initialLocation = '/overview',
  });

  final AppBootstrapper bootstrapper;
  final AuthController? authController;
  final String initialLocation;

  @override
  State<ArmConsoleApp> createState() => _ArmConsoleAppState();
}

class _ArmConsoleAppState extends State<ArmConsoleApp> {
  late final Future<AuthController> _authControllerFuture =
      widget.authController != null
      ? Future<AuthController>.value(widget.authController)
      : widget.bootstrapper.createAuthController();

  AppRouter? _router;
  AuthController? _authController;

  AuthController _attachController(AuthController controller) {
    if (!identical(_authController, controller)) {
      _router?.dispose();
      _authController = controller;
      _router = AppRouter(
        authController: controller,
        initialLocation: widget.initialLocation,
      );
      controller.start();
    }

    return controller;
  }

  @override
  void dispose() {
    _router?.dispose();
    _authController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AuthController>(
      future: _authControllerFuture,
      builder: (BuildContext context, AsyncSnapshot<AuthController> snapshot) {
        if (!snapshot.hasData) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildConsoleTheme(),
            home: const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        _attachController(snapshot.data!);

        return MaterialApp.router(
          title: 'ARM Console',
          debugShowCheckedModeBanner: false,
          theme: buildConsoleTheme(),
          routerConfig: _router!.router,
        );
      },
    );
  }
}
