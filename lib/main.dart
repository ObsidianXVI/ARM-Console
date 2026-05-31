import 'package:arm_console/src/app/arm_console_app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

void main() {
  usePathUrlStrategy();
  runApp(const ArmConsoleApp());
}
