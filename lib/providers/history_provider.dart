import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WatchHistoryItem {
  final String path;
  final String? name;
  final Duration? position;
  final Duration? duration;
  final DateTime? lastWatched;

  WatchHistoryItem({
    required this.path,
    this.name,
    this.position,
    this.duration,
    this.lastWatched,
  });

  double get progress {
    if (position == null || duration == null) return 0.0;
    if (duration!.inMilliseconds == 0) return 0.0;
    return position!.inMilliseconds / duration!.inMilliseconds;
  }

  Map<String, dynamic> toJson() => {
        'path': path,
        'name': name,
        'positionMs': position?.inMilliseconds,
        'durationMs': duration?.inMilliseconds,
        'lastWatched': lastWatched?.toIso8601String(),
      };

  factory WatchHistoryItem.fromJson(Map<String, dynamic> json) {
    return WatchHistoryItem(
      path: json['path'] as String,
      name: json['name'] as String?,
      position: json['positionMs'] != null
          ? Duration(milliseconds: json['positionMs'] as int)
          : null,
      duration: json['durationMs'] != null
          ? Duration(milliseconds: json['durationMs'] as int)
          : null,
      lastWatched: json['lastWatched'] != null
          ? DateTime.tryParse(json['lastWatched'] as String)
          : null,
    );
  }

  WatchHistoryItem copyWith({
    String? path,
    String? name,
    Duration? position,
    Duration? duration,
    DateTime? lastWatched,
  }) {
    return WatchHistoryItem(
      path: path ?? this.path,
      name: name ?? this.name,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      lastWatched: lastWatched ?? this.lastWatched,
    );
  }
}

class HistoryProvider extends ChangeNotifier {
  List<WatchHistoryItem> _items = [];
  static const String _storageKey = 'watch_history';
  static const String _statsKey = 'playback_stats';
  static const int _maxItems = 50;

  // Playback statistics
  Duration _totalWatchTime = Duration.zero;
  Map<String, int> _playCountMap = {};

  List<WatchHistoryItem> get items => _items;
  Duration get totalWatchTime => _totalWatchTime;
  Map<String, int> get playCountMap => _playCountMap;

  HistoryProvider() {
    _loadHistory();
    _loadStats();
  }

  // ==================== STATISTICS GETTERS ====================

