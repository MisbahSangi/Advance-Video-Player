import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StreamHistoryItem {
  final String url;
  final String?  title;
  final DateTime addedAt;

  StreamHistoryItem({
    required this.url,
    this.title,
    DateTime? addedAt,
  }) : addedAt = addedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'url': url,
    'title': title,
    'addedAt': addedAt.toIso8601String(),
  };

  factory StreamHistoryItem.fromJson(Map<String, dynamic> json) {
    return StreamHistoryItem(
      url: json['url'] as String,
      title: json['title'] as String?,
      addedAt: json['addedAt'] != null
          ?  DateTime.tryParse(json['addedAt'] as String)
          : null,
    );
  }
}

class StreamHistoryProvider extends ChangeNotifier {
  List<StreamHistoryItem> _items = [];
  static const String _storageKey = 'stream_history';
  static const int _maxItems = 20;

  List<StreamHistoryItem> get items => _items;

  StreamHistoryProvider() {
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs. getString(_storageKey);

      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> jsonList = json. decode(jsonString);
        _items = jsonList
            .map((item) => StreamHistoryItem.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Error loading stream history: $e');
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
      debugPrint('Error saving stream history: $e');
    }
  }

  void addItem(String url, {String? title}) {
    // Remove existing item with same URL
    _items.removeWhere((item) => item.url == url);

    // Add new item at the beginning
    _items. insert(0, StreamHistoryItem(url: url, title:  title));

    // Limit size
    if (_items.length > _maxItems) {
      _items = _items.sublist(0, _maxItems);
    }

    notifyListeners();
    _saveHistory();
  }

  void removeItem(String url) {
    _items.removeWhere((item) => item.url == url);
    notifyListeners();
    _saveHistory();
  }

  void clearAll() {
    _items.clear();
    notifyListeners();
    _saveHistory();
  }
}