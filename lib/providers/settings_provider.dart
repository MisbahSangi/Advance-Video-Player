import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/subtitle_download_service.dart';

class SettingsProvider extends ChangeNotifier {
  // --- General Settings (Original) ---
  bool _isDarkMode = true;
  bool _autoPlay = true;
  bool _rememberPosition = true;
  double _defaultVolume = 100.0;

  // --- API Keys ---
  String _openSubtitlesApiKey = '';

  // --- Subtitle Settings (New) ---
  double _subtitleSize = 24.0;
  Color _subtitleColor = Colors.white;
  bool _subtitleBold = false;
  bool _subtitleItalic = false;
  bool _subtitleOutline = true;
  Color _subtitleOutlineColor = Colors.black;
  double _subtitleBackgroundOpacity = 0.0;
  Color _subtitleBackgroundColor = Colors.black;
  int _subtitlePosition = 90;
  TextAlign _subtitleAlignment = TextAlign.center;

  // --- Getters ---

  // General
  bool get isDarkMode => _isDarkMode;
  bool get autoPlay => _autoPlay;
  bool get rememberPosition => _rememberPosition;
  double get defaultVolume => _defaultVolume;
  String get openSubtitlesApiKey => _openSubtitlesApiKey;

  // Subtitles
  double get subtitleSize => _subtitleSize;
  Color get subtitleColor => _subtitleColor;
  bool get subtitleBold => _subtitleBold;
  bool get subtitleItalic => _subtitleItalic;
  bool get subtitleOutline => _subtitleOutline;
  Color get subtitleOutlineColor => _subtitleOutlineColor;
  double get subtitleBackgroundOpacity => _subtitleBackgroundOpacity;
  Color get subtitleBackgroundColor => _subtitleBackgroundColor;
  int get subtitlePosition => _subtitlePosition;
  TextAlign get subtitleAlignment => _subtitleAlignment;

  SettingsProvider() {
    _loadSettings();
  }

  // --- Persistence Logic ---

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // Load General
    _isDarkMode = prefs.getBool('isDarkMode') ?? true;
    _autoPlay = prefs.getBool('autoPlay') ?? true;
    _rememberPosition = prefs.getBool('rememberPosition') ?? true;
    _defaultVolume = prefs.getDouble('defaultVolume') ?? 100.0;

    // Load API key
    _openSubtitlesApiKey = prefs.getString('openSubtitlesApiKey') ?? '';
    if (_openSubtitlesApiKey.isNotEmpty) {
      SubtitleDownloadService.setApiKey(_openSubtitlesApiKey);
    }

    // Load Subtitles
    _subtitleSize = prefs.getDouble('subtitleSize') ?? 24.0;

    // FIX: Replaced .value with .toARGB32() for default values
    _subtitleColor =
        Color(prefs.getInt('subtitleColor') ?? Colors.white.toARGB32());

    _subtitleBold = prefs.getBool('subtitleBold') ?? false;
    _subtitleItalic = prefs.getBool('subtitleItalic') ?? false;
    _subtitleOutline = prefs.getBool('subtitleOutline') ?? true;

    // FIX: Replaced .value with .toARGB32()
    _subtitleOutlineColor =
        Color(prefs.getInt('subtitleOutlineColor') ?? Colors.black.toARGB32());

    _subtitleBackgroundOpacity =
        prefs.getDouble('subtitleBackgroundOpacity') ?? 0.0;

    // FIX: Replaced .value with .toARGB32()
    _subtitleBackgroundColor = Color(
        prefs.getInt('subtitleBackgroundColor') ?? Colors.black.toARGB32());

    _subtitlePosition = prefs.getInt('subtitlePosition') ?? 90;

    // Load Alignment
    int alignIndex =
        prefs.getInt('subtitleAlignment') ?? TextAlign.center.index;
    _subtitleAlignment = TextAlign.values.length > alignIndex
        ? TextAlign.values[alignIndex]
        : TextAlign.center;

