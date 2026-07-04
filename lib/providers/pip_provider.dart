import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'dart:ui';
import '../services/android_pip_service.dart';

/// Helper to check if running on a desktop platform
bool get _isDesktop =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;

class PiPProvider extends ChangeNotifier {
  bool _isPiPMode = false;
  Size _normalSize = const Size(1280, 720);
  Offset _normalPosition = Offset.zero;
  bool _wasMaximized = false;

  static const Size _pipSize = Size(400, 225);
  static const double _pipMargin = 20;

  bool get isPiPMode => _isPiPMode;

  Future<void> togglePiP() async {
    debugPrint('togglePiP called. Current state: $_isPiPMode');
    if (Platform.isAndroid) {
      await AndroidPiPService.instance.enterPiP();
    } else {
      if (_isPiPMode) {
        await exitPiP();
      } else {
        await enterPiP();
      }
    }
  }

  Future<void> enterPiP() async {
    if (_isPiPMode || !_isDesktop) {
      debugPrint('Already in PiP mode or not desktop, skipping');
      return;
    }

    try {
      debugPrint('Entering PiP mode...');

      // Save current window state
      _wasMaximized = await windowManager.isMaximized();
      debugPrint('Was maximized: $_wasMaximized');

      if (_wasMaximized) {
        await windowManager.unmaximize();
        await Future.delayed(const Duration(milliseconds: 100));
      }

      _normalSize = await windowManager.getSize();
      _normalPosition = await windowManager.getPosition();
      debugPrint('Saved normal size: $_normalSize, position: $_normalPosition');

      // Get screen info for positioning
      final primaryDisplay = await screenRetriever.getPrimaryDisplay();
      final screenSize = primaryDisplay.size;
      debugPrint('Screen size: $screenSize');

      // Position in bottom-right corner
      final pipX = screenSize.width - _pipSize.width - _pipMargin;
      final pipY = screenSize.height - _pipSize.height - _pipMargin - 50;
      debugPrint('PiP position: ($pipX, $pipY)');

      // Apply PiP mode
      await windowManager.setAlwaysOnTop(true);
      await windowManager.setSize(_pipSize);
      await windowManager.setPosition(Offset(pipX, pipY));
      await windowManager.setMinimumSize(const Size(300, 169));

      _isPiPMode = true;
      debugPrint('PiP mode entered successfully!');
      notifyListeners();
    } catch (e, stackTrace) {
      debugPrint('Error entering PiP: $e');
      debugPrint('Stack trace: $stackTrace');
    }
  }

  Future<void> exitPiP() async {
    if (!_isPiPMode || !_isDesktop) {
      debugPrint('Not in PiP mode or not desktop, skipping exit');
      return;
    }

    try {
      debugPrint('Exiting PiP mode...');

      await windowManager.setAlwaysOnTop(false);
      await windowManager.setMinimumSize(const Size(800, 600));
      await windowManager.setSize(_normalSize);
      await windowManager.setPosition(_normalPosition);

      if (_wasMaximized) {
        await Future.delayed(const Duration(milliseconds: 100));
        await windowManager.maximize();
      }

      _isPiPMode = false;
      debugPrint('PiP mode exited successfully!');
      notifyListeners();
    } catch (e, stackTrace) {
      debugPrint('Error exiting PiP: $e');
      debugPrint('Stack trace: $stackTrace');
    }
  }

  Future<void> movePiPToCorner(PiPCorner corner) async {
    if (!_isPiPMode || !_isDesktop) return;

    try {
      final primaryDisplay = await screenRetriever.getPrimaryDisplay();
      final screenSize = primaryDisplay.size;

      double pipX, pipY;

      switch (corner) {
        case PiPCorner.topLeft:
          pipX = _pipMargin;
          pipY = _pipMargin;
          break;
        case PiPCorner.topRight:
          pipX = screenSize.width - _pipSize.width - _pipMargin;
          pipY = _pipMargin;
          break;
        case PiPCorner.bottomLeft:
          pipX = _pipMargin;
          pipY = screenSize.height - _pipSize.height - _pipMargin - 50;
          break;
        case PiPCorner.bottomRight:
          pipX = screenSize.width - _pipSize.width - _pipMargin;
          pipY = screenSize.height - _pipSize.height - _pipMargin - 50;
          break;
      }

      await windowManager.setPosition(Offset(pipX, pipY));
    } catch (e) {
      debugPrint('Error moving PiP: $e');
    }
  }
}

enum PiPCorner {
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
}
