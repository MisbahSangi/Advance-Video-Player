import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/player_provider.dart';
import '../../providers/playlist_provider.dart';
import '../../providers/control_bar_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/responsive.dart';
import '../common/animated_icon_button.dart';
import '../common/dialog_animations.dart';
import '../subtitle_track_dialog.dart';
import '../settings_sheet.dart';
import 'chapter_list_dialog.dart';
import 'modern_progress_bar.dart';

class ModernVideoControls extends StatefulWidget {
  final bool isVisible;
  final VoidCallback onToggleVisibility;
  final VoidCallback onOpenPlaylist;
  final VoidCallback? onMoreMenu;

  const ModernVideoControls({
    super.key,
    required this.isVisible,
    required this.onToggleVisibility,
    required this.onOpenPlaylist,
    this.onMoreMenu,
  });

  @override
  State<ModernVideoControls> createState() => _ModernVideoControlsState();
}

class _ModernVideoControlsState extends State<ModernVideoControls> {
  bool _showVolumeSlider = false;
  Timer? _volumeHideTimer;

  @override
  void dispose() {
    _volumeHideTimer?.cancel();
    super.dispose();
  }

  void _showVolume() {
    setState(() => _showVolumeSlider = true);
    _volumeHideTimer?.cancel();
    _volumeHideTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _showVolumeSlider = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final playlist = context.watch<PlaylistProvider>();

    final hasMedia =
        player.duration.inMilliseconds > 0 || playlist.currentItem != null;

    return AnimatedOpacity(
      opacity: widget.isVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 300),
      child: IgnorePointer(
        ignoring: !widget.isVisible,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.transparent,
                Colors.black.withValues(alpha: 0.8),
              ],
              stops: const [0.0, 0.7, 1.0],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(),
                _buildBottomControls(player, playlist, hasMedia),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls(
      PlayerProvider player, PlaylistProvider playlist, bool hasMedia) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasMedia) const ModernProgressBar(),
          if (hasMedia) const SizedBox(height: 12),
          Row(
            children: [
              if (_isDesktop) ...[
                _buildVolumeControl(player),
                const Spacer(),
                _buildPlaybackNavigation(player, playlist, hasMedia),
                const Spacer(),
                _buildExtraControls(player, hasMedia),
              ] else
                // Mobile: VLC-style 7-button clean layout
                ..._buildMobileControlRow(player, hasMedia),
            ],
          ),
        ],
      ),
    );
  }

  static bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  /// VLC-style mobile control row: [Subtitle] [Aspect] [-10s] [PLAY] [+10s] [Fullscreen] [⋮]
  List<Widget> _buildMobileControlRow(PlayerProvider player, bool hasMedia) {
    return [
      // Subtitle button
      _buildMobileBtn(
        icon: Icons.subtitles_outlined,
        tooltip: 'Subtitles',
        onTap: () {
          final p = context.read<PlayerProvider>();
          if (p.duration.inMilliseconds == 0) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Load a video first to manage subtitles'),
                duration: Duration(seconds: 2),
              ),
            );
            return;
          }
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const SubtitleTrackDialog(),
          );
        },
      ),
      const Spacer(),

      // Aspect ratio cycle
      _buildMobileBtn(
        icon: Icons.aspect_ratio,
        tooltip: _getAspectLabel(player.aspectRatio),
        onTap: () {
          player.setAspectRatio(_nextAspectRatio(player.aspectRatio));
        },
      ),
      const Spacer(),

      // -10s seek (always visible; disabled opacity when no media)
      _buildMobileBtn(
        icon: Icons.replay_10,
        tooltip: '-10s',
        onTap: hasMedia
            ? () => player.seekRelative(const Duration(seconds: -10))
            : null,
      ),
      const Spacer(),

      // Play / Pause (central, larger)
      GestureDetector(
        onTap: hasMedia ? player.playPause : null,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color:
                hasMedia ? Colors.white : Colors.white.withValues(alpha: 0.5),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
            color: Colors.black,
            size: 36,
          ),
        ),
      ),

      const Spacer(),
      // +10s seek (always visible; disabled opacity when no media)
      _buildMobileBtn(
        icon: Icons.forward_10,
        tooltip: '+10s',
        onTap: hasMedia
            ? () => player.seekRelative(const Duration(seconds: 10))
            : null,
      ),
      const Spacer(),

      // Fullscreen / Rotate (mobile uses rotate icon, desktop keeps fullscreen)
      _buildMobileBtn(
        icon:
            player.isFullscreen ? Icons.fullscreen_exit : Icons.screen_rotation,
        tooltip:
            player.isFullscreen ? 'Exit Fullscreen' : 'Rotate to Fullscreen',
        onTap: () => player.setFullscreen(!player.isFullscreen),
      ),
      const Spacer(),

      // ⋮ More menu
      _buildMobileBtn(
        icon: Icons.more_vert,
        tooltip: 'More',
        onTap: widget.onMoreMenu,
      ),
    ];
  }

  Widget _buildMobileBtn({
    required IconData icon,
    required String tooltip,
    VoidCallback? onTap,
  }) {
    return Opacity(
      opacity: onTap != null ? 1.0 : 0.4,
      child: GestureDetector(
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: Icon(icon, color: Colors.white, size: 26),
        ),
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
    if (current == null) return 16 / 9;
    if ((current - 16 / 9).abs() < 0.01) return 4 / 3;
    if ((current - 4 / 3).abs() < 0.01) return 21 / 9;
    if ((current - 21 / 9).abs() < 0.01) return 1.0;
    if ((current - 1.0).abs() < 0.01) return 2.35;
    return null;
  }

  Widget _buildVolumeControl(PlayerProvider player) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: player.toggleMute,
          child: MouseRegion(
            onEnter: (_) => _showVolume(),
            child: Icon(
              player.isMuted || player.volume == 0
                  ? Icons.volume_off_rounded
                  : player.volume < 50
                      ? Icons.volume_down_rounded
                      : Icons.volume_up_rounded,
              color: Colors.white,
              size: Responsive.controlIconSize(context),
            ),
          ),
        ),
        // Desktop: hover-expandable slider; Mobile: hidden (use swipe gestures)
        if (_isDesktop)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: _showVolumeSlider ? 100 : 0,
            curve: Curves.easeOut,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: _showVolumeSlider ? 1.0 : 0.0,
              child: MouseRegion(
                onEnter: (_) => _showVolume(),
                onHover: (_) => _showVolume(),
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
                    thumbColor: Colors.white,
                    overlayColor: Colors.white.withValues(alpha: 0.1),
                  ),
                  child: Slider(
                    value: player.isMuted ? 0 : player.volume,
                    max: 100,
                    onChanged: (value) {
                      player.setVolume(value);
                      _showVolume();
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPlaybackNavigation(
      PlayerProvider player, PlaylistProvider playlist, bool hasMedia) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasMedia)
          AnimatedIconButton(
            icon: Icons.replay_10,
            tooltip: 'Seek -10s',
            size: Responsive.controlIconSize(context),
            color: Colors.white,
            onPressed: () => player.seekRelative(const Duration(seconds: -10)),
          ),
        if (hasMedia) const SizedBox(width: 8),
        AnimatedIconButton(
          icon: Icons.skip_previous_rounded,
          tooltip: 'Previous',
          size: Responsive.controlIconSize(context),
          color: Colors.white,
          onPressed: () {
            playlist.previous();
            final item = playlist.currentItem;
            if (item != null) player.openFile(item.path);
          },
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: hasMedia ? player.playPause : null,
          child: Container(
            width: Responsive.isMobile(context) ? 72 : 56,
            height: Responsive.isMobile(context) ? 72 : 56,
            decoration: BoxDecoration(
              color:
                  hasMedia ? Colors.white : Colors.white.withValues(alpha: 0.5),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.black,
              size: Responsive.isMobile(context) ? 48 : 32,
            ),
          ),
        ),
        const SizedBox(width: 12),
        AnimatedIconButton(
          icon: Icons.skip_next_rounded,
          tooltip: 'Next',
          size: Responsive.controlIconSize(context),
          color: Colors.white,
          onPressed: () {
            playlist.next();
            final item = playlist.currentItem;
            if (item != null) player.openFile(item.path);
          },
        ),
        if (hasMedia) const SizedBox(width: 8),
        if (hasMedia)
          AnimatedIconButton(
            icon: Icons.forward_10,
            tooltip: 'Seek +10s',
            size: Responsive.controlIconSize(context),
            color: Colors.white,
            onPressed: () => player.seekRelative(const Duration(seconds: 10)),
          ),
      ],
    );
  }

  // --- CHANGED SECTION STARTS HERE ---
  Widget _buildExtraControls(PlayerProvider player, bool hasMedia) {
    final controlBar = context.watch<ControlBarProvider>();
    final visibleButtons = controlBar.visibleButtons;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Render buttons in the order configured by ControlBarProvider
        for (final btn in visibleButtons)
          ..._buildControlBarButton(btn.id, player, hasMedia),
      ],
    );
  }

  /// Build a single control bar button by its ID
  List<Widget> _buildControlBarButton(
      String id, PlayerProvider player, bool hasMedia) {
    switch (id) {
      case 'screenshot':
        if (!hasMedia) return [];
        return [
          AnimatedIconButton(
            icon: Icons.camera_alt_outlined,
            tooltip: 'Screenshot',
            size: Responsive.controlIconSize(context),
            color: Colors.white,
            onPressed: () async {
              final path = await player.takeScreenshot();
              if (path != null && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Screenshot saved: $path'),
                    duration: const Duration(seconds: 2),
                    backgroundColor: const Color(0xFF4CAF50),
                  ),
                );
              }
            },
          ),
          const SizedBox(width: 4),
        ];
      case 'loop':
        if (!hasMedia) return [];
        return [
          _buildLoopButton(player),
          const SizedBox(width: 8),
        ];
      case 'speed':
        if (!hasMedia) return [];
        return [
          PopupMenuButton<double>(
            tooltip: 'Playback Speed',
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.speed_rounded, color: Colors.white, size: 22),
                if (player.playbackSpeed != 1.0) ...[
                  const SizedBox(width: 4),
                  Text(
                    '${player.playbackSpeed}x',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
            color: AppColors.dialog(context),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: player.setPlaybackSpeed,
            itemBuilder: (context) =>
                [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((speed) {
              final isSelected = player.playbackSpeed == speed;
              return PopupMenuItem<double>(
                value: speed,
                child: Row(
                  children: [
                    Text(
                      '${speed}x',
                      style: TextStyle(
                        color: isSelected ? AppColors.primaryRed : Colors.white,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    if (isSelected) ...[
                      const Spacer(),
                      const Icon(Icons.check,
                          size: 18, color: AppColors.primaryRed),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
        ];
      case 'playlist':
        return [
          AnimatedIconButton(
            icon: Icons.playlist_play,
            tooltip: 'Playlist',
            size: Responsive.controlIconSize(context),
            color: Colors.white,
            onPressed: widget.onOpenPlaylist,
          ),
        ];
      case 'chapters':
        if (!hasMedia || !player.hasChapters) return [];
        return [
          AnimatedIconButton(
            icon: Icons.list_alt,
            tooltip: 'Chapters',
            size: Responsive.controlIconSize(context),
            color: Colors.white,
            onPressed: () => DialogAnimations.showScaleDialog(
              context: context,
              builder: (_) => const ChapterListDialog(),
            ),
          ),
          const SizedBox(width: 4),
        ];
      case 'fullscreen':
        return [
          AnimatedIconButton(
            icon: player.isFullscreen
                ? Icons.fullscreen_exit_rounded
                : Icons.fullscreen_rounded,
            tooltip: player.isFullscreen ? 'Exit Fullscreen' : 'Fullscreen',
            size: Responsive.controlIconSize(context),
            color: Colors.white,
            onPressed: () => player.setFullscreen(!player.isFullscreen),
          ),
        ];
      case 'settings':
        // Only show on mobile — Windows already has settings in the title bar
        if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
          return [];
        }
        return [
          AnimatedIconButton(
            icon: Icons.settings,
            tooltip: 'Settings',
            size: Responsive.controlIconSize(context),
            color: Colors.white,
            onPressed: () => showModalBottomSheet(
              context: context,
              backgroundColor: Colors.transparent,
              barrierColor: Colors.black38,
              isScrollControlled: true,
              builder: (_) => const SettingsSheet(),
            ),
          ),
        ];
      default:
        return [];
    }
  }

  // --- NEW METHOD ADDED ---
  Widget _buildLoopButton(PlayerProvider player) {
    final Color buttonColor;
    final String tooltip;
    final IconData icon;

    if (player.hasFullLoop) {
      buttonColor = AppColors.primaryRed;
      tooltip = 'Clear A-B Loop';
      icon = Icons.repeat;
    } else if (player.hasLoopA) {
      buttonColor = Colors.orange;
      tooltip = 'Set Point B';
      icon = Icons.repeat_one;
    } else {
      buttonColor = Colors.white;
      tooltip = 'Set Point A';
      icon = Icons.repeat;
    }

    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: () => player.toggleLoopAB(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          margin: const EdgeInsets.only(right: 4),
          decoration: BoxDecoration(
            color: player.hasFullLoop
                ? AppColors.primaryRed.withValues(alpha: 0.2)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: player.hasLoopA
                ? Border.all(
                    color: player.hasFullLoop
                        ? AppColors.primaryRed
                        : Colors.orange,
                    width: 1,
                  )
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: buttonColor, size: 20),
              if (player.hasLoopA) ...[
                const SizedBox(width: 4),
                Text(
                  player.hasFullLoop ? 'A-B' : 'A...',
                  style: TextStyle(
                    color: buttonColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
