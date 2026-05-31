import 'package:arm_console/src/app/app_router.dart';
import 'package:arm_console/src/ui/console_theme.dart';
import 'package:flutter/material.dart';

class ArmConsoleApp extends StatelessWidget {
  const ArmConsoleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'ARM Console',
      debugShowCheckedModeBanner: false,
      theme: buildConsoleTheme(),
      routerConfig: AppRouter.router,
    );
  }
}
