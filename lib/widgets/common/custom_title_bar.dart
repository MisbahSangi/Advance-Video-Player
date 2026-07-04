import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import '../../providers/player_provider.dart';
import '../../theme/app_theme.dart';

class CustomTitleBar extends StatefulWidget {
  final String title;
  final Widget? leading;
  final List<Widget>? actions;

  const CustomTitleBar({
    super.key,
    this.title = 'Advanced Video Player',
    this.leading,
    this.actions,
  });

  @override
  State<CustomTitleBar> createState() => _CustomTitleBarState();
}

class _CustomTitleBarState extends State<CustomTitleBar> with WindowListener {
  bool _isMaximized = false;
  bool _isHoveringClose = false;
  bool _isHoveringMaximize = false;
  bool _isHoveringMinimize = false;

  static bool get _isDesktop =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  @override
  void initState() {
    super.initState();
    if (!_isDesktop) return;
    windowManager.addListener(this);
    _checkMaximized();
  }

  @override
  void dispose() {
    if (_isDesktop) windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _checkMaximized() async {
    final maximized = await windowManager.isMaximized();
    if (mounted) setState(() => _isMaximized = maximized);
  }

  @override
  void onWindowMaximize() {
    setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    setState(() => _isMaximized = false);
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final mediaName = player.currentMediaName;
    final displayTitle =
        mediaName != null ? '$mediaName \u2014 ${widget.title}' : widget.title;

    return GestureDetector(
      onPanStart: (_) => windowManager.startDragging(),
      onDoubleTap: () async {
        if (_isMaximized) {
          await windowManager.unmaximize();
        } else {
          await windowManager.maximize();
        }
      },
      child: Container(
        height: 36,
        color: AppColors.background(context),
        child: Row(
          children: [
            const SizedBox(width: 12),

            // App icon
            widget.leading ??
                Icon(
                  Icons.play_circle_filled,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
            const SizedBox(width: 10),

            // Title with now-playing info
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      displayTitle,
                      style: TextStyle(
                        color: AppColors.textSecondaryC(context),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        decoration: TextDecoration.none,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Info badges
                  if (player.isPlaying || player.currentMediaName != null) ...[
                    if (player.isLiveStream) ...[
                      const SizedBox(width: 8),
                      _buildTitleBadge('LIVE', isLive: true)
                    ],
                    if (player.isNetworkStream && !player.isLiveStream) ...[
                      const SizedBox(width: 8),
                      _buildTitleBadge('STREAM')
                    ],
                    if (player.videoHeight != null) ...[
                      const SizedBox(width: 8),
                      _buildTitleBadge(_getResLabel(player.videoHeight!))
                    ],
                    if (player.videoCodec != null) ...[
                      const SizedBox(width: 8),
                      _buildTitleBadge(player.videoCodec!.toUpperCase())
                    ],
                  ],
                ],
              ),
            ),

            // Always on top indicator
            if (player.isAlwaysOnTop)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Tooltip(
                  message: 'Always on Top (press T to toggle)',
                  child: Icon(
                    Icons.push_pin,
                    size: 14,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),

            // Custom actions
            if (widget.actions != null) ...widget.actions!,

            // Window controls
            _buildWindowButton(
              icon: Icons.remove,
              isHovering: _isHoveringMinimize,
              onEnter: () => setState(() => _isHoveringMinimize = true),
              onExit: () => setState(() => _isHoveringMinimize = false),
              onTap: () => windowManager.minimize(),
              hoverColor: Colors.white.withValues(alpha: 0.1),
            ),
            _buildWindowButton(
              icon: _isMaximized ? Icons.filter_none : Icons.crop_square,
              iconSize: _isMaximized ? 13 : 15,
              isHovering: _isHoveringMaximize,
              onEnter: () => setState(() => _isHoveringMaximize = true),
              onExit: () => setState(() => _isHoveringMaximize = false),
              onTap: () async {
                if (_isMaximized) {
                  await windowManager.unmaximize();
                } else {
                  await windowManager.maximize();
                }
              },
              hoverColor: Colors.white.withValues(alpha: 0.1),
            ),
            _buildWindowButton(
              icon: Icons.close,
              isHovering: _isHoveringClose,
              onEnter: () => setState(() => _isHoveringClose = true),
              onExit: () => setState(() => _isHoveringClose = false),
              onTap: () => windowManager.close(),
              hoverColor: Colors.red,
            ),
          ],
        ),
      ),
    );
  }

  String _getResLabel(int? height) {
    if (height == null) return '';
    if (height >= 2160) return '4K';
    if (height >= 1440) return '1440p';
    if (height >= 1080) return '1080p';
    if (height >= 720) return '720p';
    if (height >= 480) return '480p';
    return '${height}p';
  }

  Widget _buildTitleBadge(String text, {bool isLive = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: isLive
            ? Colors.red.withValues(alpha: 0.8)
            : AppColors.surface(context).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: isLive ? Colors.white : AppColors.textMutedC(context),
          decoration: TextDecoration.none,
        ),
      ),
    );
  }

  Widget _buildWindowButton({
    required IconData icon,
    double iconSize = 15,
    required bool isHovering,
    required VoidCallback onEnter,
    required VoidCallback onExit,
    required VoidCallback onTap,
    required Color hoverColor,
  }) {
    return MouseRegion(
      onEnter: (_) => onEnter(),
      onExit: (_) => onExit(),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 46,
          height: 36,
          color: isHovering ? hoverColor : Colors.transparent,
          child: Center(
            child: Icon(
              icon,
              size: iconSize,
              color: isHovering && hoverColor == Colors.red
                  ? Colors.white
                  : AppColors.textSecondaryC(context),
            ),
          ),
        ),
      ),
    );
  }
}
