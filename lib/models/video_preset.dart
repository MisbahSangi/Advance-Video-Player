import 'dart:convert';

/// A video color preset with brightness, contrast, saturation, hue, and gamma values.
class VideoPreset {
  final String name;
  final String description;
  final double brightness;
  final double contrast;
  final double saturation;
  final double hue;
  final double gamma;
  final bool isBuiltIn;

  const VideoPreset({
    required this.name,
    required this.description,
    this.brightness = 0.0,
    this.contrast = 1.0,
    this.saturation = 1.0,
    this.hue = 0.0,
    this.gamma = 1.0,
    this.isBuiltIn = true,
  });

  VideoPreset copyWith({
    String? name,
    String? description,
    double? brightness,
    double? contrast,
    double? saturation,
    double? hue,
    double? gamma,
    bool? isBuiltIn,
  }) {
    return VideoPreset(
      name: name ?? this.name,
      description: description ?? this.description,
      brightness: brightness ?? this.brightness,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      hue: hue ?? this.hue,
      gamma: gamma ?? this.gamma,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'description': description,
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
        'hue': hue,
        'gamma': gamma,
        'isBuiltIn': isBuiltIn,
      };

  factory VideoPreset.fromJson(Map<String, dynamic> json) {
    return VideoPreset(
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      brightness: (json['brightness'] as num?)?.toDouble() ?? 0.0,
      contrast: (json['contrast'] as num?)?.toDouble() ?? 1.0,
      saturation: (json['saturation'] as num?)?.toDouble() ?? 1.0,
      hue: (json['hue'] as num?)?.toDouble() ?? 0.0,
      gamma: (json['gamma'] as num?)?.toDouble() ?? 1.0,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
    );
  }

  static String encodeList(List<VideoPreset> presets) {
    return json.encode(presets.map((p) => p.toJson()).toList());
  }

  static List<VideoPreset> decodeList(String jsonStr) {
    final list = json.decode(jsonStr) as List;
    return list
        .map((e) => VideoPreset.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// All built-in presets
  static const List<VideoPreset> builtInPresets = [
    // ─── Natural / Standard ───
    VideoPreset(
      name: 'Default',
      description: 'Original video with no adjustments',
      brightness: 0.0,
      contrast: 1.0,
      saturation: 1.0,
      hue: 0.0,
      gamma: 1.0,
    ),
    VideoPreset(
      name: 'Vivid',
      description: 'Boosted colors and slight contrast pop',
      brightness: 0.05,
      contrast: 1.15,
      saturation: 1.35,
      hue: 0.0,
      gamma: 0.98,
    ),
    VideoPreset(
      name: 'Natural Warm',
      description: 'Soft warmth for a natural look',
      brightness: 0.04,
      contrast: 1.05,
      saturation: 1.10,
      hue: 8.0,
      gamma: 1.02,
    ),
    VideoPreset(
      name: 'Natural Cool',
      description: 'Subtle cool tones, clean look',
      brightness: 0.0,
      contrast: 1.05,
      saturation: 1.05,
      hue: -8.0,
      gamma: 1.0,
    ),

    // ─── Cinematic ───
    VideoPreset(
      name: 'Cinematic',
      description: 'High contrast, slightly desaturated film look',
      brightness: -0.05,
      contrast: 1.25,
      saturation: 0.85,
      hue: -5.0,
      gamma: 0.92,
    ),
    VideoPreset(
      name: 'Cinematic Warm',
      description: 'Golden-hour cinematic warmth',
      brightness: 0.02,
      contrast: 1.20,
      saturation: 1.10,
      hue: 12.0,
      gamma: 0.95,
    ),
    VideoPreset(
      name: 'Cinematic Teal & Orange',
      description: 'Hollywood blockbuster color grade',
      brightness: -0.03,
      contrast: 1.20,
      saturation: 1.15,
      hue: -8.0,
      gamma: 0.95,
    ),
    VideoPreset(
      name: 'Noir',
      description: 'Dark, moody black & white film look',
      brightness: -0.08,
      contrast: 1.40,
      saturation: 0.0,
      hue: 0.0,
      gamma: 0.85,
    ),

    // ─── Mood / Atmosphere ───
    VideoPreset(
      name: 'Warm Sunset',
      description: 'Golden warm tones like a sunset',
      brightness: 0.06,
      contrast: 1.10,
      saturation: 1.25,
      hue: 15.0,
      gamma: 1.0,
    ),
    VideoPreset(
      name: 'Cool Blue',
      description: 'Cold blue tone for night or thriller mood',
      brightness: -0.03,
      contrast: 1.10,
      saturation: 1.10,
      hue: -20.0,
      gamma: 0.96,
    ),
    VideoPreset(
      name: 'Dreamy',
      description: 'Soft, bright, ethereal look',
      brightness: 0.12,
      contrast: 0.90,
      saturation: 0.90,
      hue: 5.0,
      gamma: 1.15,
    ),
    VideoPreset(
      name: 'Moody',
      description: 'Dark and intense with deep shadows',
      brightness: -0.10,
      contrast: 1.30,
      saturation: 0.80,
      hue: -10.0,
      gamma: 0.85,
    ),

    // ─── Retro / Film ───
    VideoPreset(
      name: 'Vintage',
      description: 'Faded retro film with warm cast',
      brightness: 0.05,
      contrast: 0.90,
      saturation: 0.75,
      hue: 10.0,
      gamma: 1.08,
    ),
    VideoPreset(
      name: 'Retro 70s',
      description: 'Warm, slightly faded 1970s film stock',
      brightness: 0.08,
      contrast: 0.85,
      saturation: 0.80,
      hue: 18.0,
      gamma: 1.10,
    ),
    VideoPreset(
      name: 'Sepia',
      description: 'Classic aged photograph tone',
      brightness: 0.05,
      contrast: 1.05,
      saturation: 0.30,
      hue: 25.0,
      gamma: 1.05,
    ),
    VideoPreset(
      name: 'Faded Film',
      description: 'Washed-out analog film with lifted blacks',
      brightness: 0.10,
      contrast: 0.80,
      saturation: 0.70,
      hue: 5.0,
      gamma: 1.15,
    ),

    // ─── Technical / Utility ───
    VideoPreset(
      name: 'High Contrast',
      description: 'Maximum contrast for visibility',
      brightness: 0.0,
      contrast: 1.50,
      saturation: 1.0,
      hue: 0.0,
      gamma: 0.90,
    ),
    VideoPreset(
      name: 'Bright & Clear',
      description: 'Brightened with crisp contrast',
      brightness: 0.15,
      contrast: 1.15,
      saturation: 1.10,
      hue: 0.0,
      gamma: 1.05,
    ),
    VideoPreset(
      name: 'Night Mode',
      description: 'Reduced brightness and warmth for dark rooms',
      brightness: -0.15,
      contrast: 0.95,
      saturation: 0.85,
      hue: 10.0,
      gamma: 0.80,
    ),
    VideoPreset(
      name: 'Black & White',
      description: 'Pure grayscale conversion',
      brightness: 0.0,
      contrast: 1.10,
      saturation: 0.0,
      hue: 0.0,
      gamma: 1.0,
    ),
  ];
}
