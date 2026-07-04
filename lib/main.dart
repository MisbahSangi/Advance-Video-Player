import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

import 'providers/player_provider.dart';
import 'providers/playlist_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/history_provider.dart';
import 'providers/equalizer_provider.dart';
import 'providers/hotkey_provider.dart';
import 'providers/pip_provider.dart';
import 'providers/cast_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/stream_history_provider.dart';
import 'providers/bookmark_provider.dart';
import 'providers/control_bar_provider.dart';

import 'theme/app_theme.dart';
import 'screens/main_screen.dart';
import 'services/thumbnail_service.dart';
import 'services/lut_service.dart';
import 'services/android_media_notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Ensure app directories exist on Android before media_kit init
  if (Platform.isAndroid || Platform.isIOS) {
    await _ensureAndroidDirectories();
  }

  // Initialize MediaKit
  MediaKit.ensureInitialized();

  // Desktop-only: Initialize WindowManager
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();

    WindowOptions windowOptions = const WindowOptions(
      size: Size(1280, 720),
      minimumSize: Size(800, 600),
      center: true,
      backgroundColor: Colors.black,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.hidden,
      title: 'Advanced Video Player',
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
      await windowManager.setHasShadow(false);
    });

    // Initialize services immediately on desktop (fast enough)
    await ThumbnailService.instance.initialize();
    await LutService.instance.initialize();
  } else {
    // Android-specific initialization
    if (Platform.isAndroid || Platform.isIOS) {
      // Set preferred orientations (allow both landscape and portrait)
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      // Set status bar style
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
      );
    }

    // On mobile: defer heavy services to after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ThumbnailService.instance.initialize();
      await LutService.instance.initialize();
      await AndroidMediaNotificationService.instance.initialize();
    });
  }

  runApp(const MyApp());
}

/// Ensure all required app directories exist on Android/iOS,
/// warm up the filesystem (verify writable), and clean up stale
/// media_kit NativeReferenceHolder / playlist temp files.
Future<void> _ensureAndroidDirectories() async {
  try {
    // 1. Create all directories media_kit needs
    final appDir = await getApplicationDocumentsDirectory();
    if (!await appDir.exists()) {
      await appDir.create(recursive: true);
    }

    // media_kit TempFile + NativeReferenceHolder use the app's "files" dir
    final filesDir = Directory('${appDir.parent.path}/files');
    if (!await filesDir.exists()) {
      await filesDir.create(recursive: true);
    }

    // safe_local_storage uses app_flutter (getApplicationDocumentsDirectory)
    // Ensure it exists and is writable
    final appSupportDir = await getApplicationSupportDirectory();
    if (!await appSupportDir.exists()) {
      await appSupportDir.create(recursive: true);
    }

    final cacheDir = await getTemporaryDirectory();
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    debugPrint('App directories created:');
    debugPrint('  documents: ${appDir.path}');
    debugPrint('  files:     ${filesDir.path}');
    debugPrint('  support:   ${appSupportDir.path}');
    debugPrint('  cache:     ${cacheDir.path}');

    // 2. Filesystem warmup — write and delete a test file in each critical
    //    directory to force the OS to fully initialize them. On some Android
    //    devices, directories "exist" but aren't writable until first use.
    for (final dir in [filesDir, appDir, appSupportDir, cacheDir]) {
      try {
        final testFile = File('${dir.path}/.write_test');
        await testFile.writeAsString('warmup');
        await testFile.delete();
        debugPrint('  ✓ Write test passed: ${dir.path}');
      } catch (e) {
        debugPrint('  ✗ Write test FAILED: ${dir.path} — $e');
      }
    }

    // 3. Clean up stale media_kit reference files from previous sessions.
    //    NativeReferenceHolder .src files and UUID playlist temp files can
    //    prevent media_kit from creating new ones (atomic rename fails).
    for (final dir in [appSupportDir, filesDir]) {
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File) {
            final name = entity.path.split('/').last;
            // Stale NativeReferenceHolder .src files (left by interrupted writes)
            if (name.contains('NativeReferenceHolder') &&
                name.endsWith('.src')) {
              try {
                await entity.delete();
                debugPrint('Cleaned stale file: ${entity.path}');
              } catch (_) {}
            }
            // Also clean the completed NativeReferenceHolder files
            if (name.contains('NativeReferenceHolder') &&
                !name.endsWith('.src')) {
              try {
                await entity.delete();
                debugPrint('Cleaned stale ref: ${entity.path}');
              } catch (_) {}
            }
            // Stale playlist UUID files (no extension, UUID-like names)
            if (RegExp(
                    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
                .hasMatch(name)) {
              try {
                await entity.delete();
                debugPrint('Cleaned stale playlist file: ${entity.path}');
              } catch (_) {}
            }
          }
        }
      }
    }

    debugPrint('Filesystem warmup completed');
  } catch (e) {
    debugPrint('Warning: Could not verify app directories: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => HistoryProvider()),
        ChangeNotifierProvider(create: (_) => PlaylistProvider()),
        ChangeNotifierProvider(create: (_) => EqualizerProvider()),
        ChangeNotifierProvider(create: (_) => HotkeyProvider()),
        ChangeNotifierProvider(create: (_) => PiPProvider()),
        ChangeNotifierProvider(create: (_) => CastProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => StreamHistoryProvider()),
        ChangeNotifierProvider(create: (_) => BookmarkProvider()),
        ChangeNotifierProvider(create: (_) => ControlBarProvider()),
        ChangeNotifierProvider(create: (_) => PlayerProvider()),
      ],
      child: Consumer2<ThemeProvider, SettingsProvider>(
        builder: (context, themeProvider, settingsProvider, child) {
          return MaterialApp(
            title: 'Advanced Video Player',
            debugShowCheckedModeBanner: false,
            theme: settingsProvider.isDarkMode
                ? AppTheme.darkTheme(primaryColor: themeProvider.primaryColor)
                : AppTheme.lightTheme(primaryColor: themeProvider.primaryColor),
            home: const MainScreen(),
          );
        },
      ),
    );
  }
}
