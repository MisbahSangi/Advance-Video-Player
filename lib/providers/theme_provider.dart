import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemeColor {
  red,
  blue,
  purple,
  green,
  orange,
  pink,
}

class ThemeProvider extends ChangeNotifier {
  AppThemeColor _currentTheme = AppThemeColor.red;
  static const String _storageKey = 'app_theme_color';

  AppThemeColor get currentTheme => _currentTheme;

  Color get primaryColor => getColorForTheme(_currentTheme);

  ThemeProvider() {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final themeIndex = prefs.getInt(_storageKey) ?? 0;
      if (themeIndex >= 0 && themeIndex < AppThemeColor.values.length) {
        _currentTheme = AppThemeColor.values[themeIndex];
      }
    } catch (e) {
      debugPrint('Error loading theme: $e');
    }
    notifyListeners();
  }

  Future<void> setTheme(AppThemeColor theme) async {
    _currentTheme = theme;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_storageKey, theme.index);
    } catch (e) {
      debugPrint('Error saving theme: $e');
    }
  }

  Color getColorForTheme(AppThemeColor theme) {
    switch (theme) {
      case AppThemeColor.red:
        return const Color(0xFFE53935);
      case AppThemeColor.blue:
        return const Color(0xFF1E88E5);
      case AppThemeColor.purple:
        return const Color(0xFF8E24AA);
      case AppThemeColor.green:
        return const Color(0xFF43A047);
      case AppThemeColor.orange:
        return const Color(0xFFFB8C00);
      case AppThemeColor.pink:
        return const Color(0xFFD81B60);
    }
  }

  String getThemeName(AppThemeColor theme) {
    switch (theme) {
      case AppThemeColor.red:
        return 'Red';
      case AppThemeColor.blue:
        return 'Blue';
      case AppThemeColor.purple:
        return 'Purple';
      case AppThemeColor.green:
        return 'Green';
      case AppThemeColor.orange:
        return 'Orange';
      case AppThemeColor.pink:
        return 'Pink';
    }
  }

  IconData getThemeIcon(AppThemeColor theme) {
    switch (theme) {
      case AppThemeColor.red:
        return Icons.local_fire_department;
      case AppThemeColor.blue:
        return Icons.water_drop;
      case AppThemeColor.purple:
        return Icons.auto_awesome;
      case AppThemeColor.green:
        return Icons. eco;
      case AppThemeColor.orange:
        return Icons.wb_sunny;
      case AppThemeColor.pink:
        return Icons.favorite;
    }
  }
}