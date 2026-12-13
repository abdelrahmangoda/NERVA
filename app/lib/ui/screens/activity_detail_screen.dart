import 'package:flutter/material.dart';

import '../../telemetry/telemetry_history.dart';
import '../../theme/app_theme.dart';
import '../format.dart';
import '../widgets/cards.dart';
import '../widgets/detail_scaffold.dart';

class ActivityDetailScreen extends StatelessWidget {
  const ActivityDetailScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Activity',
    builder: (context, app) {
      final segments = activitySegments(
        app.monitor.history.samples,
      ).reversed.take(50).toList();
      return [
        NotLiveNotice(app: app),
        MetricCard(
          label: 'Current activity',
          value: app.monitor.current?.activity,
          unit: 'As reported by the source',
          icon: Icons.directions_walk,
          color: context.palette.activity,
        ),
        const SectionTitle('Activity history'),
        if (segments.isEmpty)
          const VitaCard(child: Text('No activity has been reported yet.'))
        else
          VitaCard(
            child: Column(
              children: [
                for (final segment in segments)
                  InfoRow(
                    icon: Icons.schedule,
                    color: context.palette.activity,
                    label:
                        '${dateTimeLabel(segment.start)} • '
                        '${durationLabel(segment.duration)}',
                    value: segment.activity,
                  ),
              ],
            ),
          ),
      ];
    },
  );
}
