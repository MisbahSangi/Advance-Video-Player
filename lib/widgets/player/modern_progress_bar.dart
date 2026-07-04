import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/bookmark_provider.dart';
import '../../services/thumbnail_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';

class ModernProgressBar extends StatefulWidget {
  const ModernProgressBar({super.key});

  @override
  State<ModernProgressBar> createState() => _ModernProgressBarState();
}

class _ModernProgressBarState extends State<ModernProgressBar> {
  bool _isDragging = false;
  double _dragValue = 0.0;
  bool _isHovering = false;
  double _hoverPosition = 0.0;
  String? _hoverThumbnailPath;
  Duration _lastThumbnailRequest = Duration.zero;

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();

    final duration = player.duration;
    final position = player.position;
    final buffered = player.buffered;

    final progress = duration.inMilliseconds > 0
        ? position.inMilliseconds / duration.inMilliseconds
        : 0.0;

    final bufferProgress = duration.inMilliseconds > 0
        ? buffered.inMilliseconds / duration.inMilliseconds
        : 0.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Progress Bar
        SizedBox(
          height: Responsive.isMobile(context) ? 40 : 24,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;

              return MouseRegion(
                onEnter: (_) => setState(() => _isHovering = true),
                onExit: (_) => setState(() {
                  _isHovering = false;
                  _hoverThumbnailPath = null;
                }),
                onHover: (event) {
                  setState(() {
                    _hoverPosition =
                        (event.localPosition.dx / maxWidth).clamp(0.0, 1.0);
                  });
                  _requestHoverThumbnail(duration);
                },
                child: GestureDetector(
                  onHorizontalDragStart: (details) {
                    setState(() {
                      _isDragging = true;
                      _dragValue = progress;
                    });
                  },
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _dragValue =
                          (details.localPosition.dx / maxWidth).clamp(0.0, 1.0);
                    });
                  },
                  onHorizontalDragEnd: (details) {
                    final newPosition = Duration(
                      milliseconds:
                          (_dragValue * duration.inMilliseconds).toInt(),
                    );
                    player.seekTo(newPosition);
                    setState(() {
                      _isDragging = false;
                    });
                  },
                  onTapUp: (details) {
                    final tapProgress =
                        (details.localPosition.dx / maxWidth).clamp(0.0, 1.0);
                    final newPosition = Duration(
                      milliseconds:
                          (tapProgress * duration.inMilliseconds).toInt(),
                    );
                    player.seekTo(newPosition);
                  },
                  child: Container(
                    color: Colors.transparent,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        height: _isHovering || _isDragging
                            ? (Responsive.isMobile(context) ? 8 : 6)
                            : (Responsive.isMobile(context) ? 6 : 4),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Background Track
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),

                            // A-B Loop Range Highlight
                            if (player.hasFullLoop &&
                                duration.inMilliseconds > 0)
                              Positioned(
                                left: maxWidth *
                                    (player.loopA!.inMilliseconds /
                                            duration.inMilliseconds)
                                        .clamp(0.0, 1.0),
                                top: 0,
                                bottom: 0,
                                width: maxWidth *
                                    ((player.loopB!.inMilliseconds -
                                                player.loopA!.inMilliseconds) /
                                            duration.inMilliseconds)
                                        .clamp(0.0, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryRed
                                        .withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),

                            // Buffer Track
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: maxWidth * bufferProgress.clamp(0.0, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.4),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),

