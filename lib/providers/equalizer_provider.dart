import 'dart:convert';
import 'dart:math' show pow;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EqualizerBand {
  final String label;
  final int frequency;
  double gain;

  EqualizerBand({
    required this.label,
    required this.frequency,
    this.gain = 0.0,
  });

  EqualizerBand copyWith({double? gain}) {
    return EqualizerBand(
      label: label,
      frequency: frequency,
      gain: gain ?? this.gain,
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'frequency': frequency,
        'gain': gain,
      };

  factory EqualizerBand.fromJson(Map<String, dynamic> json) {
    return EqualizerBand(
      label: json['label'] as String,
      frequency: json['frequency'] as int,
      gain: (json['gain'] as num).toDouble(),
    );
  }
}

class EqualizerPreset {
  final String name;
  final IconData icon;
  final List<double> gains;

  const EqualizerPreset({
    required this.name,
    required this.icon,
    required this.gains,
  });
}

class CustomPreset {
  final String name;
  final List<double> gains;
  final DateTime createdAt;

  CustomPreset({
    required this.name,
    required this.gains,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'gains': gains,
        'createdAt': createdAt.toIso8601String(),
      };

  factory CustomPreset.fromJson(Map<String, dynamic> json) {
    return CustomPreset(
      name: json['name'] as String,
      gains: (json['gains'] as List).map((e) => (e as num).toDouble()).toList(),
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

class EqualizerProvider extends ChangeNotifier {
  // 10-band equalizer frequencies
  static const List<int> _frequencies = [
    31,
    62,
    125,
    250,
    500,
    1000,
    2000,
    4000,
    8000,
    16000
  ];

  static const List<String> _labels = [
    '31',
    '62',
    '125',
    '250',
    '500',
    '1K',
    '2K',
    '4K',
    '8K',
    '16K'
  ];

  List<EqualizerBand> _bands = [];
  bool _isEnabled = false;
  String _currentPresetName = 'Flat';

  // Quick controls
  double _bass = 0.0;
  double _treble = 0.0;
  double _balance = 0.0; // -1.0 (left) to 1.0 (right)
  double _loudness = 0.0;

  // Custom presets
  List<CustomPreset> _customPresets = [];

  // Callback for applying filters
  Function(String filterString)? onFilterChanged;

  // Getters
  List<EqualizerBand> get bands => _bands;
  bool get isEnabled => _isEnabled;
  String get currentPresetName => _currentPresetName;
  double get bass => _bass;
  double get treble => _treble;
  double get balance => _balance;
  double get loudness => _loudness;
  List<CustomPreset> get customPresets => _customPresets;

  // Built-in presets (10-band: 31, 62, 125, 250, 500, 1K, 2K, 4K, 8K, 16K Hz)
  static const List<EqualizerPreset> builtInPresets = [
    EqualizerPreset(
      name: 'Flat',
      icon: Icons.horizontal_rule,
      gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    ),
    EqualizerPreset(
      name: 'Bass Boost',
      icon: Icons.speaker,
      gains: [7, 6, 5, 3, 1, 0, 0, 0, 0, 0],
    ),
    EqualizerPreset(
      name: 'Treble Boost',
      icon: Icons.graphic_eq,
      gains: [0, 0, 0, 0, 0, 1, 3, 5, 6, 7],
    ),
    EqualizerPreset(
      name: 'Rock',
      icon: Icons.music_note,
      gains: [5, 4, 3, 1, -1, -1, 2, 4, 5, 5],
    ),
    EqualizerPreset(
      name: 'Pop',
      icon: Icons.star,
      gains: [-2, 0, 3, 5, 5, 3, 1, 0, -1, -2],
    ),
    EqualizerPreset(
      name: 'Jazz',
      icon: Icons.piano,
      gains: [4, 3, 1, 2, -1, -1, 0, 2, 3, 4],
    ),
    EqualizerPreset(
      name: 'Classical',
      icon: Icons.library_music,
      gains: [5, 4, 3, 2, -1, -1, 0, 2, 3, 5],
    ),
    EqualizerPreset(
      name: 'Electronic',
      icon: Icons.electric_bolt,
      gains: [6, 5, 3, 0, -2, 1, 2, 3, 5, 6],
    ),
    EqualizerPreset(
      name: 'Hip Hop',
      icon: Icons.headphones,
      gains: [6, 5, 2, 3, -1, -1, 2, 0, 1, 3],
    ),
    EqualizerPreset(
      name: 'Vocal',
      icon: Icons.mic,
      gains: [-3, -2, 0, 3, 6, 6, 4, 2, 0, -2],
    ),
    EqualizerPreset(
      name: 'Acoustic',
      icon: Icons.music_video,
      gains: [4, 3, 2, 1, 2, 2, 3, 3, 3, 2],
    ),
    EqualizerPreset(
      name: 'Loudness',
      icon: Icons.volume_up,
      gains: [6, 5, 2, 0, -2, -2, 0, 3, 5, 6],
    ),
  ];

  EqualizerProvider() {
    _initializeBands();
    _loadSettings();
  }

  void _initializeBands() {
    _bands = List.generate(
      _frequencies.length,
      (index) => EqualizerBand(
        label: _labels[index],
        frequency: _frequencies[index],
        gain: 0.0,
      ),
    );
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      _isEnabled = prefs.getBool('eq_enabled') ?? false;
      _currentPresetName = prefs.getString('eq_preset') ?? 'Flat';
      _bass = prefs.getDouble('eq_bass') ?? 0.0;
      _treble = prefs.getDouble('eq_treble') ?? 0.0;
      _balance = prefs.getDouble('eq_balance') ?? 0.0;
      _loudness = prefs.getDouble('eq_loudness') ?? 0.0;

      // Load band gains
      final bandsJson = prefs.getString('eq_bands');
      if (bandsJson != null) {
        final List<dynamic> bandsList = json.decode(bandsJson);
        for (int i = 0; i < bandsList.length && i < _bands.length; i++) {
          _bands[i] = EqualizerBand.fromJson(bandsList[i]);
        }
      }

      // Load custom presets
      final presetsJson = prefs.getString('eq_custom_presets');
      if (presetsJson != null) {
        final List<dynamic> presetsList = json.decode(presetsJson);
        _customPresets = presetsList
            .map((p) => CustomPreset.fromJson(p as Map<String, dynamic>))
            .toList();
      }

      _applyFilters();
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading equalizer settings: $e');
    }
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setBool('eq_enabled', _isEnabled);
      await prefs.setString('eq_preset', _currentPresetName);
      await prefs.setDouble('eq_bass', _bass);
      await prefs.setDouble('eq_treble', _treble);
      await prefs.setDouble('eq_balance', _balance);
      await prefs.setDouble('eq_loudness', _loudness);

      final bandsJson = json.encode(_bands.map((b) => b.toJson()).toList());
      await prefs.setString('eq_bands', bandsJson);

      final presetsJson =
          json.encode(_customPresets.map((p) => p.toJson()).toList());
      await prefs.setString('eq_custom_presets', presetsJson);
    } catch (e) {
      debugPrint('Error saving equalizer settings: $e');
    }
  }

  void setEnabled(bool enabled) {
    _isEnabled = enabled;
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void setBandGain(int index, double gain) {
    if (index >= 0 && index < _bands.length) {
      _bands[index] = _bands[index].copyWith(gain: gain.clamp(-12.0, 12.0));
      _currentPresetName = 'Custom';
      _saveSettings();
      _applyFilters();
      notifyListeners();
    }
  }

  void setAllBands(List<double> gains) {
    for (int i = 0; i < gains.length && i < _bands.length; i++) {
      _bands[i] = _bands[i].copyWith(gain: gains[i].clamp(-12.0, 12.0));
    }
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void applyPreset(EqualizerPreset preset) {
    // Set band gains directly (don't call setAllBands to avoid double save)
    for (int i = 0; i < preset.gains.length && i < _bands.length; i++) {
      _bands[i] = _bands[i].copyWith(gain: preset.gains[i].clamp(-12.0, 12.0));
    }
    // Reset quick controls so they don't interfere with the preset
    _bass = 0.0;
    _treble = 0.0;
    _balance = 0.0;
    _loudness = 0.0;
    _currentPresetName = preset.name;
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void applyCustomPreset(CustomPreset preset) {
    for (int i = 0; i < preset.gains.length && i < _bands.length; i++) {
      _bands[i] = _bands[i].copyWith(gain: preset.gains[i].clamp(-12.0, 12.0));
    }
    // Reset quick controls so they don't interfere with the preset
    _bass = 0.0;
    _treble = 0.0;
    _balance = 0.0;
    _loudness = 0.0;
    _currentPresetName = preset.name;
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void saveCustomPreset(String name) {
    final gains = _bands.map((b) => b.gain).toList();

    // Remove existing preset with same name
    _customPresets.removeWhere((p) => p.name == name);

    _customPresets.insert(
        0,
        CustomPreset(
          name: name,
          gains: gains,
          createdAt: DateTime.now(),
        ));

    // Limit to 20 custom presets
    if (_customPresets.length > 20) {
      _customPresets = _customPresets.sublist(0, 20);
    }

    _currentPresetName = name;
    _saveSettings();
    notifyListeners();
  }

  void deleteCustomPreset(String name) {
    _customPresets.removeWhere((p) => p.name == name);
    _saveSettings();
    notifyListeners();
  }

  // --- THIS WAS THE MISSING FUNCTION ---
  void clearAllCustomPresets() {
    _customPresets.clear();
    _saveSettings();
    notifyListeners();
  }
  // ------------------------------------

  void resetToFlat() {
    for (int i = 0; i < _bands.length; i++) {
      _bands[i] = _bands[i].copyWith(gain: 0.0);
    }
    _bass = 0.0;
    _treble = 0.0;
    _balance = 0.0;
    _loudness = 0.0;
    _currentPresetName = 'Flat';
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void setBass(double value) {
    _bass = value.clamp(-12.0, 12.0);
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void setTreble(double value) {
    _treble = value.clamp(-12.0, 12.0);
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void setBalance(double value) {
    _balance = value.clamp(-1.0, 1.0);
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void setLoudness(double value) {
    _loudness = value.clamp(0.0, 100.0);
    _saveSettings();
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    if (!_isEnabled) {
      onFilterChanged?.call('');
      return;
    }

    final filters = <String>[];

    // Build per-band parametric EQ using FFmpeg 'equalizer' filter
    // Each band is a separate equalizer instance:
    //   equalizer=f=<freq>:t=o:w=1.0:g=<gain>
    // Only add bands with non-zero gain to keep it lightweight
    for (final band in _bands) {
      if (band.gain.abs() > 0.1) {
        filters.add(
            'equalizer=f=${band.frequency}:t=o:w=1.0:g=${band.gain.toStringAsFixed(1)}');
      }
    }

    // Bass boost/cut using low-frequency equalizer
    // (the 'bass' filter is not compiled in this FFmpeg build)
    if (_bass.abs() > 0.1) {
      filters.add('equalizer=f=80:t=o:w=2.0:g=${_bass.toStringAsFixed(1)}');
    }

    // Treble: use equalizer at high frequency
    // (the 'treble' filter is not compiled in this build)
    if (_treble.abs() > 0.1) {
      filters
          .add('equalizer=f=10000:t=o:w=2.0:g=${_treble.toStringAsFixed(1)}');
    }

    // Balance (pan filter)
    if (_balance.abs() > 0.01) {
      final left = _balance < 0 ? 1.0 : 1.0 - _balance;
      final right = _balance > 0 ? 1.0 : 1.0 + _balance;
      filters.add(
          'pan=stereo|c0=${left.toStringAsFixed(2)}*c0|c1=${right.toStringAsFixed(2)}*c1');
    }

    // Loudness: use volume filter as approximation
    // (loudnorm is not compiled in this build)
    // Convert dB to linear scale: linear = 10^(dB/20)
    if (_loudness > 0) {
      final volumeDb = _loudness * 0.12;
      final linearVolume = pow(10, volumeDb / 20).toStringAsFixed(4);
      filters.add('volume=volume=$linearVolume');
    }

    final filterString = filters.join(',');
    onFilterChanged?.call(filterString);
  }

  String getFilterString() {
    if (!_isEnabled) return '';

    final filters = <String>[];

    for (final band in _bands) {
      if (band.gain.abs() > 0.1) {
        filters.add(
            'equalizer=f=${band.frequency}:t=o:w=1.0:g=${band.gain.toStringAsFixed(1)}');
      }
    }

    if (_bass.abs() > 0.1) {
      filters.add('equalizer=f=80:t=o:w=2.0:g=${_bass.toStringAsFixed(1)}');
    }

    if (_treble.abs() > 0.1) {
      filters
          .add('equalizer=f=10000:t=o:w=2.0:g=${_treble.toStringAsFixed(1)}');
    }

    if (_balance.abs() > 0.01) {
      final left = _balance < 0 ? 1.0 : 1.0 - _balance;
      final right = _balance > 0 ? 1.0 : 1.0 + _balance;
      filters.add(
          'pan=stereo|c0=${left.toStringAsFixed(2)}*c0|c1=${right.toStringAsFixed(2)}*c1');
    }

    if (_loudness > 0) {
      final volumeDb = _loudness * 0.12;
      final linearVolume = pow(10, volumeDb / 20).toStringAsFixed(4);
      filters.add('volume=volume=$linearVolume');
    }

    return filters.join(',');
  }
}
