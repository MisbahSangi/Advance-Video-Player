import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import '../theme/app_theme.dart';

class MediaInfoDialog extends StatelessWidget {
  const MediaInfoDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final playlist = context.watch<PlaylistProvider>();
    final currentItem = playlist.currentItem;

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.info_outline,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Media Information'),
          const Spacer(),
          IconButton(
            onPressed: () => _copyAllInfo(context, player, currentItem),
            icon: const Icon(Icons.copy, size: 20),
            tooltip: 'Copy All',
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 540
            ? 500
            : MediaQuery.of(context).size.width - 80,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // File Information
              _buildSection(
                context: context,
                title: 'File Information',
                icon: Icons.insert_drive_file,
                children: [
                  _buildInfoRow(
                      context, 'File Name', currentItem?.name ?? 'Unknown',
                      copyable: true),
                  if (currentItem?.path != null)
                    _buildInfoRow(
                        context, 'Location', _getDirectory(currentItem!.path),
                        copyable: true),
                  if (currentItem?.path != null)
                    FutureBuilder<String>(
                      future: _getFileSize(currentItem!.path),
                      builder: (context, snapshot) {
                        return _buildInfoRow(context, 'File Size',
                            snapshot.data ?? 'Calculating.. .');
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Video Information
              _buildSection(
                context: context,
                title: 'Video',
                icon: Icons.movie,
                children: [
                  _buildInfoRow(
                    context,
                    'Resolution',
                    player.videoWidth != null && player.videoHeight != null
                        ? '${player.videoWidth} × ${player.videoHeight}'
                        : 'Unknown',
                  ),
                  _buildInfoRow(
                      context, 'Quality', _getQualityLabel(player.videoHeight)),
                  _buildInfoRow(
                      context, 'Codec', player.videoCodec ?? 'Unknown'),
                  _buildInfoRow(
                      context,
                      'FPS',
                      player.fps != null
                          ? '${player.fps!.toStringAsFixed(1)} fps'
                          : 'Unknown'),
                  _buildInfoRow(
                      context, 'Bitrate', _formatBitrate(player.videoBitrate)),
                  _buildInfoRow(
                      context, 'Duration', _formatDuration(player.duration)),
                  _buildInfoRow(context, 'Aspect Ratio',
                      _getAspectRatio(player.videoWidth, player.videoHeight)),
                ],
              ),
              const SizedBox(height: 16),

              // Audio Information
              _buildSection(
                context: context,
                title: 'Audio',
                icon: Icons.audiotrack,
                children: [
                  _buildInfoRow(context, 'Audio Tracks',
                      '${player.audioTracks.length} track(s)'),
                  _buildInfoRow(
                      context, 'Codec', player.audioCodec ?? 'Unknown'),
                  _buildInfoRow(
                      context, 'Bitrate', _formatBitrate(player.audioBitrate)),
                  _buildInfoRow(
                      context,
                      'Sample Rate',
                      player.sampleRate != null
                          ? '${player.sampleRate} Hz'
                          : 'Unknown'),
                  _buildInfoRow(
                      context,
                      'Channels',
                      player.audioChannels != null
                          ? '${player.audioChannels}'
                          : 'Unknown'),
                  if (player.currentAudioTrack != null)
                    _buildInfoRow(
                      context,
                      'Current Track',
                      player.currentAudioTrack!.title ??
                          player.currentAudioTrack!.language ??
                          'Track ${player.currentAudioTrackIndex + 1}',
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Subtitle Information
              _buildSection(
                context: context,
                title: 'Subtitles',
                icon: Icons.subtitles,
                children: [
                  _buildInfoRow(context, 'Subtitle Tracks',
                      '${player.subtitleTracks.length} track(s)'),
                  if (player.currentSubtitleTrack != null)
                    _buildInfoRow(
                      context,
                      'Current Track',
                      player.currentSubtitleTrack!.title ??
                          player.currentSubtitleTrack!.language ??
                          'Track ${player.currentSubtitleTrackIndex + 1}',
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // Playback Information
              _buildSection(
                context: context,
                title: 'Playback',
                icon: Icons.play_circle,
                children: [
                  _buildInfoRow(context, 'Current Position',
                      _formatDuration(player.position)),
                  _buildInfoRow(context, 'Remaining',
                      _formatDuration(player.duration - player.position)),
                  _buildInfoRow(
                      context, 'Playback Speed', '${player.playbackSpeed}x'),
                  _buildInfoRow(context, 'Volume', '${player.volume.toInt()}%'),
                  _buildInfoRow(
                    context,
                    'Status',
                    player.isPlaying ? 'Playing' : 'Paused',
                    valueColor: player.isPlaying
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                ],
              ),
            ],
          ),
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

  Widget _buildSection({
    required BuildContext context,
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primaryRed),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.primaryRed,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surface(context),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    String label,
    String value, {
    bool copyable = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style:
                  TextStyle(fontSize: 12, color: AppColors.textMutedC(context)),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: valueColor ?? AppColors.textPrimaryC(context),
                    ),
                  ),
                ),
                if (copyable)
                  InkWell(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: value));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Copied:  $value'),
                          duration: const Duration(seconds: 1),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(Icons.copy,
                          size: 14, color: AppColors.textMutedC(context)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '$hours: ${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _getQualityLabel(int? height) {
    if (height == null) return 'Unknown';
    if (height >= 2160) return '4K Ultra HD';
    if (height >= 1440) return '2K QHD';
    if (height >= 1080) return 'Full HD';
    if (height >= 720) return 'HD';
    if (height >= 480) return 'SD';
    return 'Low Quality';
  }

  String _getAspectRatio(int? width, int? height) {
    if (width == null || height == null) return 'Unknown';
    final ratio = width / height;
    if ((ratio - 16 / 9).abs() < 0.1) return '16:9 (Widescreen)';
    if ((ratio - 4 / 3).abs() < 0.1) return '4:3 (Standard)';
    if ((ratio - 21 / 9).abs() < 0.1) return '21:9 (Ultra-wide)';
    return '${ratio.toStringAsFixed(2)}:1';
  }

  String _getDirectory(String path) {
    final lastSeparator = path.lastIndexOf(Platform.pathSeparator);
    if (lastSeparator > 0) {
      return path.substring(0, lastSeparator);
    }
    return path;
  }

  Future<String> _getFileSize(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        final bytes = await file.length();
        if (bytes >= 1073741824) {
          return '${(bytes / 1073741824).toStringAsFixed(2)} GB';
        } else if (bytes >= 1048576) {
          return '${(bytes / 1048576).toStringAsFixed(2)} MB';
        } else if (bytes >= 1024) {
          return '${(bytes / 1024).toStringAsFixed(2)} KB';
        }
        return '$bytes bytes';
      }
    } catch (e) {
      debugPrint('Error getting file size: $e');
    }
    return 'Unknown';
  }

  String _formatBitrate(int? bitrate) {
    if (bitrate == null) return 'Unknown';
    if (bitrate >= 1000000) {
      return '${(bitrate / 1000000).toStringAsFixed(1)} Mbps';
    } else if (bitrate >= 1000) {
      return '${(bitrate / 1000).toStringAsFixed(0)} Kbps';
    }
    return '$bitrate bps';
  }

  void _copyAllInfo(
      BuildContext context, PlayerProvider player, PlaylistItem? currentItem) {
    final buffer = StringBuffer();
    buffer.writeln('=== Media Information ===\n');
    buffer.writeln('FILE:  ${currentItem?.name ?? 'Unknown'}');
    if (player.videoWidth != null && player.videoHeight != null) {
      buffer
          .writeln('Resolution: ${player.videoWidth} × ${player.videoHeight}');
    }
    if (player.videoCodec != null) {
      buffer.writeln('Video Codec: ${player.videoCodec}');
    }
    if (player.audioCodec != null) {
      buffer.writeln('Audio Codec: ${player.audioCodec}');
    }
    if (player.fps != null) {
      buffer.writeln('FPS: ${player.fps!.toStringAsFixed(1)}');
    }
    buffer.writeln('Duration: ${_formatDuration(player.duration)}');
    buffer.writeln('Audio Tracks: ${player.audioTracks.length}');
    buffer.writeln('Subtitle Tracks:  ${player.subtitleTracks.length}');

    Clipboard.setData(ClipboardData(text: buffer.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Media info copied to clipboard'),
        backgroundColor: AppColors.success,
      ),
    );
  }
}
