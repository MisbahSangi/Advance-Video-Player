import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

class SubtitleTrackDialog extends StatelessWidget {
  const SubtitleTrackDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final subtitleTracks = player.subtitleTracks;
    final currentIndex = player.currentSubtitleTrackIndex;
    final secondaryIndex = player.secondarySubtitleTrackIndex;

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.subtitles,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Subtitles'),
          const Spacer(),
          Text(
            '${subtitleTracks.length} track${subtitleTracks.length != 1 ? 's' : ''}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.normal,
              color: AppColors.textMutedC(context),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 460
            ? 420
            : MediaQuery.of(context).size.width - 80,
        height: 450,
        child: Column(
          children: [
            // Load External Subtitle Button
            OutlinedButton.icon(
              onPressed: () => _loadExternalSubtitle(context, player),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Load External Subtitle'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 44),
              ),
            ),
            const SizedBox(height: 12),

            // Primary subtitle label
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primaryRed.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'PRIMARY',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryRed,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Bottom of screen',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMutedC(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Divider(),
            const SizedBox(height: 4),

            // Primary Subtitle Track List
            Expanded(
              flex: 3,
              child: _buildTrackList(
                context,
                player,
                subtitleTracks,
                currentIndex,
                isPrimary: true,
              ),
            ),

            const SizedBox(height: 8),

            // Secondary subtitle section
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.info.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'SECONDARY',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.info,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Top of screen (dual subtitles)',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMutedC(context),
                  ),
                ),
                const Spacer(),
                if (player.hasDualSubtitles)
                  TextButton.icon(
                    onPressed: () => player.clearSecondarySubtitle(),
                    icon: const Icon(Icons.close, size: 14),
                    label: const Text('Clear', style: TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),

            // Secondary subtitle options
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  // Load external as secondary
                  SizedBox(
                    height: 34,
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _loadExternalSecondarySubtitle(context, player),
                      icon: const Icon(Icons.add, size: 14),
                      label: const Text(
                        'Load External as Secondary',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        side: BorderSide(
                            color: AppColors.info.withValues(alpha: 0.5)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Show external secondary if loaded
                  if (player.secondarySubtitlePath != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.info.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: AppColors.info.withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.subtitles,
                              color: AppColors.info, size: 16),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'External subtitle loaded',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.info,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Icon(Icons.check_circle,
                              color: AppColors.success, size: 16),
                        ],
                      ),
                    ),

                  // Secondary track list (embedded tracks)
                  Expanded(
                    child: _buildTrackList(
                      context,
                      player,
                      subtitleTracks,
                      secondaryIndex,
                      isPrimary: false,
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

  Widget _buildTrackList(
    BuildContext context,
    PlayerProvider player,
    List subtitleTracks,
    int currentIndex, {
    required bool isPrimary,
  }) {
    final accentColor = isPrimary ? AppColors.primaryRed : AppColors.info;

    return ListView.builder(
      itemCount: subtitleTracks.length + 1, // +1 for "Off" option
      itemBuilder: (context, index) {
        if (index == 0) {
          // "Off" option
          final isSelected = currentIndex == -1;
          return _buildTrackItem(
            context: context,
            title: isPrimary ? 'Off' : 'None',
            subtitle: isPrimary ? 'Disable subtitles' : 'No secondary subtitle',
            icon: Icons.subtitles_off,
            isSelected: isSelected,
            accentColor: accentColor,
            onTap: () {
              if (isPrimary) {
                player.setSubtitleTrack(-1);
              } else {
                player.clearSecondarySubtitle();
              }
            },
          );
        }

        final trackIndex = index - 1;
        final track = subtitleTracks[trackIndex];
        final isSelected = trackIndex == currentIndex;

        // Skip track if it's already selected as primary (for secondary list)
        // or already selected as secondary (for primary list)
        final isPrimaryTrack = trackIndex == player.currentSubtitleTrackIndex;
        final isSecondaryTrack =
            trackIndex == player.secondarySubtitleTrackIndex;

        return _buildTrackItem(
          context: context,
          title: track.title ?? track.language ?? 'Track ${trackIndex + 1}',
          subtitle: _getTrackSubtitle(
              track, isPrimary, isPrimaryTrack, isSecondaryTrack),
          icon: Icons.subtitles,
          isSelected: isSelected,
          accentColor: accentColor,
          dimmed:
              (isPrimary && isSecondaryTrack) || (!isPrimary && isPrimaryTrack),
          onTap: () {
            if (isPrimary) {
              player.setSubtitleTrack(trackIndex);
            } else {
              player.setSecondarySubtitleTrack(trackIndex);
            }
          },
        );
      },
    );
  }

  String? _getTrackSubtitle(dynamic track, bool isPrimary, bool isPrimaryTrack,
      bool isSecondaryTrack) {
    final parts = <String>[];
    if (track.language != null && track.title != null) {
      parts.add(track.language);
    }
    if (!isPrimary && isPrimaryTrack) {
      parts.add('(used as primary)');
    }
    if (isPrimary && isSecondaryTrack) {
      parts.add('(used as secondary)');
    }
    return parts.isEmpty ? null : parts.join(' ');
  }

  Widget _buildTrackItem({
    required BuildContext context,
    required String title,
    String? subtitle,
    required IconData icon,
    required bool isSelected,
    required Color accentColor,
    bool dimmed = false,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isSelected
            ? accentColor.withValues(alpha: 0.15)
            : AppColors.surface(context),
        borderRadius: BorderRadius.circular(8),
        border: isSelected
            ? Border.all(color: accentColor.withValues(alpha: 0.5))
            : null,
      ),
      child: Opacity(
        opacity: dimmed ? 0.5 : 1.0,
        child: ListTile(
          dense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          leading: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isSelected ? accentColor : AppColors.card(context),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              isSelected ? Icons.check : icon,
              color: isSelected ? Colors.white : AppColors.textMutedC(context),
              size: 16,
            ),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              color: isSelected ? accentColor : AppColors.textPrimaryC(context),
            ),
          ),
          subtitle: subtitle != null
              ? Text(
                  subtitle,
                  style: TextStyle(
                      fontSize: 11, color: AppColors.textMutedC(context)),
                )
              : null,
          trailing: isSelected
              ? Icon(Icons.check_circle, color: accentColor, size: 18)
              : null,
          onTap: onTap,
        ),
      ),
    );
  }

  Future<void> _loadExternalSubtitle(
      BuildContext context, PlayerProvider player) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['srt', 'ass', 'ssa', 'vtt', 'sub'],
    );

    if (result != null && result.files.single.path != null) {
      await player.loadExternalSubtitle(result.files.single.path!);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Loaded: ${result.files.single.name}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _loadExternalSecondarySubtitle(
      BuildContext context, PlayerProvider player) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['srt', 'ass', 'ssa', 'vtt', 'sub'],
    );

    if (result != null && result.files.single.path != null) {
      await player.setSecondarySubtitleFromFile(result.files.single.path!);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Secondary subtitle: ${result.files.single.name}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }
}