  /// Total watch time formatted as a readable string
  String get totalWatchTimeFormatted {
    final hours = _totalWatchTime.inHours;
    final minutes = _totalWatchTime.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  /// Total number of unique videos watched
  int get uniqueVideosWatched => _playCountMap.keys.length;

  /// Total play count across all items
  int get totalPlayCount =>
      _playCountMap.values.fold(0, (sum, count) => sum + count);

  /// Get the most played items sorted by play count
  List<MapEntry<String, int>> get mostPlayedEntries {
    final entries = _playCountMap.entries.toList();
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries.take(10).toList();
  }

  /// Get most played items as WatchHistoryItems
  List<WatchHistoryItem> get mostPlayedItems {
    final topEntries = mostPlayedEntries;
    final result = <WatchHistoryItem>[];
    for (final entry in topEntries) {
      final item = _items.where((i) => i.path == entry.key).firstOrNull;
      if (item != null) {
        result.add(item);
      }
    }
    return result;
  }

  /// Get play count for a specific path
  int getPlayCount(String path) => _playCountMap[path] ?? 0;

  /// Get recently watched items (last 7 days)
  List<WatchHistoryItem> get recentlyWatched {
    final sevenDaysAgo = DateTime.now().subtract(const Duration(days: 7));
    return _items.where((item) {
      if (item.lastWatched == null) return false;
      return item.lastWatched!.isAfter(sevenDaysAgo);
    }).toList();
  }

  /// Get items watched today
  List<WatchHistoryItem> get watchedToday {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    return _items.where((item) {
      if (item.lastWatched == null) return false;
      return item.lastWatched!.isAfter(startOfDay);
    }).toList();
  }

  // ==================== STATISTICS TRACKING ====================

  /// Record a play session duration
  void addWatchTime(Duration duration) {
    if (duration.inSeconds < 1) return;
    _totalWatchTime += duration;
    _saveStats();
    notifyListeners();
  }

  /// Increment play count for a path
  void incrementPlayCount(String path) {
    _playCountMap[path] = (_playCountMap[path] ?? 0) + 1;
    _saveStats();
    notifyListeners();
  }

  /// Reset all statistics
  void resetStats() {
    _totalWatchTime = Duration.zero;
    _playCountMap = {};
    _saveStats();
    notifyListeners();
  }

  // ==================== STATS PERSISTENCE ====================

  Future<void> _loadStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _totalWatchTime = Duration(
        milliseconds: prefs.getInt('${_statsKey}_totalMs') ?? 0,
      );

      final playCountJson = prefs.getString('${_statsKey}_playCounts');
      if (playCountJson != null && playCountJson.isNotEmpty) {
        final decoded = json.decode(playCountJson) as Map<String, dynamic>;
        _playCountMap =
            decoded.map((key, value) => MapEntry(key, value as int));
      }
    } catch (e) {
      debugPrint('Error loading stats: $e');
    }
    notifyListeners();
  }

  Future<void> _saveStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
          '${_statsKey}_totalMs', _totalWatchTime.inMilliseconds);
      await prefs.setString(
          '${_statsKey}_playCounts', json.encode(_playCountMap));
    } catch (e) {
      debugPrint('Error saving stats: $e');
    }
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_storageKey);

      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> jsonList = json.decode(jsonString);
        _items = jsonList
            .map((item) =>
                WatchHistoryItem.fromJson(item as Map<String, dynamic>))
            .toList();

        // Sort by last watched (most recent first)
        _items.sort((a, b) {
          if (a.lastWatched == null && b.lastWatched == null) return 0;
          if (a.lastWatched == null) return 1;
          if (b.lastWatched == null) return -1;
          return b.lastWatched!.compareTo(a.lastWatched!);
        });
      }
    } catch (e) {
      debugPrint('Error loading watch history: $e');
      _items = [];
    }
    notifyListeners();
  }

  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = _items.map((item) => item.toJson()).toList();
      await prefs.setString(_storageKey, json.encode(jsonList));
    } catch (e) {
      debugPrint('Error saving watch history: $e');
    }
  }

  /// Add or update a video in history
  void updateProgress({
    required String path,
    required String name,
    required Duration position,
    required Duration duration,
  }) {
    // Don't save if position is at the very beginning or very end
    if (position.inSeconds < 5) return;
    if (duration.inSeconds > 0 &&
        (duration.inSeconds - position.inSeconds) < 5) {
      // Video completed, optionally remove from history
      removeItem(path);
      return;
    }

    final existingIndex = _items.indexWhere((item) => item.path == path);

    final newItem = WatchHistoryItem(
      path: path,
      name: name,
      position: position,
      duration: duration,
      lastWatched: DateTime.now(),
    );

    if (existingIndex >= 0) {
      _items[existingIndex] = newItem;
    } else {
      _items.insert(0, newItem);

      // Limit history size
      if (_items.length > _maxItems) {
        _items = _items.sublist(0, _maxItems);
      }
    }

    // Sort by last watched
    _items.sort((a, b) {
      if (a.lastWatched == null && b.lastWatched == null) return 0;
      if (a.lastWatched == null) return 1;
      if (b.lastWatched == null) return -1;
      return b.lastWatched!.compareTo(a.lastWatched!);
    });

    notifyListeners();
    _saveHistory();
  }

  /// Get history item for a specific path
  WatchHistoryItem? getItem(String path) {
    try {
      return _items.firstWhere((item) => item.path == path);
    } catch (_) {
      return null;
    }
  }

  /// Remove a specific item from history
  void removeItem(String path) {
    _items.removeWhere((item) => item.path == path);
    notifyListeners();
    _saveHistory();
  }

  /// Clear all history
  void clearAll() {
    _items.clear();
    notifyListeners();
    _saveHistory();
  }

  /// Get recently watched items (limited count)
  List<WatchHistoryItem> getRecentItems({int count = 5}) {
    return _items.take(count).toList();
  }
}
