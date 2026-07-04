import 'package:flutter/material.dart';

enum TouchGestureType {
  none,
  volumeUp,
  volumeDown,
  brightnessUp,
  brightnessDown,
  seekForward,
  seekBackward,
}

class TouchGestureResult {
  final TouchGestureType type;
  final double value; // For volume/brightness: delta amount. For seek: seconds.

  TouchGestureResult(this.type, this.value);
}

class TouchGestureService {
  Offset? _startPosition;
  Size? _screenSize;
  double _cumulativeHorizontalDelta = 0;
  bool _gestureDecided = false;
  bool _isVertical = false;
  bool _isHorizontal = false;

  static const double _verticalThreshold = 10.0; // pixels to start gesture
  static const double _horizontalThreshold = 30.0;
  static const double _sensitivity = 0.5; // Lower = more sensitive

  bool get isActive => _startPosition != null;
  double get cumulativeHorizontalDelta => _cumulativeHorizontalDelta;

  /// Call this on pointer down
  void start(Offset position, Size screenSize) {
    _startPosition = position;
    _screenSize = screenSize;
    _cumulativeHorizontalDelta = 0;
    _gestureDecided = false;
    _isVertical = false;
    _isHorizontal = false;
  }

  /// Call this on pointer move. Returns gesture result if threshold met.
  TouchGestureResult? update(Offset position) {
    if (_startPosition == null || _screenSize == null) return null;

    final dx = position.dx - _startPosition!.dx;
    final dy = position.dy - _startPosition!.dy;

    // Decide gesture direction once
    if (!_gestureDecided) {
      if (dy.abs() > _verticalThreshold && dy.abs() > dx.abs()) {
        _gestureDecided = true;
        _isVertical = true;
      } else if (dx.abs() > _horizontalThreshold && dx.abs() > dy.abs()) {
        _gestureDecided = true;
        _isHorizontal = true;
      }
      return null;
    }

    if (_isVertical) {
      final isRightHalf = _startPosition!.dx > _screenSize!.width / 2;
      final delta = -dy * _sensitivity; // Negative because swipe up = increase

      if (isRightHalf) {
        // Volume
        return TouchGestureResult(
          delta > 0 ? TouchGestureType.volumeUp : TouchGestureType.volumeDown,
          delta.abs() / _screenSize!.height * 100, // Percentage
        );
      } else {
        // Brightness
        return TouchGestureResult(
          delta > 0
              ? TouchGestureType.brightnessUp
              : TouchGestureType.brightnessDown,
          delta.abs() / _screenSize!.height,
        );
      }
    }

    if (_isHorizontal) {
      _cumulativeHorizontalDelta = dx;
      // Seek: 1 pixel = 0.1 seconds, max 120 seconds
      final seekSeconds = (dx * 0.1).clamp(-120.0, 120.0);
      return TouchGestureResult(
        seekSeconds > 0
            ? TouchGestureType.seekForward
            : TouchGestureType.seekBackward,
        seekSeconds.abs(),
      );
    }

    return null;
  }

  /// Call this on pointer up
  void end() {
    _startPosition = null;
    _screenSize = null;
    _gestureDecided = false;
    _isVertical = false;
    _isHorizontal = false;
  }

  /// Get which side the gesture started on
  bool get isRightSide =>
      _startPosition != null &&
      _screenSize != null &&
      _startPosition!.dx > _screenSize!.width / 2;
}
