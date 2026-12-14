import 'package:flutter/material.dart';

import '../app_scope.dart';
import 'screens/ai_page.dart';
import 'screens/dashboard_page.dart';
import 'screens/history_page.dart';
import 'screens/movement_page.dart';
import 'screens/settings_page.dart';
import 'widgets/bottom_bar.dart';
import 'widgets/design_width.dart';
import 'widgets/header.dart';

/// Header, tabs and bottom navigation.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  AppTab _tab = AppTab.home;

  void _open(AppTab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final header = ListenableBuilder(
      listenable: Listenable.merge([app.monitor, app.settings, app.emergency]),
      builder: (context, _) => BrandHeader(
        monitor: app.monitor,
        night: app.settings.night,
        onNightChanged: app.settings.setNight,
        unread: app.emergency
            .queue(simulating: app.monitor.simulating)
            .isNotEmpty,
        onAlerts: () => _open(AppTab.history),
      ),
    );

    final body = _tab == AppTab.home
        // The dashboard is drawn at the reference width and scaled.
        ? DesignWidth(
            child: DashboardPage(onOpenHistory: () => _open(AppTab.history)),
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: switch (_tab) {
                  AppTab.movement => const MovementPage(),
                  AppTab.ai => const AiPage(),
                  AppTab.history => const HistoryPage(),
                  _ => const SettingsPage(),
                },
              ),
            ),
          );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            header,
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey(_tab),
                child: body,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(selected: _tab, onSelected: _open),
    );
  }
}
