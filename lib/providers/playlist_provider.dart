import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../services/playlist_service.dart';

enum RepeatMode { none, all, one }

/// Smart playlist filter types
enum SmartPlaylistType {
  recentlyAdded,
  mostPlayed,
  longVideos,
  shortClips,
  audioOnly,
  networkStreams,
}

class PlaylistItem {
  final String id;
  final String path;
  final String name;
  final Duration? duration;
  final DateTime addedAt;
  final String? logoUrl;
  final String? groupTitle;
  final bool isLive;

  PlaylistItem({
    String? id,
    required this.path,
    required this.name,
    this.duration,
    DateTime? addedAt,
    this.logoUrl,
    this.groupTitle,
    this.isLive = false,
  })  : id = id ?? const Uuid().v4(),
        addedAt = addedAt ?? DateTime.now();

  bool get isNetworkStream =>
      path.startsWith('http://') ||
      path.startsWith('https://') ||
      path.startsWith('rtsp://') ||
      path.startsWith('rtmp://');

  Map<String, dynamic> toJson() => {
        'id': id,
        'path': path,
        'name': name,
        'durationMs': duration?.inMilliseconds,
        'addedAt': addedAt.toIso8601String(),
        'logoUrl': logoUrl,
        'groupTitle': groupTitle,
        'isLive': isLive,
      };

  factory PlaylistItem.fromJson(Map<String, dynamic> json) {
    return PlaylistItem(
      id: json['id'] as String?,
      path: json['path'] as String,
      name: json['name'] as String,
      duration: json['durationMs'] != null
          ? Duration(milliseconds: json['durationMs'] as int)
          : null,
      addedAt: json['addedAt'] != null
          ? DateTime.tryParse(json['addedAt'] as String)
          : null,
      logoUrl: json['logoUrl'] as String?,
      groupTitle: json['groupTitle'] as String?,
      isLive: json['isLive'] as bool? ?? false,
    );
  }
}

class PlaylistProvider extends ChangeNotifier {
  List<PlaylistItem> _items = [];
  int _currentIndex = -1;
  RepeatMode _repeatMode = RepeatMode.none;
  bool _isShuffled = false;
  List<int> _shuffleOrder = [];

  static const String _storageKey = 'playlist_items';

  // Getters
  List<PlaylistItem> get items => _items;
  int get currentIndex => _currentIndex;
  RepeatMode get repeatMode => _repeatMode;
  bool get isShuffled => _isShuffled;

  PlaylistItem? get currentItem {
    if (_currentIndex >= 0 && _currentIndex < _items.length) {
      return _items[_currentIndex];
    }
    return null;
  }

  /// Get unique group titles for filtering
  List<String> get groupTitles {
    final groups = <String>{};
    for (final item in _items) {
      if (item.groupTitle != null && item.groupTitle!.isNotEmpty) {
        groups.add(item.groupTitle!);
      }
    }
    return groups.toList()..sort();
  }

  /// Get items filtered by group
  List<PlaylistItem> getItemsByGroup(String? group) {
    if (group == null || group.isEmpty) {
      return _items;
    }
    return _items.where((item) => item.groupTitle == group).toList();
  }

  /// Audio file extensions for detection
  static const Set<String> _audioExtensions = {
    '.mp3',
    '.flac',
    '.wav',
    '.aac',
    '.ogg',
    '.m4a',
    '.wma',
    '.opus',
    '.aiff',
    '.ape',
    '.alac',
  };

  /// Get a smart playlist filtered by type.
  /// [playCountMap] is needed for MostPlayed (from HistoryProvider).
  List<PlaylistItem> getSmartPlaylist(
    SmartPlaylistType type, {
    Map<String, int> playCountMap = const {},
  }) {
    switch (type) {
      case SmartPlaylistType.recentlyAdded:
        final sorted = List<PlaylistItem>.from(_items)
          ..sort((a, b) => b.addedAt.compareTo(a.addedAt));
        return sorted.take(20).toList();

      case SmartPlaylistType.mostPlayed:
        if (playCountMap.isEmpty) return [];
        final played = _items
            .where((item) => (playCountMap[item.path] ?? 0) > 0)
            .toList()
          ..sort((a, b) =>
              (playCountMap[b.path] ?? 0).compareTo(playCountMap[a.path] ?? 0));
        return played.take(20).toList();

      case SmartPlaylistType.longVideos:
        return _items
            .where((item) =>
                item.duration != null && item.duration!.inMinutes >= 30)
            .toList();

      case SmartPlaylistType.shortClips:
        return _items
            .where((item) =>
                item.duration != null &&
                item.duration!.inMinutes < 5 &&
                item.duration!.inSeconds > 0)
            .toList();

      case SmartPlaylistType.audioOnly:
        return _items.where((item) {
          final ext = item.path.toLowerCase();
          final dotIndex = ext.lastIndexOf('.');
          if (dotIndex < 0) return false;
          return _audioExtensions.contains(ext.substring(dotIndex));
        }).toList();

      case SmartPlaylistType.networkStreams:
        return _items.where((item) => item.isNetworkStream).toList();
    }
  }

