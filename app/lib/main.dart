import 'package:flutter/material.dart';

import 'app.dart';
import 'app_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase is not initialised: no platform configuration exists yet and the
  // app must work without it.
  final services = await AppServices.create();
  runApp(VitaSenseApp(services: services));
}
