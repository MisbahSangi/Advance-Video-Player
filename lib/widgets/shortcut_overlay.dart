import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ShortcutOverlay extends StatefulWidget {
  final bool isVisible;
  final VoidCallback onDismiss;

  const ShortcutOverlay({
    super.key,
    required this.isVisible,
    required this.onDismiss,
  });

  @override
  State<ShortcutOverlay> createState() => _ShortcutOverlayState();
}

class _ShortcutOverlayState extends State<ShortcutOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _fadeAnimation =
        CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scaleAnimation = Tween<double>(begin: 0.9, end: 1.0)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(covariant ShortcutOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible) {
      _controller.forward();
    } else if (!widget.isVisible && oldWidget.isVisible) {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isVisible && !_controller.isAnimating) {
      return const SizedBox.shrink();
    }

    return FadeTransition(
      opacity: _fadeAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: GestureDetector(
          onTap: widget.onDismiss,
          child: Container(
            color: Colors.black.withValues(alpha: 0.7),
            child: Center(
              child: Container(
                width: 520,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppColors.dialog(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: AppColors.textMutedC(context)
                          .withValues(alpha: 0.15)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 30,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.keyboard,
                            color: AppColors.primaryRed, size: 24),
                        const SizedBox(width: 12),
                        const Text(
                          'Keyboard Shortcuts',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        Text('Press any key to dismiss',
                            style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textMutedC(context))),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionTitle('Playback'),
                              _shortcut('Space', 'Play / Pause'),
                              _shortcut('←', 'Seek -5s'),
                              _shortcut('→', 'Seek +5s'),
                              _shortcut('Shift+←', 'Seek -10s'),
                              _shortcut('Shift+→', 'Seek +10s'),
                              _shortcut('[', 'Speed Down'),
                              _shortcut(']', 'Speed Up'),
                              const SizedBox(height: 12),
                              _sectionTitle('Navigation'),
                              _shortcut('N', 'Next Track'),
                              _shortcut('P', 'Previous Track'),
                              _shortcut('L', 'Playlist'),
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _sectionTitle('Audio / Video'),
                              _shortcut('↑', 'Volume Up'),
                              _shortcut('↓', 'Volume Down'),
                              _shortcut('M', 'Mute'),
                              _shortcut('F', 'Fullscreen'),
                              _shortcut('Esc', 'Exit Fullscreen'),
                              const SizedBox(height: 12),
                              _sectionTitle('Tools'),
                              _shortcut('S', 'Screenshot'),
                              _shortcut('I', 'Mini Player'),
                              _shortcut('?', 'Help'),
                            ],
                          ),
                        ),
                      ],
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

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: AppColors.primaryRed,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _shortcut(String key, String action) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            constraints: const BoxConstraints(minWidth: 48),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.textMutedC(context).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                  color: AppColors.textMutedC(context).withValues(alpha: 0.25)),
            ),
            child: Text(
              key,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            action,
            style: TextStyle(
                fontSize: 12, color: AppColors.textSecondaryC(context)),
          ),
        ],
      ),
    );
  }
}
