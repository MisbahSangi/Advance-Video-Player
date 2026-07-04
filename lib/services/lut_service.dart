import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Represents a single LUT file
class LutFile {
  final String name;
  final String path;
  final String category;
  final int size;
  final DateTime addedAt;

  LutFile({
    required this.name,
    required this.path,
    required this.category,
    required this.size,
    required this.addedAt,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'path': path,
        'category': category,
        'size': size,
        'addedAt': addedAt.toIso8601String(),
      };

  factory LutFile.fromJson(Map<String, dynamic> json) => LutFile(
        name: json['name'] as String,
        path: json['path'] as String,
        category: json['category'] as String? ?? 'Uncategorized',
        size: json['size'] as int? ?? 0,
        addedAt: json['addedAt'] != null
            ? DateTime.parse(json['addedAt'] as String)
            : DateTime.now(),
      );

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

/// Singleton service for managing LUT files
class LutService {
  LutService._();
  static final LutService instance = LutService._();

  static const String _prefsKey = 'custom_luts';
  static const List<String> _defaultCategories = [
    'Cinematic',
    'Color Grade',
    'Film Emulation',
    'Custom',
  ];

  String? _lutDirectory;
  List<LutFile> _luts = [];
  bool _initialized = false;

  String? get lutDirectory => _lutDirectory;
  List<LutFile> get luts => List.unmodifiable(_luts);
  bool get isInitialized => _initialized;
  List<String> get categories => _defaultCategories;

  /// Get LUTs grouped by category
  Map<String, List<LutFile>> get lutsByCategory {
    final map = <String, List<LutFile>>{};
    for (final lut in _luts) {
      map.putIfAbsent(lut.category, () => []).add(lut);
    }
    return map;
  }

  /// Initialize the LUT service – create directories and load saved LUTs
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final appDir = await getApplicationSupportDirectory();
      _lutDirectory = '${appDir.path}${Platform.pathSeparator}luts';

      // Create base LUT directory
      final lutDir = Directory(_lutDirectory!);
      if (!await lutDir.exists()) {
        await lutDir.create(recursive: true);
      }

      // Create category subdirectories
      for (final cat in _defaultCategories) {
        final catDir = Directory('$_lutDirectory${Platform.pathSeparator}$cat');
        if (!await catDir.exists()) {
          await catDir.create(recursive: true);
        }
      }

      // Load saved LUTs from preferences
      await _loadLuts();

      // Scan for any new LUT files in the directory
      await scanForLuts();

      _initialized = true;
      debugPrint('LUT service initialized. Found ${_luts.length} LUT files.');
    } catch (e) {
      debugPrint('Error initializing LUT service: $e');
    }
  }

  /// Import a LUT file from a given path into a category
  Future<LutFile?> importLut(String sourcePath,
      {String category = 'Custom'}) async {
    if (_lutDirectory == null) return null;

    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) {
        debugPrint('LUT source file not found: $sourcePath');
        return null;
      }

      // Validate .cube extension
      final fileName = sourcePath.split(Platform.pathSeparator).last;
      if (!fileName.toLowerCase().endsWith('.cube')) {
        debugPrint('Invalid LUT file (not .cube): $fileName');
        return null;
      }

      // Validate file content (basic check)
      if (!await _validateLutFile(sourcePath)) {
        debugPrint('Invalid LUT file content: $fileName');
        return null;
      }

      // Copy to LUT directory
      final destDir = '$_lutDirectory${Platform.pathSeparator}$category';
      final destPath = '$destDir${Platform.pathSeparator}$fileName';

