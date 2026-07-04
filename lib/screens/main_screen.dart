import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../providers/player_provider.dart';
import '../providers/playlist_provider.dart';
import 'file_browser_screen.dart';
import '../providers/hotkey_provider.dart';
import '../providers/pip_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/video_player_widget.dart';
import '../widgets/hotkey_settings_dialog.dart';
import '../widgets/go_to_time_dialog.dart';
import '../widgets/common/custom_title_bar.dart';
import '../widgets/common/splash_screen.dart';
import '../widgets/common/animated_icon_button.dart';
import '../widgets/common/android_back_handler.dart';
import '../widgets/audio_track_dialog.dart';
import '../widgets/subtitle_track_dialog.dart';
import '../widgets/equalizer_dialog.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/common/dialog_animations.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final FocusNode _focusNode = FocusNode();
  bool _isDragging = false;
  bool _showSplash = true;
  bool _wakelockActive = false;

  bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      // Listen for playback/fullscreen changes to update orientation (Android only)
      if (Platform.isAndroid || Platform.isIOS) {
        context.read<PlayerProvider>().addListener(_onPlayerChanged);
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    WakelockPlus.disable();
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        context.read<PlayerProvider>().removeListener(_onPlayerChanged);
      } catch (_) {}
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  /// Called when PlayerProvider changes — updates orientation on Android
  void _onPlayerChanged() {
    if (!mounted) return;
    if (Platform.isAndroid || Platform.isIOS) {
      _updateOrientation(context.read<PlayerProvider>());
    }
  }

  /// Keep screen awake while playing, disable when paused
  void _updateWakelock(bool isPlaying) {
    if (isPlaying && !_wakelockActive) {
      WakelockPlus.enable();
      _wakelockActive = true;
    } else if (!isPlaying && _wakelockActive) {
      WakelockPlus.disable();
      _wakelockActive = false;
    }
  }

  bool _isAudioOnly(PlayerProvider player) {
    return player.videoWidth == null || player.videoWidth == 0;
  }

  /// Call this when playback state changes
  void _updateOrientation(PlayerProvider player) {
    if (!Platform.isAndroid && !Platform.isIOS) return; // Desktop: do nothing

    if (player.isFullscreen) {
      // Fullscreen: force landscape
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      // Also hide system UI for true fullscreen
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else if (player.isPlaying && !_isAudioOnly(player)) {
      // Playing video (not fullscreen): prefer landscape but allow portrait
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
        DeviceOrientation.portraitUp,
      ]);
      // Show system UI
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      // Not playing or audio-only: allow all orientations
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Manage wakelock based on playback state
    final isPlaying = context.select<PlayerProvider, bool>((p) => p.isPlaying);
    final isFullscreen =
        context.select<PlayerProvider, bool>((p) => p.isFullscreen);
    _updateWakelock(isPlaying);

    return AndroidBackHandler(
      isPlaying: isPlaying,
      isFullscreen: isFullscreen,
      onExitFullscreen: () {
        context.read<PlayerProvider>().setFullscreen(false);
      },
      onPause: () {
        context.read<PlayerProvider>().playPause();
      },
      child: _wrapWithDropTarget(
        child: Focus(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _isDesktop
              ? (node, event) => _handleKeyEvent(event, context)
              : null,
          child: Stack(
            children: [
              Column(
                children: [
                  // Custom Title Bar — desktop only, hidden during fullscreen
                  if (_isDesktop &&
                      !context
                          .select<PlayerProvider, bool>((p) => p.isFullscreen))
                    CustomTitleBar(
                      actions: [
                        AnimatedIconButton(
                          icon: Icons.equalizer,
                          tooltip: 'Equalizer',
                          size: 18,
                          onPressed: () => DialogAnimations.showScaleDialog(
                            context: context,
                            builder: (_) => const EqualizerDialog(),
                          ),
                        ),
                        AnimatedIconButton(
                          icon: Icons.audiotrack,
                          tooltip: 'Audio Track',
                          size: 18,
                          onPressed: () => DialogAnimations.showScaleDialog(
                            context: context,
                            builder: (_) => const AudioTrackDialog(),
                          ),
                        ),
                        AnimatedIconButton(
                          icon: Icons.subtitles,
                          tooltip: 'Subtitles',
                          size: 18,
                          onPressed: () => DialogAnimations.showScaleDialog(
                            context: context,
                            builder: (_) => const SubtitleTrackDialog(),
                          ),
                        ),
                        AnimatedIconButton(
                          icon: Icons.settings,
                          tooltip: 'Settings',
                          size: 18,
                          onPressed: () => showModalBottomSheet(
                            context: context,
                            backgroundColor: Colors.transparent,
                            barrierColor: Colors.black38,
                            isScrollControlled: true,
                            builder: (_) => const SettingsSheet(),
                          ),
                        ),
                      ],
                    ),

                  // Main Content
                  Expanded(
                    child:
                        (Platform.isAndroid || Platform.isIOS) && !isFullscreen
                            ? const SafeArea(
                                child: Scaffold(
                                  backgroundColor: Colors.black,
                                  body: VideoPlayerWidget(),
                                ),
                              )
                            : const Scaffold(
                                backgroundColor: Colors.black,
                                body: VideoPlayerWidget(),
                              ),
                  ),
                ],
              ),

              // Drag Overlay — desktop only
              if (_isDragging && _isDesktop)
                Container(
                  color: Colors.black.withValues(alpha: 0.8),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.primaryRed.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.primaryRed,
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.file_download,
                            size: 64,
                            color: AppColors.primaryRed,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Drop files to add to playlist',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Video files will be added to your playlist',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Splash Screen Overlay
              if (_showSplash)
                SplashScreen(
                  onComplete: () {
                    if (mounted) setState(() => _showSplash = false);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Wraps child with DropTarget on desktop; passes through on mobile
  Widget _wrapWithDropTarget({required Widget child}) {
    if (!_isDesktop) return child;
    return DropTarget(
      onDragEntered: (_) => setState(() => _isDragging = true),
      onDragExited: (_) => setState(() => _isDragging = false),
      onDragDone: (detail) {
        setState(() => _isDragging = false);
        final paths = detail.files.map((e) => e.path).toList();
        if (paths.isNotEmpty) {
          final playlist = context.read<PlaylistProvider>();
          final player = context.read<PlayerProvider>();

          for (final path in paths) {
            final name = path.split('/').last.split('\\').last;
            playlist.addFile(path, name);
          }
          player.openFile(paths.first);
        }
      },
      child: child,
    );
  }

  KeyEventResult _handleKeyEvent(KeyEvent event, BuildContext context) {
    // Accept both initial press and held-key repeat for responsive shortcuts
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final player = context.read<PlayerProvider>();
    final playlist = context.read<PlaylistProvider>();
    final hotkeyProvider = context.read<HotkeyProvider>();
    final pipProvider = context.read<PiPProvider>();
    final keysPressed = HardwareKeyboard.instance.logicalKeysPressed;

    // Check for escape key to exit fullscreen
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (player.isFullscreen) {
        player.setFullscreen(false);
        return KeyEventResult.handled;
      }
    }

    final action = hotkeyProvider.getActionForEvent(event, keysPressed);
    if (action == null) return KeyEventResult.ignored;

    switch (action) {
      case PlayerAction.playPause:
        player.playPause();
        break;
      case PlayerAction.seekForward5:
        player.seekRelative(const Duration(seconds: 5));
        break;
      case PlayerAction.seekForward10:
        player.seekRelative(const Duration(seconds: 10));
        break;
      case PlayerAction.seekBackward5:
        player.seekRelative(const Duration(seconds: -5));
        break;
      case PlayerAction.seekBackward10:
        player.seekRelative(const Duration(seconds: -10));
        break;
      case PlayerAction.volumeUp:
        player.setVolume((player.volume + 5).clamp(0, 100));
        break;
      case PlayerAction.volumeDown:
        player.setVolume((player.volume - 5).clamp(0, 100));
        break;
      case PlayerAction.toggleMute:
        player.toggleMute();
        break;
      case PlayerAction.toggleFullscreen:
        player.setFullscreen(!player.isFullscreen);
        break;
      case PlayerAction.nextTrack:
        playlist.next();
        final item = playlist.currentItem;
        if (item != null) player.openFile(item.path);
        break;
      case PlayerAction.previousTrack:
        playlist.previous();
        final item = playlist.currentItem;
        if (item != null) player.openFile(item.path);
        break;
      case PlayerAction.toggleSubtitles:
        player.toggleSubtitles();
        break;
      case PlayerAction.togglePiP:
        pipProvider.togglePiP();
        break;
      case PlayerAction.speedUp:
        final speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
        final currentIndex = speeds.indexOf(player.playbackSpeed);
        if (currentIndex < speeds.length - 1) {
          player.setPlaybackSpeed(speeds[currentIndex + 1]);
        }
        break;
      case PlayerAction.speedDown:
        final speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
        final currentIndex = speeds.indexOf(player.playbackSpeed);
        if (currentIndex > 0) {
          player.setPlaybackSpeed(speeds[currentIndex - 1]);
        }
        break;
      case PlayerAction.takeScreenshot:
        player.takeScreenshot().then((path) {
          if (path != null && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Screenshot saved:  $path'),
                backgroundColor: AppColors.success,
              ),
            );
          }
        });
        break;
      case PlayerAction.showPlaylist:
        VideoPlayerWidget.scaffoldKey.currentState?.openEndDrawer();
        break;
      case PlayerAction.showHelp:
        showDialog(
          context: context,
          barrierColor: Colors.black38,
          builder: (_) => const HotkeySettingsDialog(),
        );
        break;
      case PlayerAction.openFile:
        _openFilePicker();
        break;
      case PlayerAction.frameForward:
        player.stepForward();
        break;
      case PlayerAction.frameBackward:
        player.stepBackward();
        break;
      case PlayerAction.toggleAlwaysOnTop:
        player.toggleAlwaysOnTop();
        break;
      case PlayerAction.goToTime:
        showDialog(
          context: context,
          barrierColor: Colors.black38,
          builder: (_) => const GoToTimeDialog(),
        );
        break;
    }

    return KeyEventResult.handled;
  }

  Future<void> _openFilePicker() async {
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
        'alac',
      ],
      allowMultiple: true,
    );

    if (result != null && result.files.isNotEmpty && mounted) {
      final file = result.files.first;
      if (file.path != null) {
        context.read<PlaylistProvider>().addFile(file.path!, file.name);
        context.read<PlayerProvider>().openFile(file.path!);
        for (int i = 1; i < result.files.length; i++) {
          final f = result.files[i];
          if (f.path != null) {
            context.read<PlaylistProvider>().addFile(f.path!, f.name);
          }
        }
      }
    }
  }
}
