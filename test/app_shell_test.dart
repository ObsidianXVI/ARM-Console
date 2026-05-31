import 'package:arm_console/src/app/arm_console_app.dart';
import 'package:arm_console/src/ui/console_primitives.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ARM Console shell', () {
    testWidgets('shows routed overview shell on wide layouts', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const ArmConsoleApp());
      await tester.pumpAndSettle();

      expect(find.text('ARM Console'), findsOneWidget);
      expect(find.text('Overview'), findsAtLeastNWidgets(1));
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationDrawer), findsNothing);
      expect(find.text('Critical issues'), findsOneWidget);
    });

    testWidgets('navigates between shell destinations on desktop', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const ArmConsoleApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Projects'));
      await tester.pumpAndSettle();

      expect(find.text('Configured projects'), findsOneWidget);
      expect(find.text('Projects'), findsAtLeastNWidgets(1));
    });

    testWidgets('uses drawer navigation on compact layouts', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(720, 1280);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const ArmConsoleApp());
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsNothing);

      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationDrawer), findsOneWidget);

      await tester.tap(find.text('Cases').last);
      await tester.pumpAndSettle();

      expect(find.text('Recent cases'), findsOneWidget);
    });
  });

  group('Console state views', () {
    testWidgets('renders shared loading, empty, error, and no-access states', (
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
