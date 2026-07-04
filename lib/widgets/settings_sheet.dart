import 'dart:io';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'common/dialog_animations.dart';
import 'theme_selector_dialog.dart';
import 'hotkey_settings_dialog.dart';
import 'subtitle_style_dialog.dart';
import 'media_info_dialog.dart';
import 'equalizer_dialog.dart';
import 'video_filter_dialog.dart';
import 'sync_dialog.dart';
import 'general_settings_dialog.dart';
import 'bookmarks_dialog.dart';
import 'app_about_dialog.dart';

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.dialog(context).withValues(alpha: 0.92),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.settings, color: AppColors.primaryRed),
              ),
              const SizedBox(width: 12),
              const Text(
                'Settings',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Settings Grid — responsive for mobile
          LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = Platform.isAndroid || Platform.isIOS;
              final isLandscape = MediaQuery.of(context).size.width >
                  MediaQuery.of(context).size.height;
              final int columns;
              if (isMobile) {
                columns = isLandscape ? 5 : 3;
              } else {
                // Desktop: auto-fit based on width
                columns = (constraints.maxWidth / 112).floor().clamp(3, 7);
              }
              final tileWidth =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: _buildSettingsTiles(context, tileWidth),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  List<Widget> _buildSettingsTiles(BuildContext context, double tileWidth) {
    return [
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.tune,
        label: 'General',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const GeneralSettingsDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.palette,
        label: 'Theme',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const ThemeSelectorDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.keyboard,
        label: 'Shortcuts',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const HotkeySettingsDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.equalizer,
        label: 'Equalizer',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const EqualizerDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.subtitles,
        label: 'Subtitles',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const SubtitleStyleDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.brightness_6,
        label: 'Filters',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const VideoFilterDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.sync,
        label: 'A/V Sync',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const SyncDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.bookmark,
        label: 'Bookmarks',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const BookmarksDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.info_outline,
        label: 'Media Info',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const MediaInfoDialog(),
          );
        },
      ),
      _buildSettingsTile(
        context: context,
        width: tileWidth,
        icon: Icons.help_outline,
        label: 'About',
        onTap: () {
          Navigator.pop(context);
          DialogAnimations.showScaleDialog(
            context: context,
            builder: (_) => const AppAboutDialog(),
          );
        },
      ),
    ];
  }

  Widget _buildSettingsTile({
    required BuildContext context,
    required double width,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surface(context),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: AppColors.primaryRed),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
