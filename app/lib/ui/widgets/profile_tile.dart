import 'package:flutter/material.dart';

import '../../profile/user_profile.dart';
import '../../theme/app_theme.dart';
import '../icons/app_icon.dart';
import 'cards.dart';

/// The Personal Profile summary at the top of Settings.
class ProfileTile extends StatelessWidget {
  const ProfileTile({super.key, required this.profile, required this.onOpen});

  final UserProfile profile;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final complete = profile.isComplete;
    final started = profile.completion > 0;
    return AppCard(
      key: const Key('open-profile'),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: palette.selected,
                child: AppIcon(AppGlyph.user, color: palette.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Personal Profile',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      profile.fullName ?? 'Name not set',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: palette.muted),
                    ),
                  ],
                ),
              ),
              Text(
                started ? 'Edit' : 'Open',
                style: TextStyle(
                  color: palette.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              AppIcon(AppGlyph.chevronRight, size: 18, color: palette.accent),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: profile.completion / 100,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            backgroundColor: palette.cardAlt,
          ),
          const SizedBox(height: 6),
          Text(
            '${complete ? 'Complete' : 'Incomplete'} • ${profile.completion}%',
          ),
        ],
      ),
    );
  }
}
