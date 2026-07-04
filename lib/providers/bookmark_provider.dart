import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Bookmark {
  final String mediaUri;
  final String mediaName;
  final Duration position;
  final String label;
  final DateTime createdAt;

  Bookmark({
    required this.mediaUri,
    required this.mediaName,
    required this.position,
    required this.label,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'mediaUri': mediaUri,
        'mediaName': mediaName,
        'positionMs': position.inMilliseconds,
        'label': label,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Bookmark.fromJson(Map<String, dynamic> json) => Bookmark(
        mediaUri: json['mediaUri'] as String,
        mediaName: json['mediaName'] as String,
        position: Duration(milliseconds: json['positionMs'] as int),
        label: json['label'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  String get formattedPosition {
    final h = position.inHours;
    final m = position.inMinutes.remainder(60);
    final s = position.inSeconds.remainder(60);
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class BookmarkProvider extends ChangeNotifier {
  List<Bookmark> _bookmarks = [];

  List<Bookmark> get bookmarks => _bookmarks;

  /// Get bookmarks for a specific media URI
  List<Bookmark> bookmarksFor(String mediaUri) {
    return _bookmarks.where((b) => b.mediaUri == mediaUri).toList()
      ..sort((a, b) => a.position.compareTo(b.position));
  }

  /// Check if a media has any bookmarks
  bool hasBookmarks(String mediaUri) {
    return _bookmarks.any((b) => b.mediaUri == mediaUri);
  }

  BookmarkProvider() {
    _loadBookmarks();
  }

  Future<void> _loadBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString('bookmarks');
      if (json != null) {
        final list = jsonDecode(json) as List;
        _bookmarks = list
            .map((e) => Bookmark.fromJson(e as Map<String, dynamic>))
            .toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading bookmarks: $e');
    }
  }

  Future<void> _saveBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = jsonEncode(_bookmarks.map((b) => b.toJson()).toList());
      await prefs.setString('bookmarks', json);
    } catch (e) {
      debugPrint('Error saving bookmarks: $e');
    }
  }

  Future<void> addBookmark({
    required String mediaUri,
    required String mediaName,
    required Duration position,
    String? label,
  }) async {
    final bookmark = Bookmark(
      mediaUri: mediaUri,
      mediaName: mediaName,
      position: position,
      label: label ?? 'Bookmark at ${_formatPosition(position)}',
      createdAt: DateTime.now(),
    );
    _bookmarks.add(bookmark);
    notifyListeners();
    await _saveBookmarks();
  }

  Future<void> removeBookmark(Bookmark bookmark) async {
    _bookmarks.remove(bookmark);
    notifyListeners();
    await _saveBookmarks();
  }

  Future<void> clearBookmarksFor(String mediaUri) async {
    _bookmarks.removeWhere((b) => b.mediaUri == mediaUri);
    notifyListeners();
    await _saveBookmarks();
  }

  Future<void> clearAllBookmarks() async {
    _bookmarks.clear();
    notifyListeners();
    await _saveBookmarks();
  }

  Future<void> renameBookmark(Bookmark bookmark, String newLabel) async {
    final index = _bookmarks.indexOf(bookmark);
    if (index != -1) {
      _bookmarks[index] = Bookmark(
        mediaUri: bookmark.mediaUri,
        mediaName: bookmark.mediaName,
        position: bookmark.position,
        label: newLabel,
        createdAt: bookmark.createdAt,
      );
      notifyListeners();
      await _saveBookmarks();
    }
  }

  String _formatPosition(Duration pos) {
    final h = pos.inHours;
    final m = pos.inMinutes.remainder(60);
    final s = pos.inSeconds.remainder(60);
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}
