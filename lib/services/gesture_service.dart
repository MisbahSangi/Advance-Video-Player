import 'dart:math';
import 'package:flutter/material.dart';

/// Gesture types recognized by the gesture service
enum GestureAction {
  none,
  volumeUp,
  volumeDown,
  seekForward,
  seekBack,
  loop,
  next,
}

/// Result of a completed gesture
class GestureResult {
  final GestureAction action;
  final String label;
  final IconData icon;

  const GestureResult({
    required this.action,
    required this.label,
    required this.icon,
  });
}

/// Detects mouse gestures drawn while holding right-click.
///
/// Gestures:
/// - Swipe up → Volume Up
/// - Swipe down → Volume Down
/// - Swipe left → Seek Back
/// - Swipe right → Seek Forward
/// - Draw "L" (down then right) → Loop
/// - Draw "V" (down-right then up-right) → Next
class GestureService {
  // Minimum distance to consider it a gesture (in pixels)
  static const double _minDistance = 40.0;

  // Points collected during the gesture
  final List<Offset> _points = [];

  /// Whether a gesture is currently being tracked
  bool get isTracking => _points.isNotEmpty;

  /// The collected points (for trail visualization)
  List<Offset> get points => List.unmodifiable(_points);

  /// Start tracking a new gesture
  void startGesture(Offset point) {
    _points.clear();
    _points.add(point);
  }

  /// Add a point to the current gesture
  void addPoint(Offset point) {
    if (_points.isEmpty) return;
    // Only add if moved enough to avoid noise
    if ((_points.last - point).distance > 2.0) {
      _points.add(point);
    }
  }

  /// End the gesture and return the detected action
  GestureResult endGesture() {
    if (_points.length < 3) {
      _points.clear();
      return const GestureResult(
        action: GestureAction.none,
        label: '',
        icon: Icons.gesture,
      );
    }

    final result = _detectGesture();
    _points.clear();
    return result;
  }

  /// Cancel the current gesture
  void cancel() {
    _points.clear();
  }

  GestureResult _detectGesture() {
    // Break the gesture into segments and find direction changes
    final segments = _getSegments();

    if (segments.isEmpty) {
      return const GestureResult(
        action: GestureAction.none,
        label: '',
        icon: Icons.gesture,
      );
    }

    // Check for compound gestures first (L, V)
    if (segments.length >= 2) {
      final first = segments[0];
      final second = segments[1];

      // "L" shape: down then right
      if (first == _Direction.down && second == _Direction.right) {
        return const GestureResult(
          action: GestureAction.loop,
          label: 'Loop A-B',
          icon: Icons.loop,
        );
      }

      // "V" shape: down-right then up-right (or down then up)
      if ((first == _Direction.down || first == _Direction.downRight) &&
          (second == _Direction.up || second == _Direction.upRight)) {
        return const GestureResult(
          action: GestureAction.next,
          label: 'Next Track',
          icon: Icons.skip_next,
        );
      }
    }

    // Simple single-direction gestures
    final primary = _getPrimaryDirection();

    switch (primary) {
      case _Direction.up:
        return const GestureResult(
          action: GestureAction.volumeUp,
          label: 'Volume Up',
          icon: Icons.volume_up,
        );
      case _Direction.down:
        return const GestureResult(
          action: GestureAction.volumeDown,
          label: 'Volume Down',
          icon: Icons.volume_down,
        );
      case _Direction.left:
        return const GestureResult(
          action: GestureAction.seekBack,
          label: 'Seek Back',
          icon: Icons.fast_rewind,
        );
      case _Direction.right:
        return const GestureResult(
          action: GestureAction.seekForward,
          label: 'Seek Forward',
          icon: Icons.fast_forward,
        );
      default:
        return const GestureResult(
          action: GestureAction.none,
          label: '',
          icon: Icons.gesture,
        );
    }
  }

  /// Get the primary direction from start to end
  _Direction _getPrimaryDirection() {
    if (_points.length < 2) return _Direction.none;

    final start = _points.first;
    final end = _points.last;
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;

    if (dx.abs() < _minDistance && dy.abs() < _minDistance) {
      return _Direction.none;
    }

    // Determine primary axis
    if (dx.abs() > dy.abs()) {
      return dx > 0 ? _Direction.right : _Direction.left;
    } else {
      return dy > 0 ? _Direction.down : _Direction.up;
    }
  }

  /// Break the path into directional segments (detect corners)
  List<_Direction> _getSegments() {
    if (_points.length < 3) return [];

    final segments = <_Direction>[];
    const windowSize = 8;
    _Direction? currentDir;
    int segmentStart = 0;

    for (int i = windowSize; i < _points.length; i++) {
      final segStart = _points[max(0, i - windowSize)];
      final segEnd = _points[i];
      final dx = segEnd.dx - segStart.dx;
      final dy = segEnd.dy - segStart.dy;

      if (dx.abs() < 5 && dy.abs() < 5) continue;

      _Direction dir;
      final angle = atan2(dy, dx);

      if (angle.abs() < pi / 6) {
        dir = _Direction.right;
      } else if ((angle - pi).abs() < pi / 6 || (angle + pi).abs() < pi / 6) {
        dir = _Direction.left;
      } else if (angle > pi / 3 && angle < 2 * pi / 3) {
        dir = _Direction.down;
      } else if (angle < -pi / 3 && angle > -2 * pi / 3) {
        dir = _Direction.up;
      } else if (angle > 0 && angle <= pi / 3) {
        dir = _Direction.downRight;
      } else if (angle < 0 && angle >= -pi / 3) {
        dir = _Direction.upRight;
      } else {
        dir = _Direction.none;
      }

      if (dir != currentDir && dir != _Direction.none) {
        // Check if the segment is long enough
        if (currentDir != null) {
          final dist = (_points[i] - _points[segmentStart]).distance;
          if (dist >= _minDistance * 0.5) {
            segments.add(currentDir);
          }
        }
        currentDir = dir;
        segmentStart = i;
      }
    }

    // Add last segment
    if (currentDir != null) {
      final dist = (_points.last - _points[segmentStart]).distance;
      if (dist >= _minDistance * 0.5) {
        segments.add(currentDir);
      }
    }

    return segments;
  }
}

enum _Direction {
  none,
  up,
  down,
  left,
  right,
  upRight,
  downRight,
}
