import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

class AudioTrackDialog extends StatelessWidget {
  const AudioTrackDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final audioTracks = player.audioTracks;
    final currentIndex = player.currentAudioTrackIndex;

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.audiotrack,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Audio Track'),
          const Spacer(),
          Text(
            '${audioTracks.length} track${audioTracks.length != 1 ? 's' : ''}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.normal,
              color: AppColors.textMutedC(context),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 440
            ? 400
            : MediaQuery.of(context).size.width - 80,
        height: 300,
        child: audioTracks.isEmpty
            ? _buildEmptyState(context)
            : _buildTrackList(context, player, audioTracks, currentIndex),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.audiotrack,
            size: 48,
            color: AppColors.textMutedC(context),
          ),
          const SizedBox(height: 16),
          Text(
            'No Audio Tracks',
            style: TextStyle(
              fontSize: 16,
              color: AppColors.textSecondaryC(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'This video has no selectable audio tracks',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textMutedC(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackList(
    BuildContext context,
    PlayerProvider player,
    List audioTracks,
    int currentIndex,
  ) {
    return ListView.builder(
      itemCount: audioTracks.length,
      itemBuilder: (context, index) {
        final track = audioTracks[index];
        final isSelected = index == currentIndex;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primaryRed.withValues(alpha: 0.15)
                : AppColors.surface(context),
            borderRadius: BorderRadius.circular(8),
            border: isSelected
                ? Border.all(color: AppColors.primaryRed.withValues(alpha: 0.5))
                : null,
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color:
                    isSelected ? AppColors.primaryRed : AppColors.card(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isSelected ? Icons.check : Icons.audiotrack,
                color:
                    isSelected ? Colors.white : AppColors.textMutedC(context),
                size: 20,
              ),
            ),
            title: Text(
              track.title ?? track.language ?? 'Track ${index + 1}',
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected
                    ? AppColors.primaryRed
                    : AppColors.textPrimaryC(context),
              ),
            ),
            subtitle: track.language != null && track.title != null
                ? Text(
                    track.language!,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMutedC(context),
                    ),
                  )
                : null,
            trailing: isSelected
                ? const Icon(Icons.check_circle,
                    color: AppColors.primaryRed, size: 20)
                : null,
            onTap: () {
              player.setAudioTrack(index);
            },
          ),
        );
      },
    );
  }
}
