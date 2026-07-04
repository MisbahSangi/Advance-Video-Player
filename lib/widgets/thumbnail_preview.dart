import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';

class ThumbnailPreview extends StatefulWidget {
  final String? videoPath;
  final Duration totalDuration;
  final double hoverPosition; // 0.0 to 1.0
  final bool isVisible;

  const ThumbnailPreview({
    super.key,
    required this.videoPath,
    required this.totalDuration,
    required this.hoverPosition,
    required this.isVisible,
  });

  @override
  State<ThumbnailPreview> createState() => _ThumbnailPreviewState();
}

class _ThumbnailPreviewState extends State<ThumbnailPreview> {
  Uint8List? _thumbnail;
  Duration _previewTime = Duration.zero;
  Timer? _debounceTimer;
  bool _isLoading = false;
  double _lastPosition = -1;

  @override
  void initState() {
    super.initState();
    _updatePreviewTime();
  }

  @override
  void didUpdateWidget(ThumbnailPreview oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Only update if position changed significantly (> 1%)
    if ((widget.hoverPosition - _lastPosition).abs() > 0.01 &&
        widget.isVisible) {
      _updatePreviewTime();
      _debounceTimer?.cancel();
      _debounceTimer = Timer(const Duration(milliseconds: 150), () {
        _loadThumbnail();
      });
    }
  }

  void _updatePreviewTime() {
    _lastPosition = widget.hoverPosition;
    final positionMs =
        (widget.totalDuration.inMilliseconds * widget.hoverPosition).toInt();
    _previewTime = Duration(milliseconds: positionMs);
  }

  Future<void> _loadThumbnail() async {
    if (widget.videoPath == null || !mounted) return;
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      // Get the player provider to capture screenshot at specific time
      // Note: This is a simplified approach.  For production, you'd want a separate
      // player instance or use FFmpeg to extract frames.

      // For now, we'll show a placeholder with the timestamp
      // The actual thumbnail generation requires platform-specific code

      if (mounted) {
        setState(() {
          _isLoading = false;
          // _thumbnail remains null, showing placeholder
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isVisible) return const SizedBox.shrink();

    return AnimatedOpacity(
      opacity: widget.isVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 150),
      child: Container(
        width: 160,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Thumbnail Area
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(7)),
              child: Container(
                width: 160,
                height: 90,
                color: Colors.grey[900],
                child: _thumbnail != null
                    ? Image.memory(
                        _thumbnail!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _buildPlaceholder(),
                      )
                    : _buildPlaceholder(),
              ),
            ),
            // Time Label
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(7)),
              ),
              child: Text(
                _formatDuration(_previewTime),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Background gradient
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.grey[850]!,
                Colors.grey[900]!,
              ],
            ),
          ),
        ),
        // Icon and loading indicator
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_isLoading)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white54),
                ),
              )
            else
              Icon(
                Icons.movie_outlined,
                color: Colors.white.withValues(alpha: 0.3),
                size: 36,
              ),
          ],
        ),
      ],
    );
  }
}