                            // Progress Track
                            Positioned(
                              left: 0,
                              top: 0,
                              bottom: 0,
                              width: maxWidth *
                                  (_isDragging ? _dragValue : progress)
                                      .clamp(0.0, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.primaryRed,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),

                            // Bookmark Markers
                            if (player.currentMediaUri != null &&
                                duration.inMilliseconds > 0)
                              ..._buildBookmarkMarkers(
                                  context, maxWidth, duration),

                            // Chapter Markers
                            if (player.hasChapters &&
                                duration.inMilliseconds > 0)
                              ..._buildChapterMarkers(
                                  context, maxWidth, duration),

                            // A-B Loop Point Markers
                            if (player.loopA != null &&
                                duration.inMilliseconds > 0)
                              Positioned(
                                left: (maxWidth *
                                        (player.loopA!.inMilliseconds /
                                                duration.inMilliseconds)
                                            .clamp(0.0, 1.0)) -
                                    4,
                                top: -5,
                                child: Container(
                                  width: 8,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: Colors.orange,
                                    borderRadius: BorderRadius.circular(2),
                                    boxShadow: [
                                      BoxShadow(
                                          color: Colors.orange
                                              .withValues(alpha: 0.5),
                                          blurRadius: 4)
                                    ],
                                  ),
                                  child: const Center(
                                      child: Text('A',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 6,
                                              fontWeight: FontWeight.bold))),
                                ),
                              ),
                            if (player.loopB != null &&
                                duration.inMilliseconds > 0)
                              Positioned(
                                left: (maxWidth *
                                        (player.loopB!.inMilliseconds /
                                                duration.inMilliseconds)
                                            .clamp(0.0, 1.0)) -
                                    4,
                                top: -5,
                                child: Container(
                                  width: 8,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: Colors.orange,
                                    borderRadius: BorderRadius.circular(2),
                                    boxShadow: [
                                      BoxShadow(
                                          color: Colors.orange
                                              .withValues(alpha: 0.5),
                                          blurRadius: 4)
                                    ],
                                  ),
                                  child: const Center(
                                      child: Text('B',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 6,
                                              fontWeight: FontWeight.bold))),
                                ),
                              ),

                            // Thumb
                            if (_isHovering || _isDragging)
                              Positioned(
                                left: (maxWidth *
                                        (_isDragging ? _dragValue : progress)
                                            .clamp(0.0, 1.0)) -
                                    6,
                                top: -3,
                                child: Container(
                                  width: Responsive.isMobile(context) ? 16 : 12,
                                  height:
                                      Responsive.isMobile(context) ? 16 : 12,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryRed,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppColors.primaryRed
                                            .withValues(alpha: 0.4),
                                        blurRadius: 4,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                            // Hover Thumbnail & Time Tooltip
                            if (_isHovering && !_isDragging)
                              Positioned(
                                left: (maxWidth * _hoverPosition - 75)
                                    .clamp(0.0, maxWidth - 150),
                                top: -(_hoverThumbnailPath != null
                                    ? 100.0
                                    : 28.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Thumbnail preview
                                    if (_hoverThumbnailPath != null)
                                      Container(
                                        width: 150,
                                        height: 84,
                                        margin:
                                            const EdgeInsets.only(bottom: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.black,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: AppColors.primaryRed
                                                .withValues(alpha: 0.6),
                                            width: 1.5,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.8),
                                              blurRadius: 8,
                                              spreadRadius: 2,
                                            ),
                                          ],
                                          image: DecorationImage(
                                            image: FileImage(
                                                File(_hoverThumbnailPath!)),
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                    // Time label
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.8),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        _formatDuration(
                                          Duration(
                                            milliseconds: (_hoverPosition *
                                                    duration.inMilliseconds)
                                                .toInt(),
                                          ),
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 4),

        // Time Display
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _formatDuration(
                _isDragging
                    ? Duration(
                        milliseconds:
                            (_dragValue * duration.inMilliseconds).toInt())
                    : position,
              ),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: Responsive.isMobile(context) ? 14.0 : 12.0,
                fontFamily: 'monospace',
              ),
            ),
            Text(
              _formatDuration(duration),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: Responsive.isMobile(context) ? 14.0 : 12.0,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _buildChapterMarkers(
      BuildContext context, double maxWidth, Duration duration) {
    final player = context.read<PlayerProvider>();
    final chapters = player.chapters;

    return chapters.where((ch) => ch.start.inMilliseconds > 0).map((chapter) {
      final pos = (chapter.start.inMilliseconds / duration.inMilliseconds)
          .clamp(0.0, 1.0);
      return Positioned(
        left: (maxWidth * pos) - 1,
        top: -2,
        child: Tooltip(
          message: '${chapter.title} (${chapter.formattedStart})',
          child: Container(
            width: 2,
            height: 10,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 2,
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildBookmarkMarkers(
      BuildContext context, double maxWidth, Duration duration) {
    final player = context.read<PlayerProvider>();
    final bookmarkProvider = context.read<BookmarkProvider>();
    final uri = player.currentMediaUri;
    if (uri == null) return [];

    final bookmarks = bookmarkProvider.bookmarksFor(uri);
    return bookmarks.map((bookmark) {
      final pos = (bookmark.position.inMilliseconds / duration.inMilliseconds)
          .clamp(0.0, 1.0);
      return Positioned(
        left: (maxWidth * pos) - 3,
        top: -3,
        child: Tooltip(
          message: bookmark.label,
          child: Container(
            width: 6,
            height: 12,
            decoration: BoxDecoration(
              color: Colors.amber,
              borderRadius: BorderRadius.circular(1),
              boxShadow: [
                BoxShadow(
                    color: Colors.amber.withValues(alpha: 0.6), blurRadius: 3),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  void _requestHoverThumbnail(Duration duration) {
    if (duration.inMilliseconds == 0) return;

    final hoverTime = Duration(
      milliseconds: (_hoverPosition * duration.inMilliseconds).toInt(),
    );

    // Only request a new thumbnail if the position changed by at least 1 second
    if ((hoverTime - _lastThumbnailRequest).abs() <
        const Duration(seconds: 1)) {
      return;
    }
    _lastThumbnailRequest = hoverTime;

    final player = context.read<PlayerProvider>();
    final mediaUri = player.currentMediaUri;
    if (mediaUri == null || player.isNetworkStream) return;

    final service = ThumbnailService.instance;
    if (!service.isFFmpegAvailable) return;

    service.generateSeekbarThumbnail(mediaUri, hoverTime).then((path) {
      if (mounted && _isHovering) {
        setState(() => _hoverThumbnailPath = path);
      }
    });
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}
