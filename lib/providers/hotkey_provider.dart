import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

enum PlayerAction {
  playPause,
  seekForward5,
  seekForward10,
  seekBackward5,
  seekBackward10,
  volumeUp,
  volumeDown,
  toggleMute,
  toggleFullscreen,
  nextTrack,
  previousTrack,
  toggleSubtitles,
  togglePiP,
  speedUp,
  speedDown,
  takeScreenshot,
  showPlaylist,
  showHelp,
  openFile,
  frameForward,
  frameBackward,
  toggleAlwaysOnTop,
  goToTime,
}

class HotkeyBinding {
  final LogicalKeyboardKey key;
  final bool ctrl;
  final bool shift;
  final bool alt;

  HotkeyBinding({
    required this.key,
    this.ctrl = false,
    this.shift = false,
    this.alt = false,
  });

  Map<String, dynamic> toJson() => {
        'keyId': key.keyId,
        'ctrl': ctrl,
        'shift': shift,
        'alt': alt,
      };

  factory HotkeyBinding.fromJson(Map<String, dynamic> json) {
    return HotkeyBinding(
      key: LogicalKeyboardKey(json['keyId'] as int),
      ctrl: json['ctrl'] as bool? ?? false,
      shift: json['shift'] as bool? ?? false,
      alt: json['alt'] as bool? ?? false,
    );
  }

  bool matches(
      LogicalKeyboardKey pressedKey, Set<LogicalKeyboardKey> keysPressed) {
    if (key != pressedKey) return false;

    final ctrlPressed = keysPressed.contains(LogicalKeyboardKey.controlLeft) ||
        keysPressed.contains(LogicalKeyboardKey.controlRight);
    final shiftPressed = keysPressed.contains(LogicalKeyboardKey.shiftLeft) ||
        keysPressed.contains(LogicalKeyboardKey.shiftRight);
    final altPressed = keysPressed.contains(LogicalKeyboardKey.altLeft) ||
        keysPressed.contains(LogicalKeyboardKey.altRight);

    return ctrl == ctrlPressed && shift == shiftPressed && alt == altPressed;
  }
}

class HotkeyProvider extends ChangeNotifier {
  Map<PlayerAction, HotkeyBinding> _hotkeys = {};
  static const String _storageKey = 'hotkey_bindings';

  Map<PlayerAction, HotkeyBinding> get hotkeys => _hotkeys;

  HotkeyProvider() {
    _loadHotkeys();
  }

  // Default hotkey bindings
  static Map<PlayerAction, HotkeyBinding> get defaultHotkeys => {
        PlayerAction.playPause: HotkeyBinding(key: LogicalKeyboardKey.space),
        PlayerAction.seekForward5:
            HotkeyBinding(key: LogicalKeyboardKey.arrowRight),
        PlayerAction.seekForward10:
            HotkeyBinding(key: LogicalKeyboardKey.arrowRight, ctrl: true),
        PlayerAction.seekBackward5:
            HotkeyBinding(key: LogicalKeyboardKey.arrowLeft),
        PlayerAction.seekBackward10:
            HotkeyBinding(key: LogicalKeyboardKey.arrowLeft, ctrl: true),
        PlayerAction.volumeUp: HotkeyBinding(key: LogicalKeyboardKey.arrowUp),
        PlayerAction.volumeDown:
            HotkeyBinding(key: LogicalKeyboardKey.arrowDown),
        PlayerAction.toggleMute: HotkeyBinding(key: LogicalKeyboardKey.keyM),
        PlayerAction.toggleFullscreen:
            HotkeyBinding(key: LogicalKeyboardKey.keyF),
        PlayerAction.nextTrack: HotkeyBinding(key: LogicalKeyboardKey.keyN),
        PlayerAction.previousTrack: HotkeyBinding(key: LogicalKeyboardKey.keyP),
        PlayerAction.toggleSubtitles:
            HotkeyBinding(key: LogicalKeyboardKey.keyS),
        PlayerAction.togglePiP: HotkeyBinding(key: LogicalKeyboardKey.keyI),
        PlayerAction.speedUp:
            HotkeyBinding(key: LogicalKeyboardKey.bracketRight),
        PlayerAction.speedDown:
            HotkeyBinding(key: LogicalKeyboardKey.bracketLeft),
        PlayerAction.takeScreenshot:
            HotkeyBinding(key: LogicalKeyboardKey.keyC, ctrl: true),
        PlayerAction.showPlaylist: HotkeyBinding(key: LogicalKeyboardKey.keyL),
        PlayerAction.showHelp: HotkeyBinding(key: LogicalKeyboardKey.f1),
        PlayerAction.openFile:
            HotkeyBinding(key: LogicalKeyboardKey.keyO, ctrl: true),
        PlayerAction.frameForward:
            HotkeyBinding(key: LogicalKeyboardKey.period),
        PlayerAction.frameBackward:
            HotkeyBinding(key: LogicalKeyboardKey.comma),
        PlayerAction.toggleAlwaysOnTop:
            HotkeyBinding(key: LogicalKeyboardKey.keyT),
        PlayerAction.goToTime:
            HotkeyBinding(key: LogicalKeyboardKey.keyG, ctrl: true),
      };

