import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Wraps a child widget to handle Android back button properly.
/// On Android:
///   - If player is fullscreen → exit fullscreen
///   - If a dialog/drawer is open → close it
///   - If video is playing → pause first
///   - If at root → show "Press back again to exit" or exit
/// On desktop: does nothing (passes through)
class AndroidBackHandler extends StatefulWidget {
  final Widget child;
  final bool isFullscreen;
  final bool isPlaying;
  final VoidCallback? onExitFullscreen;
  final VoidCallback? onPause;

  const AndroidBackHandler({
    super.key,
    required this.child,
    this.isFullscreen = false,
    this.isPlaying = false,
    this.onExitFullscreen,
    this.onPause,
  });

  @override
  State<AndroidBackHandler> createState() => _AndroidBackHandlerState();
}

class _AndroidBackHandlerState extends State<AndroidBackHandler> {
  DateTime? _lastBackPress;

  @override
  Widget build(BuildContext context) {
    // Only handle back button on Android/iOS
    if (!Platform.isAndroid && !Platform.isIOS) return widget.child;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // Priority 1: If fullscreen, exit fullscreen first
        if (widget.isFullscreen && widget.onExitFullscreen != null) {
          widget.onExitFullscreen!();
          return;
        }

        // Priority 2: Check if a drawer is open
        final scaffoldState = Scaffold.maybeOf(context);
        if (scaffoldState != null && scaffoldState.isEndDrawerOpen) {
          Navigator.of(context).pop();
          return;
        }

        // Priority 3: Check if we can pop a route (dialog, bottom sheet, pushed screen)
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
          return;
        }

        // Priority 4: If video is playing, pause it
        if (widget.isPlaying && widget.onPause != null) {
          widget.onPause!();
          return;
        }

        // Priority 5: Double-tap to exit
        final now = DateTime.now();
        if (_lastBackPress != null &&
            now.difference(_lastBackPress!) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
          return;
        }

        _lastBackPress = now;
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit'),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
      child: widget.child,
    );
  }
}
