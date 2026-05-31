import 'package:arm_console/src/app/console_shell.dart';
import 'package:arm_console/src/features/console_pages.dart';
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
      (destination) =>
          path == destination.path || path.startsWith('${destination.path}/'),
      orElse: () => ConsoleDestination.overview,
    );
  }
}

final class AppRouter {
  static final router = GoRouter(
    initialLocation: ConsoleDestination.overview.path,
    routes: <RouteBase>[
      GoRoute(path: '/', redirect: (_, _) => ConsoleDestination.overview.path),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInPage()),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) {
          return ConsoleShell(
            currentDestination: ConsoleDestination.fromPath(state.uri.path),
            child: child,
          );
        },
        routes: <RouteBase>[
          GoRoute(
            path: ConsoleDestination.overview.path,
            builder: (_, _) => const OverviewPage(),
          ),
          GoRoute(
            path: ConsoleDestination.projects.path,
            builder: (_, _) => const ProjectsPage(),
          ),
          GoRoute(
            path: ConsoleDestination.issues.path,
            builder: (_, _) => const IssuesPage(),
          ),
          GoRoute(
            path: ConsoleDestination.cases.path,
            builder: (_, _) => const CasesPage(),
          ),
          GoRoute(
            path: ConsoleDestination.reports.path,
            builder: (_, _) => const ReportsPage(),
          ),
          GoRoute(
            path: ConsoleDestination.settings.path,
            builder: (_, _) => const SettingsPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (_, GoRouterState state) {
      return RouterErrorPage(error: state.error);
    },
  );

  const AppRouter._();
}
