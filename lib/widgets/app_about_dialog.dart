import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AppAboutDialog extends StatelessWidget {
  const AppAboutDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.info_outline,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('About'),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 420
            ? 380
            : MediaQuery.of(context).size.width - 80,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // App Logo
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryRed, Color(0xFFFF6B6B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryRed.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(Icons.play_arrow_rounded,
                  size: 48, color: Colors.white),
            ),
            const SizedBox(height: 20),

            // App Name
            const Text(
              'Advanced Video Player',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Version 2.0.0',
              style:
                  TextStyle(fontSize: 13, color: AppColors.textMutedC(context)),
            ),
            const SizedBox(height: 20),

            // Description
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    'A powerful cross-platform desktop video player '
                    'built with Flutter and media_kit. Supports a wide '
                    'range of video and audio formats with advanced '
                    'playback features.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondaryC(context),
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Features
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _buildFeatureChip('FFmpeg Backend'),
                _buildFeatureChip('Network Streams'),
                _buildFeatureChip('Playlists'),
                _buildFeatureChip('Subtitles'),
                _buildFeatureChip('Video Filters'),
                _buildFeatureChip('Bookmarks'),
                _buildFeatureChip('Equalizer'),
                _buildFeatureChip('Screenshots'),
              ],
            ),
            const SizedBox(height: 16),

            // Built with
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Built with ',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textMutedC(context))),
                const FlutterLogo(size: 16),
                Text(' Flutter & media_kit',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textMutedC(context))),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildFeatureChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primaryRed.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.primaryRed.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: const TextStyle(
            fontSize: 11,
            color: AppColors.primaryRed,
            fontWeight: FontWeight.w500),
      ),
    );
  }
}
