import 'package:arm_console/src/app/console_shell.dart';
import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/auth_pages.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:arm_console/src/features/console_pages.dart';
import 'package:arm_console/src/features/overview/overview_page.dart';
import 'package:arm_console/src/features/projects/project_controller.dart';
import 'package:arm_console/src/features/projects/projects_page.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

enum ConsoleDestination {
  overview(
    label: 'Overview',
    path: '/overview',
    icon: Icons.space_dashboard_outlined,
    selectedIcon: Icons.space_dashboard_rounded,
  ),
  projects(
    label: 'Projects',
    path: '/projects',
    icon: Icons.folder_outlined,
    selectedIcon: Icons.folder_rounded,
  ),
  issues(
    label: 'Issues',
    path: '/issues',
    icon: Icons.bug_report_outlined,
    selectedIcon: Icons.bug_report_rounded,
  ),
  cases(
    label: 'Cases',
    path: '/cases',
    icon: Icons.confirmation_number_outlined,
    selectedIcon: Icons.confirmation_number_rounded,
  ),
  reports(
    label: 'Reports',
    path: '/reports',
    icon: Icons.insert_chart_outlined_rounded,
    selectedIcon: Icons.insert_chart_rounded,
  ),
  settings(
    label: 'Settings',
    path: '/settings',
    icon: Icons.settings_outlined,
    selectedIcon: Icons.settings_rounded,
  );

  const ConsoleDestination({
    required this.label,
    required this.path,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final String path;
  final IconData icon;
  final IconData selectedIcon;

  static ConsoleDestination fromPath(String path) {
    return ConsoleDestination.values.firstWhere(
      (ConsoleDestination destination) =>
          path == destination.path || path.startsWith('${destination.path}/'),
      orElse: () => ConsoleDestination.overview,
    );
  }
}

final class AppRouter {
  AppRouter({
    required AuthController authController,
    required ProjectController projectController,
    String initialLocation = '/overview',
  }) : router = GoRouter(
         initialLocation: initialLocation,
         refreshListenable: authController,
         redirect: (BuildContext context, GoRouterState state) {
           return _redirectForSession(authController.session, state);
         },
         routes: <RouteBase>[
           GoRoute(
             path: '/',
             redirect: (_, _) => ConsoleDestination.overview.path,
           ),
           GoRoute(
             path: bootstrapPath,
             builder: (_, _) => const AuthBootstrapPage(),
           ),
           GoRoute(
             path: signInPath,
             builder: (_, _) => SignInPage(authController: authController),
           ),
           GoRoute(
             path: unauthorizedPath,
             builder: (_, _) =>
                 UnauthorizedPage(authController: authController),
           ),
           GoRoute(
             path: sessionExpiredPath,
             builder: (_, _) =>
                 SessionExpiredPage(authController: authController),
           ),
           ShellRoute(
             builder:
                 (BuildContext context, GoRouterState state, Widget child) {
                   return ConsoleShell(
                     currentDestination: ConsoleDestination.fromPath(
                       state.uri.path,
                     ),
                     authSession: authController.session,
                     projectController: projectController,
                     onSignOut: () {
                       authController.signOut();
                     },
                     child: child,
                   );
                 },
             routes: <RouteBase>[
               GoRoute(
                 path: ConsoleDestination.overview.path,
                 builder: (_, _) => OverviewDashboardPage(
                   projectController: projectController,
                 ),
               ),
               GoRoute(
                 path: ConsoleDestination.projects.path,
                 builder: (_, _) => ProjectsPage(
                   controller: projectController,
                   authSession: authController.session,
                 ),
               ),
               GoRoute(
                 path: ConsoleDestination.issues.path,
                 builder: (_, _) => IssuesPage(projectController: projectController),
               ),
               GoRoute(
                 path: ConsoleDestination.cases.path,
                 builder: (_, _) => CasesPage(projectController: projectController),
               ),
               GoRoute(
                 path: ConsoleDestination.reports.path,
                 builder: (_, _) =>
                     ReportsPage(projectController: projectController),
               ),
               GoRoute(
                 path: ConsoleDestination.settings.path,
                 builder: (_, _) =>
                     SettingsPage(projectController: projectController),
               ),
             ],
           ),
         ],
         errorBuilder: (_, GoRouterState state) {
           return RouterErrorPage(error: state.error);
         },
       );

  static const String bootstrapPath = '/boot';
  static const String signInPath = '/sign-in';
  static const String unauthorizedPath = '/unauthorized';
  static const String sessionExpiredPath = '/session-expired';

  final GoRouter router;

  static String? _redirectForSession(AuthSession session, GoRouterState state) {
    final String path = state.uri.path;
    final bool isBootstrapRoute = path == bootstrapPath;
    final bool isSignInRoute = path == signInPath;
    final bool isUnauthorizedRoute = path == unauthorizedPath;
    final bool isSessionExpiredRoute = path == sessionExpiredPath;
    final bool isAuthFlowRoute =
        isBootstrapRoute ||
        isSignInRoute ||
        isUnauthorizedRoute ||
        isSessionExpiredRoute;

    return switch (session.stage) {
      AuthStage.bootstrapping => isBootstrapRoute ? null : bootstrapPath,
      AuthStage.signedOut => isSignInRoute ? null : signInPath,
      AuthStage.sessionExpired =>
        isSessionExpiredRoute ? null : sessionExpiredPath,
      AuthStage.unauthorized => isUnauthorizedRoute ? null : unauthorizedPath,
      AuthStage.authenticated =>
        isAuthFlowRoute || path == '/'
            ? ConsoleDestination.overview.path
            : null,
    };
  }

  void dispose() {
    router.dispose();
  }
}