  Future<void> _loadHotkeys() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_storageKey);

      if (jsonString != null && jsonString.isNotEmpty) {
        final Map<String, dynamic> jsonMap = json.decode(jsonString);
        _hotkeys = {};

        jsonMap.forEach((key, value) {
          try {
            final actionIndex = int.tryParse(key);
            if (actionIndex != null &&
                actionIndex < PlayerAction.values.length) {
              final action = PlayerAction.values[actionIndex];
              _hotkeys[action] =
                  HotkeyBinding.fromJson(value as Map<String, dynamic>);
            }
          } catch (e) {
            debugPrint('Error parsing hotkey: $e');
          }
        });
      }

      // Fill in missing defaults
      for (final entry in defaultHotkeys.entries) {
        _hotkeys.putIfAbsent(entry.key, () => entry.value);
      }
    } catch (e) {
      debugPrint('Error loading hotkeys: $e');
      _hotkeys = Map.from(defaultHotkeys);
    }

    notifyListeners();
  }

  Future<void> _saveHotkeys() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final Map<String, dynamic> jsonMap = {};

      _hotkeys.forEach((action, binding) {
        jsonMap[action.index.toString()] = binding.toJson();
      });

      await prefs.setString(_storageKey, json.encode(jsonMap));
    } catch (e) {
      debugPrint('Error saving hotkeys: $e');
    }
  }

  HotkeyBinding? getHotkeyForAction(PlayerAction action) {
    return _hotkeys[action];
  }

  PlayerAction? getActionForEvent(
      KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    // Accept both initial press and held-key repeat for responsive shortcuts
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return null;

    // Ignore modifier keys alone
    if (event.logicalKey == LogicalKeyboardKey.controlLeft ||
        event.logicalKey == LogicalKeyboardKey.controlRight ||
        event.logicalKey == LogicalKeyboardKey.shiftLeft ||
        event.logicalKey == LogicalKeyboardKey.shiftRight ||
        event.logicalKey == LogicalKeyboardKey.altLeft ||
        event.logicalKey == LogicalKeyboardKey.altRight) {
      return null;
    }

    for (final entry in _hotkeys.entries) {
      if (entry.value.matches(event.logicalKey, keysPressed)) {
        return entry.key;
      }
    }

    return null;
  }

  void setHotkey(PlayerAction action, HotkeyBinding binding) {
    _hotkeys[action] = binding;
    _saveHotkeys();
    notifyListeners();
  }

  void clearHotkey(PlayerAction action) {
    _hotkeys.remove(action);
    _saveHotkeys();
    notifyListeners();
  }

  void resetToDefaults() {
    _hotkeys = Map.from(defaultHotkeys);
    _saveHotkeys();
    notifyListeners();
  }
}
