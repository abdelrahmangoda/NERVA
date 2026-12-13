import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../theme/app_theme.dart';
import 'cards.dart';

/// Frame for pushed screens. Rebuilds with telemetry, events and settings.
class DetailScaffold extends StatelessWidget {
  const DetailScaffold({super.key, required this.title, required this.builder});

  final String title;
  final List<Widget> Function(BuildContext context, AppServices app) builder;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListenableBuilder(
              listenable: Listenable.merge([
                app.monitor,
                app.emergency,
                app.settings,
              ]),
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: builder(context, app),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Explains why a screen is not showing live values.
class NotLiveNotice extends StatelessWidget {
  const NotLiveNotice({super.key, required this.app});

  final AppServices app;

  @override
  Widget build(BuildContext context) {
    if (app.monitor.live) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: VitaCard(
        tinted: true,
        child: Row(
          children: [
            Icon(Icons.sensors_off, color: context.palette.muted),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Not receiving live data. Anything below was recorded earlier.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
