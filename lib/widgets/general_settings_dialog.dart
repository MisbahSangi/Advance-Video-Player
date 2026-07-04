import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';

class GeneralSettingsDialog extends StatelessWidget {
  const GeneralSettingsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final primary = Theme.of(context).colorScheme.primary;

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.settings, size: 24, color: primary),
          ),
          const SizedBox(width: 12),
          const Text('General Settings'),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 460
            ? 420
            : MediaQuery.of(context).size.width - 80,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Auto Play
            _buildSwitchTile(
              context: context,
              icon: Icons.play_circle_outline,
              title: 'Auto Play',
              subtitle: 'Automatically play media when opened',
              value: settings.autoPlay,
              onChanged: settings.setAutoPlay,
            ),
            const Divider(height: 1),

            // Remember Position
            _buildSwitchTile(
              context: context,
              icon: Icons.history,
              title: 'Remember Position',
              subtitle: 'Resume playback from last position',
              value: settings.rememberPosition,
              onChanged: settings.setRememberPosition,
            ),
            const Divider(height: 1),

            // Default Volume
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Row(
                children: [
                  Icon(Icons.volume_up, size: 22, color: primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Default Volume',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${settings.defaultVolume.toInt()}%',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMutedC(context)),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 160,
                    child: Slider(
                      value: settings.defaultVolume,
                      min: 0,
                      max: 100,
                      divisions: 20,
                      onChanged: settings.setDefaultVolume,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildSwitchTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required Function(bool) onChanged,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          Icon(icon, size: 22, color: primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textMutedC(context))),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
