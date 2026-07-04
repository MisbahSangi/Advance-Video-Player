import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

class SyncDialog extends StatelessWidget {
  const SyncDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child:
                const Icon(Icons.sync, size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('A/V Sync'),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 440
            ? 400
            : MediaQuery.of(context).size.width - 80,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Audio Delay
            _buildSyncControl(
              context: context,
              icon: Icons.audiotrack,
              label: 'Audio Delay',
              value: player.audioDelay,
              onChanged: (delay) => player.setAudioDelay(delay),
            ),
            const SizedBox(height: 24),

            // Subtitle Delay
            _buildSyncControl(
              context: context,
              icon: Icons.subtitles,
              label: 'Subtitle Delay',
              value: player.subtitleDelay,
              onChanged: (delay) => player.setSubtitleDelay(delay),
            ),
            const SizedBox(height: 24),

            // Reset Button
            OutlinedButton.icon(
              onPressed: () {
                player.setAudioDelay(Duration.zero);
                player.setSubtitleDelay(Duration.zero);
              },
              icon: const Icon(Icons.restore, size: 18),
              label: const Text('Reset All'),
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

  Widget _buildSyncControl({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Duration value,
    required Function(Duration) onChanged,
  }) {
    final ms = value.inMilliseconds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${ms >= 0 ? '+' : ''}${ms}ms',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            // Decrease button
            IconButton(
              onPressed: () => onChanged(Duration(milliseconds: ms - 100)),
              icon: const Icon(Icons.remove),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surface(context),
              ),
            ),
            const SizedBox(width: 8),

            // Slider
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 8),
                ),
                child: Slider(
                  value: ms.toDouble(),
                  min: -5000,
                  max: 5000,
                  divisions: 100,
                  onChanged: (v) =>
                      onChanged(Duration(milliseconds: v.toInt())),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Increase button
            IconButton(
              onPressed: () => onChanged(Duration(milliseconds: ms + 100)),
              icon: const Icon(Icons.add),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surface(context),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
