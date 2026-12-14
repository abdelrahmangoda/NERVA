import 'dart:async';

import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'theme/app_theme.dart';
import 'ui/app_frame.dart';
import 'ui/home_shell.dart';

class PrediVitApp extends StatefulWidget {
  const PrediVitApp({super.key, required this.services});

  final AppServices services;

  @override
  State<PrediVitApp> createState() => _PrediVitAppState();
}

class _PrediVitAppState extends State<PrediVitApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Save readings before the system can suspend or close the app.
    _lifecycle = AppLifecycleListener(
      onHide: () => unawaited(widget.services.monitor.flushHistory()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.services.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.services.settings;
    return AppScope(
      services: widget.services,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => MaterialApp(
          title: 'PrediVit',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigatorKey,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: settings.night ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) =>
              AppFrame(navigatorKey: _navigatorKey, child: child!),
          home: const HomeShell(),
        ),
      ),
    );
  }
}
