import 'dart:io';
import 'package:flutter/material.dart';
import '../../services/thumbnail_service.dart';
import '../../theme/app_theme.dart';

class VideoThumbnail extends StatefulWidget {
  final String videoPath;
  final double width;
  final double height;
  final Duration? seekPosition;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;
  final bool showPlayIcon;
  final double? progress;

  const VideoThumbnail({
    super.key,
    required this.videoPath,
    this.width = 120,
    this.height = 68,
    this.seekPosition,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
    this.showPlayIcon = false,
    this.progress,
  });

  @override
  State<VideoThumbnail> createState() => _VideoThumbnailState();
}

class _VideoThumbnailState extends State<VideoThumbnail> {
  String? _thumbnailPath;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadThumbnail();
  }

  @override
  void didUpdateWidget(VideoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoPath != widget.videoPath) {
      _loadThumbnail();
    }
  }

  Future<void> _loadThumbnail() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      // First check cache
      final cached =
          ThumbnailService.instance.getCachedThumbnailPath(widget.videoPath);

      if (cached != null) {
        if (mounted) {
          setState(() {
            _thumbnailPath = cached;
            _isLoading = false;
          });
        }
        return;
      }

      // Generate thumbnail in background
      final path = await ThumbnailService.instance.generateThumbnail(
        widget.videoPath,
        position: widget.seekPosition,
      );

      if (mounted) {
        setState(() {
          _thumbnailPath = path;
          _isLoading = false;
          _hasError = path == null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final borderRadius = widget.borderRadius ?? BorderRadius.circular(8);

    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Thumbnail or Placeholder
            _buildThumbnailContent(),

            // Progress bar overlay
            if (widget.progress != null && widget.progress! > 0)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: _buildProgressBar(),
              ),

            // Play icon overlay
            if (widget.showPlayIcon && !_isLoading)
              Center(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnailContent() {
    if (_isLoading) {
      return widget.placeholder ?? _buildDefaultPlaceholder();
    }

    if (_hasError || _thumbnailPath == null) {
      return widget.errorWidget ?? _buildDefaultError();
    }

    return Image.file(
      File(_thumbnailPath!),
      fit: widget.fit,
      errorBuilder: (context, error, stackTrace) {
        return widget.errorWidget ?? _buildDefaultError();
      },
    );
  }

  Widget _buildDefaultPlaceholder() {
    return Container(
      color: AppColors.surface(context),
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primaryRed.withValues(alpha: 0.5),
          ),
        ),
      ),
    );
  }

  Widget _buildDefaultError() {
    return Container(
      color: AppColors.surface(context),
      child: Center(
        child: Icon(
          Icons.movie_outlined,
          size: 32,
          color: AppColors.primaryRed.withValues(alpha: 0.5),
        ),
      ),
    );
  }

  Widget _buildProgressBar() {
    return Container(
      height: 3,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: widget.progress!.clamp(0.0, 1.0),
        child: Container(
          decoration: const BoxDecoration(
            color: AppColors.primaryRed,
          ),
        ),
      ),
    );
  }
}