  PlaylistProvider() {
    _loadPlaylist();
  }

  Future<void> _loadPlaylist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_storageKey);

      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> jsonList = json.decode(jsonString);
        _items = jsonList
            .map((item) => PlaylistItem.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Error loading playlist: $e');
      _items = [];
    }
    notifyListeners();
  }

  Future<void> _savePlaylist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = _items.map((item) => item.toJson()).toList();
      await prefs.setString(_storageKey, json.encode(jsonList));
    } catch (e) {
      debugPrint('Error saving playlist: $e');
    }
  }

  void addFile(
    String path,
    String name, {
    Duration? duration,
    String? logoUrl,
    String? groupTitle,
    bool isLive = false,
  }) {
    // Check if already exists
    final existingIndex = _items.indexWhere((item) => item.path == path);
    if (existingIndex >= 0) return;

    final item = PlaylistItem(
      path: path,
      name: name,
      duration: duration,
      logoUrl: logoUrl,
      groupTitle: groupTitle,
      isLive: isLive,
    );

    _items.add(item);

    // If this is the first item, set it as current
    if (_items.length == 1) {
      _currentIndex = 0;
    }

    notifyListeners();
    _savePlaylist();
  }

  /// Bulk-add many files at once (single notify + single save).
  /// Used for large IPTV playlists to avoid thousands of rebuilds.
  void addFilesFromServiceItems(List<PlaylistServiceItem> serviceItems) {
    final existingPaths = _items.map((e) => e.path).toSet();
    int added = 0;

    for (final si in serviceItems) {
      if (existingPaths.contains(si.path)) continue;

      _items.add(PlaylistItem(
        path: si.path,
        name: si.name,
        duration: si.duration,
        logoUrl: si.logoUrl,
        groupTitle: si.groupTitle,
        isLive: si.isLive,
      ));
      existingPaths.add(si.path);
      added++;
    }

    if (added > 0) {
      if (_currentIndex < 0 && _items.isNotEmpty) {
        _currentIndex = 0;
      }
      notifyListeners();
      _savePlaylist();
    }
  }

  void removeAt(int index) {
    if (index >= 0 && index < _items.length) {
      _items.removeAt(index);

      // Adjust current index
      if (_currentIndex >= _items.length) {
        _currentIndex = _items.length - 1;
      } else if (index < _currentIndex) {
        _currentIndex--;
      } else if (index == _currentIndex) {
        if (_currentIndex >= _items.length) {
          _currentIndex = _items.length - 1;
        }
      }

      notifyListeners();
      _savePlaylist();
    }
  }

  void setCurrentIndex(int index) {
    if (index >= 0 && index < _items.length) {
      _currentIndex = index;
      notifyListeners();
    }
  }

  void next() {
    if (_items.isEmpty) return;

    if (_repeatMode == RepeatMode.one) {
      notifyListeners();
      return;
    }

    if (_isShuffled && _shuffleOrder.isNotEmpty) {
      final currentShuffleIndex = _shuffleOrder.indexOf(_currentIndex);
      if (currentShuffleIndex < _shuffleOrder.length - 1) {
        _currentIndex = _shuffleOrder[currentShuffleIndex + 1];
      } else if (_repeatMode == RepeatMode.all) {
        _currentIndex = _shuffleOrder.first;
      }
    } else {
      if (_currentIndex < _items.length - 1) {
        _currentIndex++;
      } else if (_repeatMode == RepeatMode.all) {
        _currentIndex = 0;
      }
    }

    notifyListeners();
  }

  void previous() {
    if (_items.isEmpty) return;

    if (_isShuffled && _shuffleOrder.isNotEmpty) {
      final currentShuffleIndex = _shuffleOrder.indexOf(_currentIndex);
      if (currentShuffleIndex > 0) {
        _currentIndex = _shuffleOrder[currentShuffleIndex - 1];
      } else if (_repeatMode == RepeatMode.all) {
        _currentIndex = _shuffleOrder.last;
      }
    } else {
      if (_currentIndex > 0) {
        _currentIndex--;
      } else if (_repeatMode == RepeatMode.all) {
        _currentIndex = _items.length - 1;
      }
    }

    notifyListeners();
  }

  void toggleShuffle() {
    _isShuffled = !_isShuffled;
    if (_isShuffled) {
      _shuffleOrder = List.generate(_items.length, (i) => i)..shuffle();
    } else {
      _shuffleOrder.clear();
    }
    notifyListeners();
  }

  void cycleRepeatMode() {
    switch (_repeatMode) {
      case RepeatMode.none:
        _repeatMode = RepeatMode.all;
        break;
      case RepeatMode.all:
        _repeatMode = RepeatMode.one;
        break;
      case RepeatMode.one:
        _repeatMode = RepeatMode.none;
        break;
    }
    notifyListeners();
  }

  void reorder(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }

    final item = _items.removeAt(oldIndex);
    _items.insert(newIndex, item);

    // Update current index if needed
    if (_currentIndex == oldIndex) {
      _currentIndex = newIndex;
    } else if (oldIndex < _currentIndex && newIndex >= _currentIndex) {
      _currentIndex--;
    } else if (oldIndex > _currentIndex && newIndex <= _currentIndex) {
      _currentIndex++;
    }

    notifyListeners();
    _savePlaylist();
  }

  void clear() {
    _items.clear();
    _currentIndex = -1;
    _shuffleOrder.clear();
    notifyListeners();
    _savePlaylist();
  }

  void updateDuration(String path, Duration duration) {
    final index = _items.indexWhere((item) => item.path == path);
    if (index >= 0) {
      final oldItem = _items[index];
      _items[index] = PlaylistItem(
        id: oldItem.id,
        path: oldItem.path,
        name: oldItem.name,
        duration: duration,
        addedAt: oldItem.addedAt,
        logoUrl: oldItem.logoUrl,
        groupTitle: oldItem.groupTitle,
        isLive: oldItem.isLive,
      );
      notifyListeners();
      _savePlaylist();
    }
  }

  // ==================== IMPORT / EXPORT ====================

  /// Import playlist from M3U/PLS file
  Future<int> importFromFile() async {
    try {
      final importedItems = await PlaylistService.instance.importPlaylist();

      if (importedItems == null || importedItems.isEmpty) {
        return 0;
      }

      int addedCount = 0;
      for (final item in importedItems) {
        // Check if already exists
        final existingIndex = _items.indexWhere((i) => i.path == item.path);
        if (existingIndex < 0) {
          _items.add(PlaylistItem(
            path: item.path,
            name: item.name,
            duration: item.duration,
            logoUrl: item.logoUrl,
            groupTitle: item.groupTitle,
            isLive: item.isLive,
          ));
          addedCount++;
        }
      }

      // If this is the first item(s), set current index
      if (_currentIndex < 0 && _items.isNotEmpty) {
        _currentIndex = 0;
      }

      if (addedCount > 0) {
        notifyListeners();
        _savePlaylist();
      }

      return addedCount;
    } catch (e) {
      debugPrint('Error importing playlist: $e');
      return 0;
    }
  }

  /// Export current playlist to M3U file
  Future<String?> exportToFile() async {
    if (_items.isEmpty) return null;

    try {
      final exportItems = _items
          .map((item) => PlaylistServiceItem(
                path: item.path,
                name: item.name,
                duration: item.duration,
                logoUrl: item.logoUrl,
                groupTitle: item.groupTitle,
                isLive: item.isLive,
              ))
          .toList();

      final result = await PlaylistService.instance.exportToM3U(
        items: exportItems,
        suggestedName: 'my_playlist.m3u',
      );

      return result;
    } catch (e) {
      debugPrint('Error exporting playlist: $e');
      return null;
    }
  }
}
