import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class AnimatedIconButton extends StatefulWidget {
  final IconData icon;
  final IconData? activeIcon;
  final String? tooltip;
  final String? shortcut;
  final VoidCallback onPressed;
  final bool isActive;
  final double size;
  final Color? color;
  final Color? activeColor;
  final Color? backgroundColor;
  final bool showBackground;

  const AnimatedIconButton({
    super.key,
    required this.icon,
    this.activeIcon,
    this.tooltip,
    this.shortcut,
    required this.onPressed,
    this.isActive = false,
    this.size = 24,
    this.color,
    this.activeColor,
    this.backgroundColor,
    this.showBackground = false,
  });

  @override
  State<AnimatedIconButton> createState() => _AnimatedIconButtonState();
}

class _AnimatedIconButtonState extends State<AnimatedIconButton>
    with SingleTickerProviderStateMixin {
  bool _isHovering = false;
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 100),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String? get _tooltipMessage {
    if (widget.tooltip == null) return null;
    if (widget.shortcut != null) {
      return '${widget.tooltip} (${widget.shortcut})';
    }
    return widget.tooltip;
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    final effectiveIcon = widget.isActive && widget.activeIcon != null
        ? widget.activeIcon!
        : widget.icon;

    final effectiveColor = widget.isActive
        ? (widget.activeColor ?? primaryColor)
        : (widget.color ?? AppColors.textPrimaryC(context));

    Widget button = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovering = true),
      onExit: (_) => setState(() => _isHovering = false),
      child: GestureDetector(
        onTapDown: (_) {
          _controller.forward();
        },
        onTapUp: (_) {
          _controller.reverse();
          widget.onPressed();
        },
        onTapCancel: () {
          _controller.reverse();
        },
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _isHovering || widget.showBackground
                  ? (widget.backgroundColor ??
                      Colors.white.withValues(alpha: 0.1))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                effectiveIcon,
                key: ValueKey(effectiveIcon),
                size: widget.size,
                color: effectiveColor,
              ),
            ),
          ),
        ),
      ),
    );

    if (_tooltipMessage != null) {
      return Tooltip(
        message: _tooltipMessage!,
        child: button,
      );
    }

    return button;
  }
}
