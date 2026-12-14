import 'package:flutter/material.dart';

import '../../app_scope.dart';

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
                app.profile,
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
