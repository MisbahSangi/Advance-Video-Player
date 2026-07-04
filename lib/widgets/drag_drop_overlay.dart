import 'dart:io';
import 'package:flutter/material.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import '../theme/app_theme.dart';

class DragDropOverlay extends StatefulWidget {
  final Widget child;

  const DragDropOverlay({super.key, required this.child});

  @override
  State<DragDropOverlay> createState() => _DragDropOverlayState();
}

class _DragDropOverlayState extends State<DragDropOverlay> {
  bool _isDragging = false;

  static const List<String> _videoExtensions = [
    'mp4',
    'mkv',
    'avi',
    'mov',
    'wmv',
    'flv',
    'webm',
    'm4v',
    'mpg',
    'mpeg',
    '3gp',
    'ts',
    'mts',
    'm2ts',
    'vob',
    'ogv',
  ];

  static const List<String> _audioExtensions = [
    'mp3',
    'flac',
    'wav',
    'aac',
    'ogg',
    'm4a',
    'wma',
    'opus',
    'aiff',
    'ape',
  ];

  static const List<String> _subtitleExtensions = [
    'srt',
    'ass',
    'ssa',
    'vtt',
    'sub',
  ];

  String _getExtension(String path) {
    return path.split('.').last.toLowerCase();
  }

  bool _isMedia(String path) {
    final ext = _getExtension(path);
    return _videoExtensions.contains(ext) || _audioExtensions.contains(ext);
  }

  bool _isSubtitle(String path) {
    final ext = _getExtension(path);
    return _subtitleExtensions.contains(ext);
  }

  Future<void> _handleDroppedFiles(List<DropDoneDetails> details) async {
    if (details.isEmpty) return;

    final files = details.first.files;
    if (files.isEmpty) return;

    final player = context.read<PlayerProvider>();
    final playlist = context.read<PlaylistProvider>();

    final mediaFiles = <String>[];
    final subtitleFiles = <String>[];

    for (final file in files) {
      final path = file.path;

      if (_isMedia(path)) {
        mediaFiles.add(path);
      } else if (_isSubtitle(path)) {
        subtitleFiles.add(path);
      }
    }

    // Add media files to playlist
    if (mediaFiles.isNotEmpty) {
      for (int i = 0; i < mediaFiles.length; i++) {
        final path = mediaFiles[i];
        final name = path.split(RegExp(r'[/\\]')).last;
        playlist.addFile(path, name);

        // Play first file
        if (i == 0) {
          await player.openFile(path);
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Added ${mediaFiles.length} file(s) to playlist'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }

    // Load subtitle files
    for (final subtitlePath in subtitleFiles) {
      await player.loadExternalSubtitle(subtitlePath);

      if (mounted) {
        final name = subtitlePath.split(RegExp(r'[/\\]')).last;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Loaded subtitle: $name'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // On mobile, skip DropTarget — drag-and-drop is desktop-only
    if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) {
      return widget.child;
    }

    return DropTarget(
      onDragEntered: (details) {
        setState(() => _isDragging = true);
      },
      onDragExited: (details) {
        setState(() => _isDragging = false);
      },
      onDragDone: (details) async {
        setState(() => _isDragging = false);
        await _handleDroppedFiles([details]);
      },
      child: Stack(
        children: [
          widget.child,

          // Drag overlay
          if (_isDragging)
            Positioned.fill(
              child: AnimatedOpacity(
                opacity: _isDragging ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: Container(
                  color: Colors.black.withValues(alpha: 0.85),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Animated icon container
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 1.0, end: 1.1),
                          duration: const Duration(milliseconds: 600),
                          curve: Curves.easeInOut,
                          builder: (context, scale, child) {
                            return Transform.scale(
                              scale: scale,
                              child: child,
                            );
                          },
                          child: Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(
                              color:
                                  AppColors.primaryRed.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(70),
                              border: Border.all(
                                color: AppColors.primaryRed,
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primaryRed
                                      .withValues(alpha: 0.3),
                                  blurRadius: 30,
                                  spreadRadius: 5,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.file_download_rounded,
                              size: 70,
                              color: AppColors.primaryRed,
                            ),
                          ),
                        ),

                        const SizedBox(height: 32),

                        const Text(
                          'Drop files here',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          'Video • Audio • Subtitles',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 16,
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Supported formats
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildFormatChip('MP4'),
                              _buildFormatChip('MKV'),
                              _buildFormatChip('MP3'),
                              _buildFormatChip('SRT'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFormatChip(String label) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primaryRed.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: AppColors.primaryRed.withValues(alpha: 0.5),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
