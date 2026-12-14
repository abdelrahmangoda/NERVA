import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'ui/splash/startup.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase is not initialised: no platform configuration exists yet and the
  // app must work without it.
  // The services load while the splash plays.
  runApp(Startup(services: AppServices.create()));
}
