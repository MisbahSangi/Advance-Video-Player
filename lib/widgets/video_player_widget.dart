import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:provider/provider.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:file_picker/file_picker.dart';
import 'drag_drop_overlay.dart';

import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import '../providers/pip_provider.dart';
import '../providers/cast_provider.dart';
import '../providers/history_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/equalizer_provider.dart';
import '../theme/app_theme.dart';
import '../screens/file_browser_screen.dart';
import 'player/modern_video_controls.dart';
import 'playlist_panel.dart';
import 'osd_overlay.dart';
import 'video_filter_dialog.dart';
import 'media_info_dialog.dart';
import 'sync_dialog.dart';
import 'subtitle_style_dialog.dart';
import 'enhanced_network_stream_dialog.dart';
import 'audio_track_dialog.dart';
import 'subtitle_track_dialog.dart';
import 'continue_watching_dialog.dart';
import 'hotkey_settings_dialog.dart';
import 'bookmarks_dialog.dart';
import 'go_to_time_dialog.dart';
import 'pip_controls.dart';
import 'equalizer_dialog.dart';
import 'cast_dialog.dart';
import 'theme_selector_dialog.dart';
import 'subtitle_download_dialog.dart';
import 'burst_screenshot_dialog.dart';
import 'video_clip_dialog.dart';
import 'audio_visualizer.dart';
import 'control_bar_settings_dialog.dart';
import 'common/dialog_animations.dart';
import 'player/chapter_list_dialog.dart';
import '../services/gesture_service.dart';
import '../utils/responsive.dart';
import '../services/touch_gesture_service.dart';
import 'settings_sheet.dart';
import 'package:screen_brightness/screen_brightness.dart';
import '../services/android_media_notification_service.dart';
import 'native_video_fallback.dart';

class VideoPlayerWidget extends StatefulWidget {
  const VideoPlayerWidget({super.key});

  /// Static scaffold key so external code (e.g. keyboard handler) can open the endDrawer
  static final GlobalKey<ScaffoldState> scaffoldKey =
      GlobalKey<ScaffoldState>();