      // Ensure category directory exists
      final dir = Directory(destDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      await sourceFile.copy(destPath);
      final stat = await File(destPath).stat();

      final lutFile = LutFile(
        name: fileName.replaceAll('.cube', '').replaceAll('.CUBE', ''),
        path: destPath,
        category: category,
        size: stat.size,
        addedAt: DateTime.now(),
      );

      // Avoid duplicates
      _luts.removeWhere((l) => l.path == destPath);
      _luts.add(lutFile);
      await _saveLuts();

      debugPrint('Imported LUT: ${lutFile.name} -> $destPath');
      return lutFile;
    } catch (e) {
      debugPrint('Error importing LUT: $e');
      return null;
    }
  }

  /// Remove a LUT file
  Future<bool> removeLut(LutFile lut) async {
    try {
      final file = File(lut.path);
      if (await file.exists()) {
        await file.delete();
      }
      _luts.removeWhere((l) => l.path == lut.path);
      await _saveLuts();
      debugPrint('Removed LUT: ${lut.name}');
      return true;
    } catch (e) {
      debugPrint('Error removing LUT: $e');
      return false;
    }
  }

  /// Scan the LUT directory for .cube files not yet tracked
  Future<void> scanForLuts() async {
    if (_lutDirectory == null) return;

    try {
      final lutDir = Directory(_lutDirectory!);
      if (!await lutDir.exists()) return;

      final trackedPaths = _luts.map((l) => l.path).toSet();

      await for (final entity
          in lutDir.list(recursive: true, followLinks: false)) {
        if (entity is File &&
            entity.path.toLowerCase().endsWith('.cube') &&
            !trackedPaths.contains(entity.path)) {
          // Determine category from parent folder name
          final parentDir = entity.parent.path;
          String category = 'Custom';
          for (final cat in _defaultCategories) {
            if (parentDir.endsWith(cat)) {
              category = cat;
              break;
            }
          }

          final stat = await entity.stat();
          final fileName = entity.path.split(Platform.pathSeparator).last;
          _luts.add(LutFile(
            name: fileName.replaceAll('.cube', '').replaceAll('.CUBE', ''),
            path: entity.path,
            category: category,
            size: stat.size,
            addedAt: stat.modified,
          ));
        }
      }

      // Remove entries whose files no longer exist
      final toRemove = <LutFile>[];
      for (final lut in _luts) {
        if (!await File(lut.path).exists()) {
          toRemove.add(lut);
        }
      }
      _luts.removeWhere((l) => toRemove.contains(l));

      if (toRemove.isNotEmpty || _luts.isNotEmpty) {
        await _saveLuts();
      }
    } catch (e) {
      debugPrint('Error scanning for LUTs: $e');
    }
  }

  /// Validate that a file is a valid .cube LUT
  Future<bool> _validateLutFile(String path) async {
    try {
      final file = File(path);
      // Read first few lines to check for LUT markers
      final lines = await file
          .openRead(0, 2048)
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .take(50)
          .toList();

      // A valid .cube file should contain LUT_3D_SIZE or LUT_1D_SIZE
      for (final line in lines) {
        final trimmed = line.trim().toUpperCase();
        if (trimmed.startsWith('LUT_3D_SIZE') ||
            trimmed.startsWith('LUT_1D_SIZE') ||
            trimmed.startsWith('TITLE')) {
          return true;
        }
      }

      // Also accept if we find numeric triplets (data lines)
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
        final parts = trimmed.split(RegExp(r'\s+'));
        if (parts.length >= 3) {
          final allNumeric =
              parts.take(3).every((p) => double.tryParse(p) != null);
          if (allNumeric) return true;
        }
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  /// Load LUTs from SharedPreferences
  Future<void> _loadLuts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = prefs.getString(_prefsKey);
      if (json != null) {
        final list = jsonDecode(json) as List;
        _luts = list
            .map((e) => LutFile.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Error loading LUTs: $e');
    }
  }

  /// Save LUTs to SharedPreferences
  Future<void> _saveLuts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final json = jsonEncode(_luts.map((l) => l.toJson()).toList());
      await prefs.setString(_prefsKey, json);
    } catch (e) {
      debugPrint('Error saving LUTs: $e');
    }
  }

  /// Parse a .cube file and generate a GLSL shader file for MPV.
  /// Returns the path to the generated .glsl file, or null on failure.
  /// Each .cube file gets a unique shader based on a hash of its path.
  Future<String?> generateGlslShader(String cubePath) async {
    try {
      final file = File(cubePath);
      if (!await file.exists()) return null;

      final lines = await file.readAsLines();

      int lutSize = 0;
      final data = <List<double>>[];

      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

        if (trimmed.toUpperCase().startsWith('LUT_3D_SIZE')) {
          final parts = trimmed.split(RegExp(r'\s+'));
          if (parts.length >= 2) {
            lutSize = int.tryParse(parts.last) ?? 0;
          }
          continue;
        }

        // Skip other metadata lines
        if (trimmed.toUpperCase().startsWith('TITLE') ||
            trimmed.toUpperCase().startsWith('DOMAIN_MIN') ||
            trimmed.toUpperCase().startsWith('DOMAIN_MAX') ||
            trimmed.toUpperCase().startsWith('LUT_1D_SIZE') ||
            trimmed.toUpperCase().startsWith('LUT_1D_INPUT_RANGE') ||
            trimmed.toUpperCase().startsWith('LUT_3D_INPUT_RANGE')) {
          continue;
        }

        // Parse data lines (R G B triplets)
        final parts = trimmed.split(RegExp(r'\s+'));
        if (parts.length >= 3) {
          final r = double.tryParse(parts[0]);
          final g = double.tryParse(parts[1]);
          final b = double.tryParse(parts[2]);
          if (r != null && g != null && b != null) {
            data.add([r, g, b]);
          }
        }
      }

      debugPrint('=== LUT DEBUG ===');
      debugPrint('File: $cubePath');
      debugPrint('LUT Size: $lutSize');
      debugPrint('Total entries parsed: ${data.length}');
      if (data.length > 5) {
        debugPrint('Entry[0]: ${data[0]}');
        debugPrint('Entry[1]: ${data[1]}');
        debugPrint('Entry[mid]: ${data[data.length ~/ 2]}');
        debugPrint('Entry[last]: ${data.last}');
      }
      debugPrint('=================');

      if (lutSize == 0 || data.isEmpty) {
        debugPrint(
            'Failed to parse .cube LUT: size=$lutSize, data=${data.length}');
        return null;
      }

      final expectedEntries = lutSize * lutSize * lutSize;
      if (data.length < expectedEntries) {
        debugPrint(
            'Incomplete LUT: expected $expectedEntries entries, got ${data.length}');
        return null;
      }

      // Generate GLSL shader with texture-based approach
      final shaderContent = _buildTextureShader(lutSize, data);

      // Write shader to a file with a unique name based on cube path hash
      final shaderDir = '$_lutDirectory${Platform.pathSeparator}_shaders';
      final dir = Directory(shaderDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      // Use a hash of the cube file path for uniqueness
      final pathHash = cubePath.hashCode.toUnsigned(32).toRadixString(16);
      final baseName = cubePath
          .split(Platform.pathSeparator)
          .last
          .replaceAll('.cube', '')
          .replaceAll('.CUBE', '')
          .replaceAll(' ', '_');
      final shaderPath =
          '$shaderDir${Platform.pathSeparator}${baseName}_$pathHash.glsl';
      await File(shaderPath).writeAsString(shaderContent);

      final shaderFile = File(shaderPath);
      debugPrint('=== SHADER DEBUG ===');
      debugPrint('Shader saved to: $shaderPath');
      debugPrint('Shader file size: ${shaderFile.lengthSync()} bytes');
      final preview = shaderContent.length > 300
          ? shaderContent.substring(0, 300)
          : shaderContent;
      debugPrint('Shader content preview:\n$preview');
      debugPrint('====================');

      return shaderPath;
    } catch (e) {
      debugPrint('Error generating GLSL shader from .cube: $e');
      return null;
    }
  }

  /// Build an MPV-compatible GLSL shader that encodes the 3D LUT as a
  /// packed 2D texture using the //!TEXTURE directive.
  ///
  /// The LUT is laid out as a 2D texture where:
  /// - Width = lutSize * lutSize (R varies fastest, then B in blocks)
  /// - Height = lutSize (G axis)
  /// Each pixel stores the RGB output for that input position.
  String _buildTextureShader(int lutSize, List<List<double>> data) {
    // Layout: the 3D LUT (RxGxB) is flattened into a 2D texture
    // Width = lutSize * lutSize, Height = lutSize
    // For each row (g), columns are grouped by b-slices of size lutSize
    // Within each b-slice, r varies across columns
    final texW = lutSize * lutSize;
    final texH = lutSize;

    // Build hex-encoded RGBA8 texture data
    final hexBuf = StringBuffer();
    for (int g = 0; g < lutSize; g++) {
      for (int b = 0; b < lutSize; b++) {
        for (int r = 0; r < lutSize; r++) {
          // .cube order: R varies fastest, then G, then B
          final idx = r + g * lutSize + b * lutSize * lutSize;
          final entry = data[idx];
          final ri = (entry[0].clamp(0.0, 1.0) * 255.0).round();
          final gi = (entry[1].clamp(0.0, 1.0) * 255.0).round();
          final bi = (entry[2].clamp(0.0, 1.0) * 255.0).round();
          hexBuf.write(ri.toRadixString(16).padLeft(2, '0'));
          hexBuf.write(gi.toRadixString(16).padLeft(2, '0'));
          hexBuf.write(bi.toRadixString(16).padLeft(2, '0'));
          hexBuf.write('ff'); // Alpha = 255
        }
      }
    }

    final buf = StringBuffer();

    // Define the LUT texture
    buf.writeln('//!TEXTURE lut');
    buf.writeln('//!SIZE $texW $texH');
    buf.writeln('//!FORMAT rgba8');
    buf.writeln('//!FILTER LINEAR');
    buf.writeln(hexBuf.toString());
    buf.writeln('');

    // Hook into the main render pass
    buf.writeln('//!HOOK MAIN');
    buf.writeln('//!BIND HOOKED');
    buf.writeln('//!BIND lut');
    buf.writeln('//!DESC 3D LUT Color Grading');
    buf.writeln('');
    buf.writeln('vec4 hook() {');
    buf.writeln('    vec4 color = HOOKED_texOff(0);');
    buf.writeln('    vec3 c = clamp(color.rgb, 0.0, 1.0);');
    buf.writeln('');
    buf.writeln('    // LUT dimensions');
    buf.writeln('    float N = ${lutSize.toDouble()};');
    buf.writeln('');
    buf.writeln('    // Scale input to LUT grid coordinates');
    buf.writeln('    vec3 scaled = c * (N - 1.0);');
    buf.writeln('');
    buf.writeln('    // Integer and fractional parts for trilinear interp');
    buf.writeln('    vec3 lo = floor(scaled);');
    buf.writeln('    vec3 hi = min(lo + 1.0, N - 1.0);');
    buf.writeln('    vec3 f = scaled - lo;');
    buf.writeln('');
    buf.writeln('    // Texture coordinates: x = r + b*N, y = g');
    buf.writeln(
        '    // Normalize to [0,1] with half-pixel offset for texel centers');
    buf.writeln('    float texW = N * N;');
    buf.writeln('    float texH = N;');
    buf.writeln('');
    buf.writeln('    // Sample 8 corners of the cube');
    buf.writeln(
        '    // tex coord: x = (r + b*N + 0.5) / texW, y = (g + 0.5) / texH');
    buf.writeln(
        '#define LUT_SAMPLE(R, G, B) texture(lut, vec2((R + B*N + 0.5) / texW, (G + 0.5) / texH)).rgb');
    buf.writeln('');
    buf.writeln('    vec3 c000 = LUT_SAMPLE(lo.x, lo.y, lo.z);');
    buf.writeln('    vec3 c100 = LUT_SAMPLE(hi.x, lo.y, lo.z);');
    buf.writeln('    vec3 c010 = LUT_SAMPLE(lo.x, hi.y, lo.z);');
    buf.writeln('    vec3 c110 = LUT_SAMPLE(hi.x, hi.y, lo.z);');
    buf.writeln('    vec3 c001 = LUT_SAMPLE(lo.x, lo.y, hi.z);');
    buf.writeln('    vec3 c101 = LUT_SAMPLE(hi.x, lo.y, hi.z);');
    buf.writeln('    vec3 c011 = LUT_SAMPLE(lo.x, hi.y, hi.z);');
    buf.writeln('    vec3 c111 = LUT_SAMPLE(hi.x, hi.y, hi.z);');
    buf.writeln('');
    buf.writeln('    // Trilinear interpolation');
    buf.writeln('    vec3 c00 = mix(c000, c100, f.x);');
    buf.writeln('    vec3 c10 = mix(c010, c110, f.x);');
    buf.writeln('    vec3 c01 = mix(c001, c101, f.x);');
    buf.writeln('    vec3 c11 = mix(c011, c111, f.x);');
    buf.writeln('');
    buf.writeln('    vec3 c0 = mix(c00, c10, f.y);');
    buf.writeln('    vec3 c1 = mix(c01, c11, f.y);');
    buf.writeln('');
    buf.writeln('    vec3 result = mix(c0, c1, f.z);');
    buf.writeln('');
    buf.writeln('    return vec4(result, color.a);');
    buf.writeln('}');

    return buf.toString();
  }

  /// Open the LUT folder in the system file explorer
  Future<void> openLutFolder() async {
    if (_lutDirectory == null) return;
    try {
      if (Platform.isWindows) {
        await Process.run('explorer', [_lutDirectory!]);
      } else if (Platform.isMacOS) {
        await Process.run('open', [_lutDirectory!]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [_lutDirectory!]);
      }
    } catch (e) {
      debugPrint('Error opening LUT folder: $e');
    }
  }
}
