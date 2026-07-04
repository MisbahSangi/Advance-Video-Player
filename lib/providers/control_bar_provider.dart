import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Represents a single button in the control bar
class ControlBarButton {
  final String id;
  final String label;
  final String iconName;
  bool visible;

  ControlBarButton({
    required this.id,
    required this.label,
    required this.iconName,
    this.visible = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'iconName': iconName,
        'visible': visible,
      };

  factory ControlBarButton.fromJson(Map<String, dynamic> json) {
    return ControlBarButton(
      id: json['id'],
      label: json['label'],
      iconName: json['iconName'],
      visible: json['visible'] ?? true,
    );
  }
}

class ControlBarProvider extends ChangeNotifier {
  static const String _prefsKey = 'control_bar_config';

  List<ControlBarButton> _buttons = [];
  SharedPreferences? _prefsCache;

  List<ControlBarButton> get buttons => _buttons;
  List<ControlBarButton> get visibleButtons =>
      _buttons.where((b) => b.visible).toList();

  ControlBarProvider() {
    _buttons = _defaultButtons();
    _loadConfig();
  }

  /// Default control bar button configuration
  static List<ControlBarButton> _defaultButtons() {
    return [
      ControlBarButton(
          id: 'screenshot', label: 'Screenshot', iconName: 'camera_alt'),
      ControlBarButton(id: 'loop', label: 'A-B Loop', iconName: 'repeat'),
      ControlBarButton(id: 'speed', label: 'Speed', iconName: 'speed'),
      ControlBarButton(
          id: 'playlist', label: 'Playlist', iconName: 'playlist_play'),
      ControlBarButton(
          id: 'fullscreen', label: 'Fullscreen', iconName: 'fullscreen'),
      ControlBarButton(id: 'settings', label: 'Settings', iconName: 'settings'),
    ];
  }

  /// The list of all possible button IDs in default order
  static const List<String> allButtonIds = [
    'screenshot',
    'loop',
    'speed',
    'playlist',
    'fullscreen',
    'settings',
  ];

  /// Check if a specific button is visible
  bool isButtonVisible(String id) {
    final btn = _buttons.firstWhere(
      (b) => b.id == id,
      orElse: () => ControlBarButton(id: id, label: '', iconName: ''),
    );
    return btn.visible;
  }

  /// Toggle visibility for a button
  void toggleButton(String id) {
    final idx = _buttons.indexWhere((b) => b.id == id);
    if (idx != -1) {
      _buttons[idx].visible = !_buttons[idx].visible;
      notifyListeners();
      _saveConfig();
    }
  }

  /// Set visibility for a button
  void setButtonVisible(String id, bool visible) {
    final idx = _buttons.indexWhere((b) => b.id == id);
    if (idx != -1) {
      _buttons[idx].visible = visible;
      notifyListeners();
      _saveConfig();
    }
  }

  /// Reorder buttons
  void reorderButtons(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    final item = _buttons.removeAt(oldIndex);
    _buttons.insert(newIndex, item);
    notifyListeners();
    _saveConfig();
  }

  /// Reset to default configuration
  void resetToDefault() {
    _buttons = _defaultButtons();
    notifyListeners();
    _saveConfig();
  }

  /// Load configuration from SharedPreferences
  Future<void> _loadConfig() async {
    try {
      final prefs = _prefsCache ?? await SharedPreferences.getInstance();
      _prefsCache = prefs;

      final jsonStr = prefs.getString(_prefsKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final List<dynamic> jsonList = json.decode(jsonStr);
        final loaded =
            jsonList.map((j) => ControlBarButton.fromJson(j)).toList();

        // Merge with defaults: keep order/visibility from saved,
        // but add any new buttons that weren't saved before
        final savedIds = loaded.map((b) => b.id).toSet();
        final defaults = _defaultButtons();

        final merged = <ControlBarButton>[];
        for (final btn in loaded) {
          // Only keep buttons that are still in the default set
          if (allButtonIds.contains(btn.id)) {
            merged.add(btn);
          }
        }
        // Add any new defaults not in saved config
        for (final def in defaults) {
          if (!savedIds.contains(def.id)) {
            merged.add(def);
          }
        }

        _buttons = merged;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading control bar config: $e');
    }
  }

  /// Save configuration to SharedPreferences
  Future<void> _saveConfig() async {
    try {
      final prefs = _prefsCache ?? await SharedPreferences.getInstance();
      _prefsCache = prefs;

      final jsonStr = json.encode(_buttons.map((b) => b.toJson()).toList());
      await prefs.setString(_prefsKey, jsonStr);
    } catch (e) {
      debugPrint('Error saving control bar config: $e');
    }
  }
}
