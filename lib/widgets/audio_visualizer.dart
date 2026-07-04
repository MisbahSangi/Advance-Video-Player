import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

/// Audio visualization widget shown when playing audio-only files
class AudioVisualizer extends StatefulWidget {
  const AudioVisualizer({super.key});

  @override
  State<AudioVisualizer> createState() => _AudioVisualizerState();
}

class _AudioVisualizerState extends State<AudioVisualizer>
    with TickerProviderStateMixin {
  late AnimationController _barsController;
  late AnimationController _pulseController;
  final _random = Random();

  // Generate random bar heights that change over time
  List<double> _barHeights = [];
  static const int _barCount = 32;

  @override
  void initState() {
    super.initState();
    _barHeights = List.generate(_barCount, (_) => _random.nextDouble());

    _barsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    )..addListener(_updateBars);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  void _updateBars() {
    if (!mounted) return;
    setState(() {
      for (int i = 0; i < _barCount; i++) {
        // Smoothly interpolate towards a new random target
        final target = _random.nextDouble();
        _barHeights[i] = _barHeights[i] * 0.6 + target * 0.4;
      }
    });
  }

  @override
  void dispose() {
    _barsController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _syncAnimation(bool isPlaying) {
    if (isPlaying) {
      if (!_barsController.isAnimating) {
        _barsController.repeat();
      }
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
    } else {
      _barsController.stop();
      _pulseController.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    _syncAnimation(player.isPlaying);

    return Container(
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Album art / visualizer area
            SizedBox(
              width: 360,
              height: 360,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Circular pulse background
                  _buildPulseRings(player.isPlaying),

                  // Center disc
                  _buildCenterDisc(player),

                  // Spectrum bars around the disc
                  if (player.isPlaying) _buildSpectrumBars(),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // Track name
            Text(
              player.currentMediaName ?? 'Audio',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),

            // Audio info
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (player.audioCodec != null)
                  _buildInfoChip(player.audioCodec!.toUpperCase()),
                if (player.audioChannels != null) ...[
                  const SizedBox(width: 8),
                  _buildInfoChip(
                    player.audioChannels == 2
                        ? 'Stereo'
                        : player.audioChannels == 1
                            ? 'Mono'
                            : '${player.audioChannels}ch',
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.7),
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildPulseRings(bool isPlaying) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            for (int i = 0; i < 3; i++)
              _buildPulseRing(
                isPlaying,
                delay: i * 0.33,
                maxRadius: 160 + i * 20.0,
              ),
          ],
        );
      },
    );
  }

  Widget _buildPulseRing(bool isPlaying,
      {double delay = 0, double maxRadius = 160}) {
    final progress = ((_pulseController.value + delay) % 1.0);
    final scale = isPlaying ? 0.6 + progress * 0.4 : 0.6;
    final opacity = isPlaying ? (1.0 - progress) * 0.3 : 0.1;

    return Container(
      width: maxRadius * 2 * scale,
      height: maxRadius * 2 * scale,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.primaryRed.withValues(alpha: opacity),
          width: 2,
        ),
      ),
    );
  }

  Widget _buildCenterDisc(PlayerProvider player) {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final rotation =
            player.isPlaying ? _pulseController.value * 2 * pi : 0.0;
        return Transform.rotate(
          angle: rotation,
          child: Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  AppColors.primaryRed.withValues(alpha: 0.3),
                  AppColors.primaryRed.withValues(alpha: 0.1),
                  Colors.black,
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
              border: Border.all(
                color: AppColors.primaryRed.withValues(alpha: 0.5),
                width: 3,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryRed.withValues(alpha: 0.2),
                  blurRadius: 30,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black,
                  border: Border.all(
                    color: AppColors.primaryRed.withValues(alpha: 0.6),
                    width: 2,
                  ),
                ),
                child: Icon(
                  player.isPlaying ? Icons.music_note : Icons.music_off,
                  color: AppColors.primaryRed,
                  size: 20,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSpectrumBars() {
    return CustomPaint(
      size: const Size(360, 360),
      painter: _SpectrumPainter(
        barHeights: _barHeights,
        primaryColor: AppColors.primaryRed,
      ),
    );
  }
}

/// Custom painter that draws spectrum bars in a circle
class _SpectrumPainter extends CustomPainter {
  final List<double> barHeights;
  final Color primaryColor;

  _SpectrumPainter({
    required this.barHeights,
    required this.primaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const innerRadius = 80.0;
    const maxBarHeight = 60.0;
    const barWidth = 3.0;

    for (int i = 0; i < barHeights.length; i++) {
      final angle = (i / barHeights.length) * 2 * pi - pi / 2;
      final height = barHeights[i] * maxBarHeight;

      final startX = center.dx + innerRadius * cos(angle);
      final startY = center.dy + innerRadius * sin(angle);
      final endX = center.dx + (innerRadius + height) * cos(angle);
      final endY = center.dy + (innerRadius + height) * sin(angle);

      // Gradient-like effect: bars fade from primary color to transparent
      final paint = Paint()
        ..color = primaryColor.withValues(alpha: 0.3 + barHeights[i] * 0.7)
        ..strokeWidth = barWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(Offset(startX, startY), Offset(endX, endY), paint);

      // Mirror on the opposite side for symmetry
      final mirrorAngle = angle + pi;
      final mStartX = center.dx + innerRadius * cos(mirrorAngle);
      final mStartY = center.dy + innerRadius * sin(mirrorAngle);
      final mEndX = center.dx + (innerRadius + height * 0.7) * cos(mirrorAngle);
      final mEndY = center.dy + (innerRadius + height * 0.7) * sin(mirrorAngle);

      final mirrorPaint = Paint()
        ..color = primaryColor.withValues(alpha: 0.2 + barHeights[i] * 0.4)
        ..strokeWidth = barWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
          Offset(mStartX, mStartY), Offset(mEndX, mEndY), mirrorPaint);
    }
  }

  @override
  bool shouldRepaint(_SpectrumPainter oldDelegate) => true;
}
