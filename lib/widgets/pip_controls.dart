import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../providers/pip_provider.dart';
import '../providers/playlist_provider.dart';
import '../theme/app_theme.dart';

class PiPControls extends StatefulWidget {
  const PiPControls({super.key});

  @override
  State<PiPControls> createState() => _PiPControlsState();
}

class _PiPControlsState extends State<PiPControls> {
  bool _showControls = true;
  bool _showVolumeSlider = false;
  Timer? _hideTimer;
  Timer? _volumeHideTimer;

  @override
  void initState() {
    super.initState();
    _startHideTimer();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _volumeHideTimer?.cancel();
    super.dispose();
  }

  void _startHideTimer() {
    _hideTimer?. cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _showControls = false);
      }
    });
  }

  void _showControlsAndResetTimer() {
    setState(() => _showControls = true);
    _startHideTimer();
  }

  void _toggleVolumeSlider() {
    setState(() => _showVolumeSlider = !_showVolumeSlider);
    if (_showVolumeSlider) {
      _volumeHideTimer?. cancel();
      _volumeHideTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _showVolumeSlider = false);
      });
    }
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes. remainder(60);
    final seconds = duration. inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours. toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final pipProvider = context.watch<PiPProvider>();
    final playlist = context. watch<PlaylistProvider>();

    return MouseRegion(
      onEnter: (_) => _showControlsAndResetTimer(),
      onHover: (_) => _showControlsAndResetTimer(),
      child: GestureDetector(
        onTap: _showControlsAndResetTimer,
        onDoubleTap: () => pipProvider.exitPiP(),
        child: AnimatedOpacity(
          opacity: _showControls ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end:  Alignment.bottomCenter,
                colors:  [
                  Colors.black.withValues(alpha: 0.7),
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.8),
                ],
                stops: const [0.0, 0.25, 0.75, 1.0],
              ),
            ),
            child: Stack(
              children:  [
                // Top Bar - Title & Exit Button
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child:  _buildTopBar(playlist, pipProvider),
                ),

                // Center Play/Pause Button
                Center(
                  child: _buildCenterControls(player),
                ),

                // Bottom Bar - Progress & Controls
                Positioned(
                  bottom:  0,
                  left: 0,
                  right: 0,
                  child: _buildBottomBar(player),
                ),

                // Volume Slider (Overlay)
                if (_showVolumeSlider)
                  Positioned(
                    left: 8,
                    top: 50,
                    bottom: 60,
                    child: _buildVerticalVolumeSlider(player),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(PlaylistProvider playlist, PiPProvider pipProvider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          // Video Title
          Expanded(
            child: Text(
              playlist.currentItem?.name ?? 'Mini Player',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          const SizedBox(width:  8),

          // Exit PiP Button
          _buildPiPButton(
            icon: Icons.close_fullscreen_rounded,
            tooltip: 'Exit Mini Player',
            onTap: () => pipProvider.exitPiP(),
            isPrimary: true,
          ),
        ],
      ),
    );
  }

  Widget _buildCenterControls(PlayerProvider player) {
    return Row(
      mainAxisSize: MainAxisSize. min,
      children: [
        // Seek Backward
        _buildControlButton(
          icon: Icons.replay_10_rounded,
          size: 32,
          onTap: () => player.seekRelative(const Duration(seconds: -10)),
        ),

        const SizedBox(width: 16),

        // Play/Pause
        GestureDetector(
          onTap: player.playPause,
          child: Container(
            width:  48,
            height:  48,
            decoration: BoxDecoration(
              color:  Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              player. isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.black,
              size: 28,
            ),
          ),
        ),

        const SizedBox(width: 16),

        // Seek Forward
        _buildControlButton(
          icon: Icons. forward_10_rounded,
          size: 32,
          onTap: () => player.seekRelative(const Duration(seconds: 10)),
        ),
      ],
    );
  }

  Widget _buildBottomBar(PlayerProvider player) {
    final position = player.position;
    final duration = player.duration;
    final progress = duration.inMilliseconds > 0
        ? position.inMilliseconds / duration.inMilliseconds
        :  0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical:  6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Progress Bar
          SizedBox(
            height: 16,
            child:  SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                activeTrackColor: AppColors.primaryRed,
                inactiveTrackColor: Colors.white.withValues(alpha: 0.3),
                thumbColor: AppColors.primaryRed,
              ),
              child:  Slider(
                value: progress. clamp(0.0, 1.0),
                onChanged: (value) {
                  final newPosition = Duration(
                    milliseconds:  (value * duration. inMilliseconds).toInt(),
                  );
                  player.seekTo(newPosition);
                },
              ),
            ),
          ),

          const SizedBox(height: 4),

          // Time & Controls Row
          Row(
            children: [
              // Time Display
              Text(
                '${_formatDuration(position)} / ${_formatDuration(duration)}',
                style: TextStyle(
                  color: Colors.white. withValues(alpha:  0.9),
                  fontSize: 10,
                  fontFamily: 'monospace',
                ),
              ),

              const Spacer(),

              // Volume Button
              _buildPiPButton(
                icon: player.isMuted || player.volume == 0
                    ?  Icons.volume_off_rounded
                    : player.volume < 50
                    ? Icons.volume_down_rounded
                    : Icons.volume_up_rounded,
                tooltip: 'Volume',
                onTap: _toggleVolumeSlider,
                onLongPress: player.toggleMute,
              ),

              const SizedBox(width: 4),

              // Fullscreen/Expand Button
              _buildPiPButton(
                icon: Icons.open_in_full_rounded,
                tooltip: 'Expand',
                onTap: () => context.read<PiPProvider>().exitPiP(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalVolumeSlider(PlayerProvider player) {
    return Container(
      width: 36,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children:  [
          // Volume Icon
          Icon(
            player.isMuted || player. volume == 0
                ? Icons.volume_off_rounded
                : Icons.volume_up_rounded,
            color: Colors.white,
            size: 18,
          ),

          const SizedBox(height: 8),

          // Vertical Slider
          Expanded(
            child: RotatedBox(
              quarterTurns: -1,
              child: SliderTheme(
                data:  SliderTheme. of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                  activeTrackColor: AppColors.primaryRed,
                  inactiveTrackColor: Colors.white. withValues(alpha:  0.3),
                  thumbColor: Colors.white,
                ),
                child: Slider(
                  value:  player.isMuted ?  0 : player.volume,
                  max: 100,
                  onChanged:  (value) {
                    player.setVolume(value);
                    _showControlsAndResetTimer();
                  },
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Volume Percentage
          Text(
            '${player.volume. toInt()}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required double size,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration:  BoxDecoration(
          color: Colors. white.withValues(alpha: 0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: Colors.white,
          size:  size,
        ),
      ),
    );
  }

  Widget _buildPiPButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    bool isPrimary = false,
  }) {
    return Tooltip(
      message:  tooltip,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color:  isPrimary
                ? AppColors. primaryRed. withValues(alpha:  0.9)
                : Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius. circular(6),
          ),
          child: Icon(
            icon,
            color: Colors.white,
            size: 16,
          ),
        ),
      ),
    );
  }
}