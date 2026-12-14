import 'package:flutter/material.dart';

import '../widgets/cards.dart';
import '../widgets/detail_scaffold.dart';

/// Integration status for a future administrator role.
class AdminPreviewScreen extends StatelessWidget {
  const AdminPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailScaffold(
    title: 'Admin view',
    builder: (context, app) => [
      const NoticeCard('Preview only. There are no admin accounts or backend.'),
      kGap,
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const InfoRow(
              icon: Icons.cloud_outlined,
              label: 'Backend',
              value: 'Not connected',
            ),
            const InfoRow(
              icon: Icons.people_outline,
              label: 'Users and roles',
              value: 'Not implemented',
            ),
          ],
        ),
      ),
    ],
  );
}