  @override
  State<VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<VideoPlayerWidget> {
  bool _showControls = true;
  Timer? _hideTimer;

  // OSD State
  bool _osdVisible = false;
  IconData _osdIcon = Icons.volume_up;
  String? _osdText;
  double? _osdProgress;
  Timer? _osdTimer;

  // Watch time tracking
  Timer? _watchTimeTimer;
  String? _lastTrackedMedia;
  bool _appliedDefaultSettings = false;
  String? _lastResumedMedia;

  // Cursor auto-hide for fullscreen
  bool _cursorVisible = true;
  Timer? _cursorTimer;

  // Mouse gesture controls
  final GestureService _gestureService = GestureService();
  bool _isRightDragging = false;
  List<Offset> _gestureTrail = [];

  // Touch gesture controls
  final TouchGestureService _touchGestureService = TouchGestureService();
  bool _showGestureOverlay = false;
  String _gestureOverlayText = '';
  IconData _gestureOverlayIcon = Icons.volume_up;
  double? _gestureOverlayProgress;
  double _currentBrightness = 0.5;
  double _gestureStartVolume = 0;
  double _gestureStartBrightness = 0.5;

  bool _mediaNotificationAttached = false;

  // Equalizer wired flag
  // (wired in initState via _wireEqualizer)

  @override
  void initState() {
    super.initState();
    _startHideTimer();
    _startWatchTimeTracker();
    _wireEqualizer();
  }

  /// Connect equalizer provider's filter output to MPV's audio filters
  void _wireEqualizer() {
    final eq = context.read<EqualizerProvider>();
    final player = context.read<PlayerProvider>();
    eq.onFilterChanged = (filterString) {
      debugPrint('EQ onFilterChanged called: "$filterString"');
      player.applyAudioFilter(filterString);
    };
    // Do NOT apply EQ on startup — only apply when user explicitly changes settings.
    // Applying filters at init can kill audio if the filter syntax is rejected by MPV.
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _osdTimer?.cancel();
    _watchTimeTimer?.cancel();
    _cursorTimer?.cancel();
    super.dispose();
  }

  Future<void> _initBrightness() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        _currentBrightness = await ScreenBrightness().application;
      } catch (_) {
        _currentBrightness = 0.5;
      }
    }
  }

  void _handleTouchGesture(TouchGestureResult result) {
    final player = context.read<PlayerProvider>();

    switch (result.type) {
      case TouchGestureType.volumeUp:
      case TouchGestureType.volumeDown:
        final newVol = (_gestureStartVolume +
                (result.type == TouchGestureType.volumeUp
                    ? result.value
                    : -result.value))
            .clamp(0.0, 100.0);
        player.setVolume(newVol);
        setState(() {
          _showGestureOverlay = true;
          _gestureOverlayIcon = newVol > 50
              ? Icons.volume_up
              : newVol > 0
                  ? Icons.volume_down
                  : Icons.volume_off;
          _gestureOverlayText = '${newVol.toInt()}%';
          _gestureOverlayProgress = newVol / 100.0;
        });
        break;

      case TouchGestureType.brightnessUp:
      case TouchGestureType.brightnessDown:
        final newBrightness = (_gestureStartBrightness +
                (result.type == TouchGestureType.brightnessUp
                    ? result.value
                    : -result.value))
            .clamp(0.0, 1.0);
        _currentBrightness = newBrightness;
        try {
          ScreenBrightness().setApplicationScreenBrightness(newBrightness);
        } catch (_) {}
        setState(() {
          _showGestureOverlay = true;
          _gestureOverlayIcon = newBrightness > 0.5
              ? Icons.brightness_high
              : Icons.brightness_low;
          _gestureOverlayText = '${(newBrightness * 100).toInt()}%';
          _gestureOverlayProgress = newBrightness;
        });
        break;

      case TouchGestureType.seekForward:
      case TouchGestureType.seekBackward:
        setState(() {
          _showGestureOverlay = true;
          _gestureOverlayIcon = result.type == TouchGestureType.seekForward
              ? Icons.fast_forward
              : Icons.fast_rewind;
          final seconds = result.value.toInt();
          _gestureOverlayText = result.type == TouchGestureType.seekForward
              ? '+${seconds}s'
              : '-${seconds}s';
          _gestureOverlayProgress = null;
        });
        break;

      case TouchGestureType.none:
        break;
    }
  }

  void _startWatchTimeTracker() {
    _watchTimeTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      final player = context.read<PlayerProvider>();
      final history = context.read<HistoryProvider>();
      final settings = context.read<SettingsProvider>();

      if (player.isPlaying && player.currentMediaUri != null) {
        // Track watch time (10 seconds per tick)
        history.addWatchTime(const Duration(seconds: 10));

        // Track play count on first detection of new media
        if (_lastTrackedMedia != player.currentMediaUri) {
          _lastTrackedMedia = player.currentMediaUri;
          history.incrementPlayCount(player.currentMediaUri!);
        }

        // Update watch history list with current progress
        history.updateProgress(
          path: player.currentMediaUri!,
          name: player.currentMediaName ?? 'Unknown',
          position: player.position,
          duration: player.duration,
        );

        // Save position periodically for resume
        if (settings.rememberPosition) {
          player.saveCurrentPosition();
        }
      }

      // Apply default settings once
      if (!_appliedDefaultSettings) {
        _appliedDefaultSettings = true;
        player.setVolume(settings.defaultVolume);
      }

      // Auto-resume position for newly opened media
      if (settings.rememberPosition &&
          player.currentMediaUri != null &&
          _lastResumedMedia != player.currentMediaUri &&
          player.isPlaying &&
          player.position.inSeconds < 3) {
        _lastResumedMedia = player.currentMediaUri;
        player.getSavedPosition(player.currentMediaUri!).then((pos) {
          if (pos != null && mounted) {
            player.seekTo(pos);
          }
        });
      }

      if (Platform.isAndroid || Platform.isIOS) {
        if (!_mediaNotificationAttached) {
          final stream = AndroidMediaNotificationService.instance.actionStream;
          if (stream != null) {
            stream.listen((action) {
              if (!mounted) return;
              final p = context.read<PlayerProvider>();
              final pl = context.read<PlaylistProvider>();
              switch (action) {
                case AppMediaAction.play:
                case AppMediaAction.pause:
                  p.playPause();
                  break;
                case AppMediaAction.next:
                  pl.next();
                  if (pl.currentItem != null) p.openFile(pl.currentItem!.path);
                  break;
                case AppMediaAction.previous:
                  pl.previous();
                  if (pl.currentItem != null) p.openFile(pl.currentItem!.path);
                  break;
                case AppMediaAction.stop:
                  p.stop();
                  break;
              }
            });
            _mediaNotificationAttached = true;
          }
        }

        if (player.currentMediaUri != null) {
          AndroidMediaNotificationService.instance.updateMediaInfo(
            title: player.currentMediaName ?? 'Unknown',
            isPlaying: player.isPlaying,
            duration: player.duration,
            position: player.position,
          );
        }
      }
    });
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && context.read<PlayerProvider>().isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _triggerOSD(IconData icon, String text, {double? progress}) {
    setState(() {
      _osdVisible = true;
      _osdIcon = icon;
      _osdText = text;
      _osdProgress = progress;
    });
    _osdTimer?.cancel();
    _osdTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _osdVisible = false);
    });
  }

  void _showControlsAndResetTimer() {
    setState(() {
      _showControls = true;
      _cursorVisible = true;
    });
    _startHideTimer();
    _startCursorHideTimer();
  }

  void _startCursorHideTimer() {
    _cursorTimer?.cancel();
    final player = context.read<PlayerProvider>();
    if (player.isFullscreen && player.isPlaying) {
      _cursorTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _cursorVisible = false);
      });
    }
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
      if (_showControls) _startHideTimer();
    });
  }

  void _openPlaylist() {
    if (Platform.isAndroid || Platform.isIOS) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(
              title: const Text('Playlist'),
              backgroundColor: AppColors.background(context),
            ),
            body: const PlaylistPanel(),
          ),
        ),
      );
    } else {
      VideoPlayerWidget.scaffoldKey.currentState?.openEndDrawer();
    }
  }

  // ✅ Allows both video and audio files
  Future<void> _openFile() async {
    // On Android/iOS, use the custom file browser (VLC-style)
    if (Platform.isAndroid || Platform.isIOS) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const FileBrowserScreen()),
      );
      return;
    }

    // Desktop: use system file picker
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        // Video formats
        'mp4', 'mkv', 'avi', 'mov', 'wmv', 'flv', 'webm', 'm4v',
        'mpg', 'mpeg', '3gp', 'ts', 'mts', 'm2ts', 'vob', 'ogv',
        // Audio formats
        'mp3', 'flac', 'wav', 'aac', 'ogg', 'm4a', 'wma', 'opus',
        'aiff', 'ape', 'alac',
      ],
      allowMultiple: true,
    );

    if (result != null && result.files.isNotEmpty && mounted) {
      final file = result.files.first;
      if (file.path != null) {
        context.read<PlaylistProvider>().addFile(file.path!, file.name);
        context.read<PlayerProvider>().openFile(file.path!);

        // Add all files if multiple selected
        for (int i = 1; i < result.files.length; i++) {
          final f = result.files[i];
          if (f.path != null) {
            context.read<PlaylistProvider>().addFile(f.path!, f.name);
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // ── Only select specific booleans at the top level ──
    // This avoids rebuilding the entire tree on every PlayerProvider tick (250ms).
    final isPiP = context.select<PiPProvider, bool>((p) => p.isPiPMode);
    final isFullscreen =
        context.select<PlayerProvider, bool>((p) => p.isFullscreen);

    // PiP Mode
    if (isPiP) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Consumer<PlayerProvider>(
              builder: (context, player, _) => Center(
                child: Video(
                  controller: player.videoController,
                  controls: NoVideoControls,
                  fit: BoxFit.contain,
                  subtitleViewConfiguration: _buildSubtitleConfig(),
                ),
              ),
            ),
            const PiPControls(),
          ],
        ),
      );
    }

    // Normal Mode
    return DragDropOverlay(
        child: Scaffold(
      key: VideoPlayerWidget.scaffoldKey,
      backgroundColor: Colors.black,
      drawerScrimColor: Colors.black38,
      endDrawer: Drawer(
        width: MediaQuery.of(context).size.width > 400
            ? 360
            : MediaQuery.of(context).size.width * 0.85,
        backgroundColor: AppColors.card(context).withValues(alpha: 0.85),
        child: const PlaylistPanel(),
      ),
      body: MouseRegion(
        cursor: (!_cursorVisible && isFullscreen)
            ? SystemMouseCursors.none
            : SystemMouseCursors.basic,
        child: Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              _showControlsAndResetTimer();
              final p = context.read<PlayerProvider>();
              final delta = event.scrollDelta.dy;
              if (delta < 0) {
                final newVol = (p.volume + 5).clamp(0.0, 100.0);
                p.setVolume(newVol);
                _triggerOSD(Icons.volume_up, '${newVol.toInt()}%',
                    progress: newVol / 100.0);
              } else {
                final newVol = (p.volume - 5).clamp(0.0, 100.0);
                p.setVolume(newVol);
                _triggerOSD(Icons.volume_down, '${newVol.toInt()}%',
                    progress: newVol / 100.0);
              }
            }
          },
          onPointerDown: (event) {
            if (Platform.isAndroid || Platform.isIOS) {
              // Single finger touch - start gesture tracking
              if (event.buttons == 0 || event.buttons == kPrimaryButton) {
                final player = context.read<PlayerProvider>();
                _gestureStartVolume = player.volume;
                _initBrightness();
                _gestureStartBrightness = _currentBrightness;
                _touchGestureService.start(
                  event.localPosition,
                  MediaQuery.of(context).size,
                );
              }
            } else {
              // Right-click down - start gesture tracking
              if (event.buttons == kSecondaryMouseButton) {
                _gestureService.startGesture(event.localPosition);
                setState(() {
                  _isRightDragging = false;
                  _gestureTrail = [event.localPosition];
                });
              }
            }
          },
          onPointerMove: (event) {
            if ((Platform.isAndroid || Platform.isIOS) &&
                _touchGestureService.isActive) {
              final result = _touchGestureService.update(event.localPosition);
              if (result != null) {
                _handleTouchGesture(result);
              }
            } else {
              // Right-click drag - collect gesture trail
              if (event.buttons == kSecondaryMouseButton &&
                  _gestureService.isTracking) {
                _gestureService.addPoint(event.localPosition);
                final trail = _gestureService.points;
                // Mark as dragging once moved enough
                if (!_isRightDragging && trail.length > 5) {
                  _isRightDragging = true;
                }
                setState(() {
                  _gestureTrail = List.of(trail);
                });
              }
            }
          },
          onPointerUp: (event) {
            if ((Platform.isAndroid || Platform.isIOS) &&
                _touchGestureService.isActive) {
              if (_touchGestureService.cumulativeHorizontalDelta.abs() > 30.0) {
                final totalDx = _touchGestureService.cumulativeHorizontalDelta;
                final seekSeconds = (totalDx * 0.1).clamp(-120.0, 120.0);
                if (seekSeconds.abs() > 1) {
                  context
                      .read<PlayerProvider>()
                      .seekRelative(Duration(seconds: seekSeconds.toInt()));
                }
              }

              _touchGestureService.end();
              // Hide gesture overlay after short delay
              Future.delayed(const Duration(milliseconds: 500), () {
                if (mounted) setState(() => _showGestureOverlay = false);
              });
            } else if (_gestureService.isTracking) {
              if (_isRightDragging) {
                // Complete gesture
                final result = _gestureService.endGesture();
                if (result.action != GestureAction.none) {
                  _executeGestureAction(result);
                }
              } else {
                // Was just a right-click (no drag) — show context menu
                _gestureService.cancel();
                _showContextMenu(context, event.position);
              }
              setState(() {
                _isRightDragging = false;
                _gestureTrail = [];
              });
            }
          },
          child: MouseRegion(
            onHover: (_) => _showControlsAndResetTimer(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleControls,
              onDoubleTapDown: (details) {
                if (Platform.isAndroid || Platform.isIOS) {
                  final screenWidth = MediaQuery.of(context).size.width;
                  final tapX = details.localPosition.dx;
                  if (tapX < screenWidth * 0.35) {
                    final player = context.read<PlayerProvider>();
                    player.seekRelative(const Duration(seconds: -10));
                    _triggerOSD(Icons.fast_rewind, '-10s');
                  } else if (tapX > screenWidth * 0.65) {
                    final player = context.read<PlayerProvider>();
                    player.seekRelative(const Duration(seconds: 10));
                    _triggerOSD(Icons.fast_forward, '+10s');
                  } else {
                    final p = context.read<PlayerProvider>();
                    p.playPause();
                  }
                } else {
                  final p = context.read<PlayerProvider>();
                  p.setFullscreen(!p.isFullscreen);
                  _triggerOSD(
                    p.isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                    p.isFullscreen ? 'Exit Fullscreen' : 'Fullscreen',
                  );
                }
              },
              onLongPress: () {
                // Long-press disabled on mobile — ⋮ button in control bar replaces this
              },
              child: Stack(
                children: [
                  // Video Layer – rebuilds when video/playlist/subtitle settings change
                  Consumer3<PlayerProvider, PlaylistProvider, SettingsProvider>(
                    builder: (context, player, playlist, settings, _) =>
                        _buildVideoLayer(player, playlist),
                  ),

                  // Buffering Indicator – only rebuilds when isBuffering changes
                  Selector<PlayerProvider, bool>(
                    selector: (_, p) => p.isBuffering,
                    builder: (context, isBuffering, _) {
                      if (!isBuffering) return const SizedBox.shrink();
                      return Center(
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 40,
                                height: 40,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Buffering...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  // Stream Error Overlay – only rebuilds when streamError changes
                  Selector<PlayerProvider, String?>(
                    selector: (_, p) => p.streamError,
                    builder: (context, streamError, _) {
                      if (streamError == null) return const SizedBox.shrink();
                      return Center(
                        child: Container(
                          margin: const EdgeInsets.all(32),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 48,
                                color: AppColors.error.withValues(alpha: 0.8),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Stream Error',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                streamError,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 13,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: () => context
                                        .read<PlayerProvider>()
                                        .retryStream(),
                                    icon: const Icon(Icons.refresh, size: 18),
                                    label: const Text('Retry'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.primaryRed,
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  OutlinedButton(
                                    onPressed: () => context
                                        .read<PlayerProvider>()
                                        .clearStreamError(),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(
                                          color: Colors.white54),
                                    ),
                                    child: const Text('Dismiss'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  // OSD Overlay – driven by local state only, no provider watch
                  OSDOverlay(
                    icon: _osdIcon,
                    text: _osdText,
                    isVisible: _osdVisible,
                    progress: _osdProgress,
                  ),

                  // Native fallback banner (Android only — HEVC 10-bit black screen)
                  if (Platform.isAndroid)
                    Selector<PlayerProvider, bool>(
                      selector: (_, p) => p.nativeFallbackNeeded,
                      builder: (context, needed, _) {
                        if (!needed) return const SizedBox.shrink();
                        return Positioned(
                          top: 60,
                          left: 16,
                          right: 16,
                          child: Material(
                            color: Colors.transparent,
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade900
                                    .withValues(alpha: 0.95),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.4),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.warning_amber,
                                      color: Colors.white, size: 22),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text(
                                      'Video not displaying? Switch to native player.',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 13),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: () {
                                      final player =
                                          context.read<PlayerProvider>();
                                      final uri = player.androidCurrentMediaUri;
                                      final pos = player.position;
                                      if (uri != null) {
                                        player.pause();
                                        player.dismissNativeFallback();
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => NativeVideoFallback(
                                              filePath: uri,
                                              startPosition: pos,
                                              onClose: () =>
                                                  Navigator.of(context).pop(),
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    style: TextButton.styleFrom(
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.2),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 6),
                                    ),
                                    child: const Text('SWITCH',
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12)),
                                  ),
                                  const SizedBox(width: 4),
                                  GestureDetector(
                                    onTap: () => context
                                        .read<PlayerProvider>()
                                        .dismissNativeFallback(),
                                    child: const Icon(Icons.close,
                                        color: Colors.white70, size: 18),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                  // Cast Indicator – only rebuilds when cast state changes
                  Consumer<CastProvider>(
                    builder: (context, castProvider, _) {
                      if (!castProvider.isConnected) {
                        return const SizedBox.shrink();
                      }
                      return Positioned(
                        top: 16,
                        right: 16,
                        child: _buildCastIndicator(castProvider),
                      );
                    },
                  ),

                  // Mobile Title Bar — shows video title at top on Android/iOS
                  if (!Platform.isWindows &&
                      !Platform.isLinux &&
                      !Platform.isMacOS)
                    _buildMobileTitleBar(),

                  // Modern Controls Overlay
                  ModernVideoControls(
                    isVisible: _showControls,
                    onToggleVisibility: _toggleControls,
                    onOpenPlaylist: _openPlaylist,
                    onMoreMenu: (Platform.isAndroid || Platform.isIOS)
                        ? () => _showMobileMoreMenu(context)
                        : null,
                  ),

                  // Gesture Trail Overlay
                  if (_isRightDragging && _gestureTrail.length > 2)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _GestureTrailPainter(
                            points: _gestureTrail,
                          ),
                        ),
                      ),
                    ),

                  // Touch Gesture Overlay (mobile only)
                  if (_showGestureOverlay &&
                      (Platform.isAndroid || Platform.isIOS))
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 16),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(_gestureOverlayIcon,
                                color: Colors.white, size: 36),
                            const SizedBox(height: 8),
                            Text(
                              _gestureOverlayText,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            if (_gestureOverlayProgress != null) ...[
                              const SizedBox(height: 8),
                              SizedBox(
                                width: 120,
                                child: LinearProgressIndicator(
                                  value: _gestureOverlayProgress,
                                  backgroundColor: Colors.white24,
                                  valueColor: const AlwaysStoppedAnimation(
                                      Colors.white),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
  }

  /// Build SubtitleViewConfiguration from user settings
  SubtitleViewConfiguration _buildSubtitleConfig() {
    final settings = context.read<SettingsProvider>();
    return SubtitleViewConfiguration(
      style: TextStyle(
        height: 1.4,
        fontSize: settings.subtitleSize,
        letterSpacing: 0.0,
        wordSpacing: 0.0,
        color: settings.subtitleColor,
        fontWeight: settings.subtitleBold ? FontWeight.bold : FontWeight.normal,
        fontStyle:
            settings.subtitleItalic ? FontStyle.italic : FontStyle.normal,
        backgroundColor: settings.subtitleBackgroundOpacity > 0
            ? settings.subtitleBackgroundColor
                .withValues(alpha: settings.subtitleBackgroundOpacity)
            : Colors.transparent,
        shadows: settings.subtitleOutline
            ? [
                Shadow(
                    offset: const Offset(1, 1),
                    blurRadius: 3,
                    color: settings.subtitleOutlineColor),
                Shadow(
                    offset: const Offset(-1, -1),
                    blurRadius: 3,
                    color: settings.subtitleOutlineColor),
                Shadow(
                    offset: const Offset(1, -1),
                    blurRadius: 3,
                    color: settings.subtitleOutlineColor),
                Shadow(
                    offset: const Offset(-1, 1),
                    blurRadius: 3,
                    color: settings.subtitleOutlineColor),
              ]
            : null,
      ),
      textAlign: TextAlign.center,
      padding: EdgeInsets.fromLTRB(
        16.0,
        0.0,
        16.0,
        // Position: 100 = near bottom (24px), 50 = middle, 0 = top
        (settings.subtitlePosition / 100.0 * 200.0).clamp(24.0, 400.0),
      ),
    );
  }

  Widget _buildVideoLayer(PlayerProvider player, PlaylistProvider playlist) {
    final hasMedia =
        player.duration.inMilliseconds > 0 || playlist.currentItem != null;

    if (!hasMedia) {
      return _buildEmptyState();
    }

    // Audio-only detection: has media but no video dimensions
    // Don't show visualizer while buffering (e.g. IPTV streams still loading)
    final isAudioOnly = player.videoWidth == null || player.videoWidth == 0;

    if (isAudioOnly) {
      if (player.isBuffering) {
        return const SizedBox.expand(
          child: ColoredBox(color: Colors.black),
        );
      }
      return const AudioVisualizer();
    }

    // Build subtitle config from current settings (Consumer3 triggers rebuild)
    final subConfig = _buildSubtitleConfig();

    return Center(
      child: AspectRatio(
        aspectRatio: player.aspectRatio ?? 16 / 9,
        child: Video(
          controller: player.videoController,
          controls: NoVideoControls,
          fit: player.aspectRatio != null ? BoxFit.fill : BoxFit.contain,
          subtitleViewConfiguration: subConfig,
        ),
      ),
    );
  }

  /// Title bar shown at the top of the video on mobile (Android/iOS).
  /// Syncs visibility with the bottom controls.
  Widget _buildMobileTitleBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: AnimatedOpacity(
        opacity: _showControls ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        child: IgnorePointer(
          ignoring: !_showControls,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.7),
                  Colors.transparent,
                ],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    // Back button (exits fullscreen on mobile)
                    GestureDetector(
                      onTap: () {
                        final player = context.read<PlayerProvider>();
                        if (player.isFullscreen) {
                          player.setFullscreen(false);
                        }
                      },
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Video title
                    Expanded(
                      child: Selector<PlayerProvider, String?>(
                        selector: (_, p) => p.currentMediaName,
                        builder: (context, name, _) => Text(
                          name ?? 'No Media',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final iconSize = Responsive.isMobile(context) ? 80.0 : 120.0;
    final titleSize = Responsive.isMobile(context) ? 20.0 : 24.0;

    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon
            Container(
              width: iconSize,
              height: iconSize,
              decoration: BoxDecoration(
                color: AppColors.primaryRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(iconSize / 2),
                border: Border.all(
                  color: AppColors.primaryRed.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.movie_outlined,
                size: iconSize / 2,
                color: AppColors.primaryRed.withValues(alpha: 0.7),
              ),
            ),

            const SizedBox(height: 32),

            // Title
            Text(
              'No Video Loaded',
              style: TextStyle(
                color: Colors.white,
                fontSize: titleSize,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            // Subtitle
            Text(
              (Platform.isAndroid || Platform.isIOS)
                  ? 'Browse your storage to find\nand play video files'
                  : 'Drag & drop a video file here\nor click to open',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 14,
              ),
            ),

            const SizedBox(height: 32),

            // Buttons
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ElevatedButton.icon(
                  onPressed: _openFile,
                  icon: Icon((Platform.isAndroid || Platform.isIOS)
                      ? Icons.folder
                      : Icons.folder_open),
                  label: Text((Platform.isAndroid || Platform.isIOS)
                      ? 'Browse Files'
                      : 'Open File'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 16),
                  ),
                ),
                const SizedBox(width: 16),
                OutlinedButton.icon(
                  onPressed: () => _showNetworkStreamDialog(context),
                  icon: const Icon(Icons.link),
                  label: const Text('Open URL'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 16),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showNetworkStreamDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black38,
      builder: (_) => const EnhancedNetworkStreamDialog(),
    );
  }

  Widget _buildCastIndicator(CastProvider castProvider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cast_connected, color: AppColors.success, size: 16),
          const SizedBox(width: 8),
          Text(
            castProvider.connectedDevice?.name ?? 'Connected',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }

  String _getAspectLabel(double? ratio) {
    if (ratio == null) return 'Auto';
    if ((ratio - 16 / 9).abs() < 0.01) return '16:9';
    if ((ratio - 4 / 3).abs() < 0.01) return '4:3';
    if ((ratio - 21 / 9).abs() < 0.01) return '21:9';
    if ((ratio - 1.0).abs() < 0.01) return '1:1';
    if ((ratio - 2.35).abs() < 0.02) return '2.35:1';
    return 'Custom';
  }

  double? _nextAspectRatio(double? current) {
    // Cycle: Auto → 16:9 → 4:3 → 21:9 → 1:1 → 2.35:1 → Auto
    if (current == null) return 16 / 9;
    if ((current - 16 / 9).abs() < 0.01) return 4 / 3;
    if ((current - 4 / 3).abs() < 0.01) return 21 / 9;
    if ((current - 21 / 9).abs() < 0.01) return 1.0;
    if ((current - 1.0).abs() < 0.01) return 2.35;
    return null; // Back to Auto
  }

  void _showContextMenu(BuildContext context, Offset position) {
    if (Platform.isAndroid || Platform.isIOS) {
      _showMobileMenu(context);
      return;
    }

    final player = context.read<PlayerProvider>();
    final pipProvider = context.read<PiPProvider>();
    final castProvider = context.read<CastProvider>();

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
          position.dx, position.dy, position.dx, position.dy),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: AppColors.dialog(context),
      items: [
        // File Operations
        _buildContextMenuItem('open_file', Icons.folder_open, 'Open File'),
        _buildContextMenuItem('open_url', Icons.link, 'Open URL'),
        const PopupMenuDivider(),

        // Track Selection
        _buildContextMenuItem('audio', Icons.audiotrack, 'Audio Track'),
        _buildContextMenuItem('subtitles', Icons.subtitles, 'Subtitles'),
        _buildContextMenuItem(
            'download_sub', Icons.download, 'Download Subtitles'),
        _buildContextMenuItem('equalizer', Icons.equalizer, 'Equalizer'),
        const PopupMenuDivider(),

        // Video Adjustments
        _buildContextMenuItem('filters', Icons.tune, 'Video Filters'),
        _buildContextMenuItem('sync', Icons.sync, 'A/V Sync'),
        _buildContextMenuItem('sub_style', Icons.format_size, 'Subtitle Style'),
        _buildContextMenuItem(
          'aspect',
          Icons.aspect_ratio,
          'Aspect:  ${_getAspectLabel(player.aspectRatio)}',
        ),
        const PopupMenuDivider(),

        // Theme & Extras
        _buildContextMenuItem('theme', Icons.palette, 'Theme'),
        _buildContextMenuItem(
          'always_on_top',
          player.isAlwaysOnTop ? Icons.push_pin : Icons.push_pin_outlined,
          player.isAlwaysOnTop ? 'Unpin from Top' : 'Always on Top',
        ),
        _buildContextMenuItem(
          'cast',
          castProvider.isConnected ? Icons.cast_connected : Icons.cast,
          castProvider.isConnected ? 'Casting...' : 'Cast',
        ),
        _buildContextMenuItem(
          'pip',
          Icons.picture_in_picture,
          pipProvider.isPiPMode ? 'Exit Mini Player' : 'Mini Player',
        ),
        _buildContextMenuItem('shortcuts', Icons.keyboard, 'Shortcuts'),
        _buildContextMenuItem('bookmarks', Icons.bookmark, 'Bookmarks'),
        _buildContextMenuItem('chapters', Icons.list_alt, 'Chapters'),
        _buildContextMenuItem('continue', Icons.history, 'Continue Watching'),
        const PopupMenuDivider(),

        // Info & Actions
        _buildContextMenuItem('screenshot', Icons.camera_alt, 'Screenshot'),
        _buildContextMenuItem(
            'burst_screenshot', Icons.burst_mode, 'Burst Screenshots'),
        _buildContextMenuItem('clip', Icons.content_cut, 'Export Clip'),
        _buildContextMenuItem('go_to_time', Icons.access_time, 'Go to Time'),
        _buildContextMenuItem('playlist', Icons.playlist_play, 'Playlist'),
        _buildContextMenuItem(
            'control_bar', Icons.video_settings, 'Control Bar'),
        _buildContextMenuItem('info', Icons.info_outline, 'Media Info'),
      ],
    ).then((value) {
      if (value == null || !mounted) return;
      _handleContextMenuAction(value);
    });
  }

  void _showMobileMoreMenu(BuildContext context) {
    final castProvider = context.read<CastProvider>();

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: Colors.transparent,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeIn,
              )),
              child: SafeArea(
                child: Container(
                  width: 280,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.dialog(ctx),
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 20,
                        offset: const Offset(-4, 0),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Header
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                        child: Row(
                          children: [
                            const Icon(Icons.more_vert,
                                color: AppColors.primaryRed),
                            const SizedBox(width: 8),
                            const Text(
                              'More Options',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => Navigator.pop(ctx),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      // Scrollable menu items
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            _moreMenuItem(
                              ctx,
                              Icons.folder_open,
                              'Open File',
                              () => _openFile(),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.link,
                              'Open URL',
                              () => _handleContextMenuAction('open_url'),
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            _moreMenuItem(
                              ctx,
                              Icons.audiotrack,
                              'Audio Track',
                              () => _handleContextMenuAction('audio'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.subtitles,
                              'Subtitles',
                              () => _handleContextMenuAction('subtitles'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.download,
                              'Download Subtitles',
                              () => _handleContextMenuAction('download_sub'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.format_size,
                              'Subtitle Style',
                              () => _handleContextMenuAction('sub_style'),
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            _moreMenuItem(
                              ctx,
                              Icons.equalizer,
                              'Equalizer',
                              () => _handleContextMenuAction('equalizer'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.tune,
                              'Video Filters',
                              () => _handleContextMenuAction('filters'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.sync,
                              'A/V Sync',
                              () => _handleContextMenuAction('sync'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.speed,
                              'Playback Speed',
                              () {
                                Navigator.pop(ctx);
                                _showSpeedSelector(context);
                              },
                              returnManually: true,
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            _moreMenuItem(
                              ctx,
                              Icons.list_alt,
                              'Chapters',
                              () => _handleContextMenuAction('chapters'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.bookmark,
                              'Bookmarks',
                              () => _handleContextMenuAction('bookmarks'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.playlist_play,
                              'Playlist',
                              () => _openPlaylist(),
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            _moreMenuItem(
                              ctx,
                              castProvider.isConnected
                                  ? Icons.cast_connected
                                  : Icons.cast,
                              castProvider.isConnected ? 'Casting...' : 'Cast',
                              () => _handleContextMenuAction('cast'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.camera_alt,
                              'Screenshot',
                              () {
                                Navigator.pop(ctx);
                                _takeScreenshot();
                              },
                              returnManually: true,
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.info_outline,
                              'Media Info',
                              () => _handleContextMenuAction('info'),
                            ),
                            _moreMenuItem(
                              ctx,
                              Icons.settings,
                              'Settings',
                              () {
                                Navigator.pop(ctx);
                                showModalBottomSheet(
                                  context: context,
                                  backgroundColor: Colors.transparent,
                                  barrierColor: Colors.black38,
                                  isScrollControlled: true,
                                  builder: (_) => const SettingsSheet(),
                                );
                              },
                              returnManually: true,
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
    );
  }

  Widget _moreMenuItem(
    BuildContext ctx,
    IconData icon,
    String title,
    VoidCallback onTap, {
    bool returnManually = false,
  }) {
    return ListTile(
      dense: true,
      leading: Icon(icon, size: 22, color: AppColors.textSecondaryC(context)),
      title: Text(title, style: const TextStyle(fontSize: 14)),
      onTap: () {
        if (!returnManually) Navigator.pop(ctx);
        onTap();
      },
    );
  }

  void _showMobileMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.dialog(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Menu items as ListTiles (bigger touch targets)
              ListTile(
                leading: const Icon(Icons.folder_open),
                title: const Text('Open File'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openFile();
                },
              ),
              ListTile(
                leading: const Icon(Icons.link),
                title: const Text('Open URL'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('open_url');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.audiotrack),
                title: const Text('Audio Track'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('audio');
                },
              ),
              ListTile(
                leading: const Icon(Icons.subtitles),
                title: const Text('Subtitles'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('subtitles');
                },
              ),
              ListTile(
                leading: const Icon(Icons.download),
                title: const Text('Download Subtitles'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('download_sub');
                },
              ),
              ListTile(
                leading: const Icon(Icons.equalizer),
                title: const Text('Equalizer'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('equalizer');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.tune),
                title: const Text('Video Filters'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('filters');
                },
              ),
              ListTile(
                leading: const Icon(Icons.sync),
                title: const Text('A/V Sync'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('sync');
                },
              ),
              ListTile(
                leading: const Icon(Icons.list_alt),
                title: const Text('Chapters'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('chapters');
                },
              ),
              ListTile(
                leading: const Icon(Icons.bookmark),
                title: const Text('Bookmarks'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('bookmarks');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.cast),
                title: const Text('Cast'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('cast');
                },
              ),
              ListTile(
                leading: const Icon(Icons.speed),
                title: const Text('Playback Speed'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSpeedSelector(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('Screenshot'),
                onTap: () {
                  Navigator.pop(ctx);
                  _takeScreenshot();
                },
              ),
              ListTile(
                leading: const Icon(Icons.playlist_play),
                title: const Text('Playlist'),
                onTap: () {
                  Navigator.pop(ctx);
                  _openPlaylist();
                },
              ),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('Media Info'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleContextMenuAction('info');
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _showSpeedSelector(BuildContext context) {
    final player = context.read<PlayerProvider>();
    final speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.dialog(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey[600],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Playback Speed',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            ...speeds.map((speed) => ListTile(
                  title: Text('${speed}x'),
                  trailing: player.playbackSpeed == speed
                      ? const Icon(Icons.check, color: Colors.green)
                      : null,
                  onTap: () {
                    player.setPlaybackSpeed(speed);
                    Navigator.pop(ctx);
                  },
                )),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildContextMenuItem(
      String value, IconData icon, String title) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondaryC(context)),
          const SizedBox(width: 12),
          Text(title),
        ],
      ),
    );
  }

  void _handleContextMenuAction(String value) {
    if (!mounted) return;

    final player = context.read<PlayerProvider>();
    final pipProvider = context.read<PiPProvider>();

    switch (value) {
      case 'open_file':
        _openFile();
        break;
      case 'open_url':
        DialogAnimations.showSlideUpDialog(
            context: context,
            builder: (_) => const EnhancedNetworkStreamDialog());
        break;
      case 'audio':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const AudioTrackDialog());
        break;
      case 'subtitles':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const SubtitleTrackDialog());
        break;
      case 'download_sub':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const SubtitleDownloadDialog());
        break;
      case 'equalizer':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const EqualizerDialog());
        break;
      case 'filters':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const VideoFilterDialog());
        break;
      case 'sync':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const SyncDialog());
        break;
      case 'sub_style':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const SubtitleStyleDialog());
        break;
      case 'aspect':
        player.setAspectRatio(_nextAspectRatio(player.aspectRatio));
        break;
      case 'always_on_top':
        player.toggleAlwaysOnTop();
        _triggerOSD(
          player.isAlwaysOnTop ? Icons.push_pin : Icons.push_pin_outlined,
          player.isAlwaysOnTop ? 'Always on Top: On' : 'Always on Top: Off',
        );
        break;
      case 'theme':
        DialogAnimations.showScaleDialog(
          context: context,
          builder: (_) => const ThemeSelectorDialog(),
        );
        break;
      case 'cast':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const CastDialog());
        break;
      case 'pip':
        pipProvider.togglePiP();
        break;
      case 'shortcuts':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const HotkeySettingsDialog());
        break;
      case 'bookmarks':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const BookmarksDialog());
        break;
      case 'chapters':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const ChapterListDialog());
        break;
      case 'continue':
        DialogAnimations.showSlideUpDialog(
            context: context, builder: (_) => const ContinueWatchingDialog());
        break;
      case 'screenshot':
        _takeScreenshot();
        break;
      case 'burst_screenshot':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const BurstScreenshotDialog());
        break;
      case 'clip':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const VideoClipDialog());
        break;
      case 'control_bar':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const ControlBarSettingsDialog());
        break;
      case 'go_to_time':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const GoToTimeDialog());
        break;
      case 'playlist':
        _openPlaylist();
        break;
      case 'info':
        DialogAnimations.showScaleDialog(
            context: context, builder: (_) => const MediaInfoDialog());
        break;
    }
  }

  Future<void> _takeScreenshot() async {
    final player = context.read<PlayerProvider>();
    final path = await player.takeScreenshot();

    if (path != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Screenshot saved:  $path'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  void _executeGestureAction(GestureResult result) {
    final player = context.read<PlayerProvider>();
    final playlist = context.read<PlaylistProvider>();

    switch (result.action) {
      case GestureAction.volumeUp:
        final newVol = (player.volume + 10).clamp(0.0, 100.0);
        player.setVolume(newVol);
        _triggerOSD(Icons.volume_up, '${newVol.toInt()}%',
            progress: newVol / 100.0);
        break;
      case GestureAction.volumeDown:
        final newVol = (player.volume - 10).clamp(0.0, 100.0);
        player.setVolume(newVol);
        _triggerOSD(Icons.volume_down, '${newVol.toInt()}%',
            progress: newVol / 100.0);
        break;
      case GestureAction.seekForward:
        player.seekRelative(const Duration(seconds: 10));
        _triggerOSD(Icons.fast_forward, '+10s');
        break;
      case GestureAction.seekBack:
        player.seekRelative(const Duration(seconds: -10));
        _triggerOSD(Icons.fast_rewind, '-10s');
        break;
      case GestureAction.loop:
        if (!player.hasLoopA) {
          player.setLoopA();
          _triggerOSD(Icons.loop, 'Loop A set');
        } else if (!player.hasFullLoop) {
          player.setLoopB();
          _triggerOSD(Icons.loop, 'Loop A-B active');
        } else {
          player.clearLoop();
          _triggerOSD(Icons.loop, 'Loop cleared');
        }
        break;
      case GestureAction.next:
        playlist.next();
        if (playlist.currentItem != null) {
          player.openFile(playlist.currentItem!.path);
          _triggerOSD(Icons.skip_next, 'Next Track');
        }
        break;
      case GestureAction.none:
        break;
    }
  }
}

/// Custom painter that draws the mouse gesture trail
class _GestureTrailPainter extends CustomPainter {
  final List<Offset> points;

  _GestureTrailPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Draw the trail with fading opacity and width
    for (int i = 1; i < points.length; i++) {
      final t = i / points.length;
      paint
        ..color = Color.lerp(
          Colors.white.withValues(alpha: 0.1),
          AppColors.primaryRed.withValues(alpha: 0.8),
          t,
        )!
        ..strokeWidth = 2.0 + t * 3.0;

      canvas.drawLine(points[i - 1], points[i], paint);
    }

    // Draw a dot at the end
    if (points.isNotEmpty) {
      final endPaint = Paint()
        ..color = AppColors.primaryRed
        ..style = PaintingStyle.fill;
      canvas.drawCircle(points.last, 6, endPaint);

      final glowPaint = Paint()
        ..color = AppColors.primaryRed.withValues(alpha: 0.3)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(points.last, 12, glowPaint);
    }
  }

  @override
  bool shouldRepaint(_GestureTrailPainter oldDelegate) => true;
}