    notifyListeners();
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // Save General
    await prefs.setBool('isDarkMode', _isDarkMode);
    await prefs.setBool('autoPlay', _autoPlay);
    await prefs.setBool('rememberPosition', _rememberPosition);
    await prefs.setDouble('defaultVolume', _defaultVolume);
    await prefs.setString('openSubtitlesApiKey', _openSubtitlesApiKey);

    // Save Subtitles
    await prefs.setDouble('subtitleSize', _subtitleSize);

    // FIX: Replaced .value with .toARGB32() to save color as int
    await prefs.setInt('subtitleColor', _subtitleColor.toARGB32());

    await prefs.setBool('subtitleBold', _subtitleBold);
    await prefs.setBool('subtitleItalic', _subtitleItalic);
    await prefs.setBool('subtitleOutline', _subtitleOutline);

    // FIX: Replaced .value with .toARGB32()
    await prefs.setInt(
        'subtitleOutlineColor', _subtitleOutlineColor.toARGB32());

    await prefs.setDouble(
        'subtitleBackgroundOpacity', _subtitleBackgroundOpacity);

    // FIX: Replaced .value with .toARGB32()
    await prefs.setInt(
        'subtitleBackgroundColor', _subtitleBackgroundColor.toARGB32());

    await prefs.setInt('subtitlePosition', _subtitlePosition);
    await prefs.setInt('subtitleAlignment', _subtitleAlignment.index);
  }

  // --- Setters / Methods ---

  // General Methods
  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    _saveSettings();
    notifyListeners();
  }

  void setAutoPlay(bool value) {
    _autoPlay = value;
    _saveSettings();
    notifyListeners();
  }

  void setRememberPosition(bool value) {
    _rememberPosition = value;
    _saveSettings();
    notifyListeners();
  }

  void setDefaultVolume(double value) {
    _defaultVolume = value;
    _saveSettings();
    notifyListeners();
  }

  // Subtitle Methods
  void setSubtitleSize(double size) {
    _subtitleSize = size.clamp(12.0, 48.0);
    notifyListeners();
    _saveSettings();
  }

  void setSubtitleColor(Color color) {
    _subtitleColor = color;
    notifyListeners();
    _saveSettings();
  }

  void setSubtitleBold(bool bold) {
    _subtitleBold = bold;
    notifyListeners();
    _saveSettings();
  }

  void setSubtitleItalic(bool italic) {
    _subtitleItalic = italic;
    notifyListeners();
    _saveSettings();
  }

  void setSubtitleOutline(bool outline) {
    _subtitleOutline = outline;
    notifyListeners();
    _saveSettings();
  }

  void setSubtitleOutlineColor(Color color) {
    _subtitleOutlineColor = color;
    notifyListeners();
    _saveSettings();
  }

  void setSubtitleBackgroundOpacity(double opacity) {
    _subtitleBackgroundOpacity = opacity.clamp(0.0, 1.0);
    notifyListeners();
    _saveSettings();
  }

  void setSubtitleBackgroundColor(Color color) {
    _subtitleBackgroundColor = color;
    notifyListeners();
    _saveSettings();
  }

  void setSubtitlePosition(int position) {
    _subtitlePosition = position.clamp(0, 100);
    notifyListeners();
    _saveSettings();
  }

  void setSubtitleAlignment(TextAlign alignment) {
    _subtitleAlignment = alignment;
    notifyListeners();
    _saveSettings();
  }

  void resetSubtitleSettings() {
    _subtitleSize = 24.0;
    _subtitleColor = Colors.white;
    _subtitleBold = false;
    _subtitleItalic = false;
    _subtitleOutline = true;
    _subtitleOutlineColor = Colors.black;
    _subtitleBackgroundOpacity = 0.0;
    _subtitleBackgroundColor = Colors.black;
    _subtitlePosition = 90;
    _subtitleAlignment = TextAlign.center;
    notifyListeners();
    _saveSettings();
  }

  void setOpenSubtitlesApiKey(String key) {
    _openSubtitlesApiKey = key.trim();
    SubtitleDownloadService.setApiKey(_openSubtitlesApiKey);
    _saveSettings();
    notifyListeners();
  }
}
