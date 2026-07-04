import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import '../models/video_preset.dart';
import '../providers/player_provider.dart';
import '../services/lut_service.dart';
import '../theme/app_theme.dart';

class VideoFilterDialog extends StatefulWidget {
  const VideoFilterDialog({super.key});

  @override
  State<VideoFilterDialog> createState() => _VideoFilterDialogState();
}

class _VideoFilterDialogState extends State<VideoFilterDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child:
                const Icon(Icons.tune, size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Video Filters'),
          const Spacer(),
          TextButton(
            onPressed: () => player.resetVideoFilters(),
            child: const Text('Reset'),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 540
            ? 500
            : MediaQuery.of(context).size.width - 80,
        height: 520,
        child: Column(
          children: [
            TabBar(
              controller: _tabController,
              isScrollable: (Platform.isAndroid || Platform.isIOS),
              tabAlignment: (Platform.isAndroid || Platform.isIOS)
                  ? TabAlignment.start
                  : null,
              tabs: const [
                Tab(text: 'Presets'),
                Tab(text: 'Adjustments'),
                Tab(text: 'LUTs'),
                Tab(text: 'Custom'),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildPresetsTab(player),
                  _buildAdjustmentsTab(player),
                  _buildLutTab(player),
                  _buildCustomTab(player),
                ],
              ),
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

  // ======================== PRESETS TAB ========================

  Widget _buildPresetsTab(PlayerProvider player) {
    const builtIn = VideoPreset.builtInPresets;

    // Group presets by category
    final categories = <String, List<VideoPreset>>{
      'Natural': builtIn.sublist(0, 4),
      'Cinematic': builtIn.sublist(4, 8),
      'Mood': builtIn.sublist(8, 12),
      'Retro / Film': builtIn.sublist(12, 16),
      'Utility': builtIn.sublist(16, 20),
    };

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Active preset indicator
          if (player.currentPresetName != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primaryRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: AppColors.primaryRed.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle,
                      size: 16, color: AppColors.primaryRed),
                  const SizedBox(width: 8),
                  Text(
                    'Active: ${player.currentPresetName}',
                    style: const TextStyle(
                      color: AppColors.primaryRed,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

          ...categories.entries.map((entry) => _buildPresetCategory(
                player,
                entry.key,
                entry.value,
              )),
        ],
      ),
    );
  }

  Widget _buildPresetCategory(
      PlayerProvider player, String category, List<VideoPreset> presets) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            category,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textMutedC(context),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presets.map((preset) {
              final isActive = player.currentPresetName == preset.name;
              return _buildPresetCard(player, preset, isActive);
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetCard(
      PlayerProvider player, VideoPreset preset, bool isActive) {
    return Tooltip(
      message: preset.description,
      waitDuration: const Duration(milliseconds: 400),
      child: InkWell(
        onTap: () => player.applyPreset(preset),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 110,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.primaryRed.withValues(alpha: 0.15)
                : AppColors.surface(context),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isActive
                  ? AppColors.primaryRed
                  : AppColors.textMutedC(context).withValues(alpha: 0.2),
              width: isActive ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Preview color indicator
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _presetGradient(preset),
                  border: Border.all(
                    color: isActive
                        ? AppColors.primaryRed
                        : AppColors.textMutedC(context).withValues(alpha: 0.3),
                  ),
                ),
                child: isActive
                    ? const Icon(Icons.check,
                        size: 18, color: AppColors.primaryRed)
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                preset.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                  color: isActive
                      ? AppColors.primaryRed
                      : AppColors.textPrimaryC(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                preset.description,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  color: AppColors.textMutedC(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Generate a gradient that visually hints at the preset's color adjustments
  LinearGradient _presetGradient(VideoPreset preset) {
    final hueShift = preset.hue;
    final sat = preset.saturation;
    final bright = preset.brightness;

    final baseHue = (220 + hueShift).clamp(0.0, 360.0);
    final color1 = HSLColor.fromAHSL(
      1.0,
      baseHue,
      (0.5 * sat).clamp(0.0, 1.0),
      (0.4 + bright * 0.3).clamp(0.15, 0.85),
    ).toColor();

    final color2 = HSLColor.fromAHSL(
      1.0,
      (baseHue + 40) % 360,
      (0.4 * sat).clamp(0.0, 1.0),
      (0.6 + bright * 0.3).clamp(0.15, 0.85),
    ).toColor();

    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [color1, color2],
    );
  }

  // ======================== ADJUSTMENTS TAB ========================

  Widget _buildAdjustmentsTab(PlayerProvider player) {
    return SingleChildScrollView(
      child: Column(
        children: [
          _buildFilterSlider(
            icon: Icons.brightness_6,
            label: 'Brightness',
            value: player.brightness,
            min: -1.0,
            max: 1.0,
            defaultValue: 0.0,
            valueFormatter: (v) => '${(v * 100).toInt()}%',
            onChanged: (v) => player.setBrightness(v),
          ),
          const SizedBox(height: 16),
          _buildFilterSlider(
            icon: Icons.contrast,
            label: 'Contrast',
            value: player.contrast,
            min: 0.0,
            max: 2.0,
            defaultValue: 1.0,
            valueFormatter: (v) => '${(v * 100).toInt()}%',
            onChanged: (v) => player.setContrast(v),
          ),
          const SizedBox(height: 16),
          _buildFilterSlider(
            icon: Icons.palette,
            label: 'Saturation',
            value: player.saturation,
            min: 0.0,
            max: 2.0,
            defaultValue: 1.0,
            valueFormatter: (v) => '${(v * 100).toInt()}%',
            onChanged: (v) => player.setSaturation(v),
          ),
          const SizedBox(height: 16),
          _buildFilterSlider(
            icon: Icons.color_lens,
            label: 'Hue',
            value: player.hue,
            min: -180.0,
            max: 180.0,
            defaultValue: 0.0,
            valueFormatter: (v) => '${v.toInt()}°',
            onChanged: (v) => player.setHue(v),
          ),
          const SizedBox(height: 16),
          _buildFilterSlider(
            icon: Icons.wb_sunny_outlined,
            label: 'Gamma',
            value: player.gamma,
            min: 0.1,
            max: 3.0,
            defaultValue: 1.0,
            valueFormatter: (v) => v.toStringAsFixed(2),
            onChanged: (v) => player.setGamma(v),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterSlider({
    required IconData icon,
    required String label,
    required double value,
    required double min,
    required double max,
    required double defaultValue,
    required String Function(double) valueFormatter,
    required Function(double) onChanged,
  }) {
    final isDefault = (value - defaultValue).abs() < 0.01;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: isDefault
                    ? AppColors.surface(context)
                    : AppColors.primaryRed.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                valueFormatter(value),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  color: isDefault
                      ? AppColors.textMutedC(context)
                      : AppColors.primaryRed,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  // ======================== CUSTOM PRESETS TAB ========================

  Widget _buildCustomTab(PlayerProvider player) {
    final customPresets = player.customPresets;

    return Column(
      children: [
        // Save current settings as preset
        _buildSavePresetButton(player),
        const SizedBox(height: 12),
        Divider(
            color: AppColors.textMutedC(context).withValues(alpha: 0.3),
            height: 1),
        const SizedBox(height: 12),

        // Custom presets list
        Expanded(
          child: customPresets.isEmpty
              ? _buildEmptyCustomState()
              : ListView.builder(
                  itemCount: customPresets.length,
                  itemBuilder: (context, index) {
                    final preset = customPresets[index];
                    final isActive = player.currentPresetName == preset.name;
                    return _buildCustomPresetTile(player, preset, isActive);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSavePresetButton(PlayerProvider player) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _showSavePresetDialog(player),
        icon: const Icon(Icons.save, size: 18),
        label: const Text('Save Current Settings as Preset'),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          side: BorderSide(color: AppColors.primaryRed.withValues(alpha: 0.5)),
          foregroundColor: AppColors.primaryRed,
        ),
      ),
    );
  }

  Widget _buildEmptyCustomState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.palette_outlined,
              size: 48, color: AppColors.textMutedC(context)),
          const SizedBox(height: 16),
          const Text('No Custom Presets'),
          const SizedBox(height: 8),
          Text(
            'Adjust filters in the Adjustments tab,\nthen save them here',
            textAlign: TextAlign.center,
            style:
                TextStyle(fontSize: 12, color: AppColors.textMutedC(context)),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomPresetTile(
      PlayerProvider player, VideoPreset preset, bool isActive) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isActive
            ? AppColors.primaryRed.withValues(alpha: 0.1)
            : AppColors.surface(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isActive
              ? AppColors.primaryRed
              : AppColors.textMutedC(context).withValues(alpha: 0.2),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: _presetGradient(preset),
          ),
          child: isActive
              ? const Icon(Icons.check, size: 18, color: Colors.white)
              : null,
        ),
        title: Text(
          preset.name,
          style: TextStyle(
            fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
            fontSize: 13,
            color: isActive
                ? AppColors.primaryRed
                : AppColors.textPrimaryC(context),
          ),
        ),
        subtitle: Text(
          preset.description.isNotEmpty
              ? preset.description
              : _presetValuesText(preset),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: AppColors.textMutedC(context)),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.play_arrow, size: 20),
              tooltip: 'Apply',
              onPressed: () => player.applyPreset(preset),
            ),
            IconButton(
              icon: Icon(Icons.delete_outline,
                  size: 20, color: AppColors.textMutedC(context)),
              tooltip: 'Delete',
              onPressed: () => _confirmDeletePreset(player, preset),
            ),
          ],
        ),
        onTap: () => player.applyPreset(preset),
      ),
    );
  }

  String _presetValuesText(VideoPreset preset) {
    return 'B:${(preset.brightness * 100).toInt()}% '
        'C:${(preset.contrast * 100).toInt()}% '
        'S:${(preset.saturation * 100).toInt()}% '
        'H:${preset.hue.toInt()}° '
        'G:${preset.gamma.toStringAsFixed(1)}';
  }

  void _showSavePresetDialog(PlayerProvider player) {
    final nameController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Preset'),
        content: SizedBox(
          width: MediaQuery.of(context).size.width > 390
              ? 350
              : MediaQuery.of(context).size.width - 80,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Preset Name',
                  hintText: 'My Cinematic Look',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                autofocus: true,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                decoration: InputDecoration(
                  labelText: 'Description (optional)',
                  hintText: 'Warm tones with high contrast',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface(ctx),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Current Values',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMutedC(ctx),
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(
                      'Brightness: ${(player.brightness * 100).toInt()}%  •  '
                      'Contrast: ${(player.contrast * 100).toInt()}%\n'
                      'Saturation: ${(player.saturation * 100).toInt()}%  •  '
                      'Hue: ${player.hue.toInt()}°\n'
                      'Gamma: ${player.gamma.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: AppColors.textSecondaryC(ctx),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim();
              if (name.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a name')),
                );
                return;
              }
              player.saveCustomPreset(
                name,
                descController.text.trim(),
              );
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Preset "$name" saved'),
                  backgroundColor: AppColors.success,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _confirmDeletePreset(PlayerProvider player, VideoPreset preset) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Preset'),
        content: Text('Delete "${preset.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              player.deleteCustomPreset(preset.name);
              Navigator.pop(ctx);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ==================== LUT TAB ====================

  Widget _buildLutTab(PlayerProvider player) {
    final lutService = LutService.instance;
    final lutsByCategory = lutService.lutsByCategory;

    return Column(
      children: [
        // Active LUT banner
        if (player.hasLutApplied)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: AppColors.primaryRed.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.color_lens,
                    size: 18, color: AppColors.primaryRed),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Active: ${player.currentLutName}',
                    style: const TextStyle(
                      color: AppColors.primaryRed,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close,
                      size: 18, color: AppColors.primaryRed),
                  tooltip: 'Remove LUT',
                  onPressed: () => player.removeLut(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),

        // LUT error banner
        if (player.lutError != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline,
                    size: 18, color: AppColors.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'LUT failed: ${player.lutError}',
                    style: const TextStyle(
                      color: AppColors.error,
                      fontSize: 12,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon:
                      const Icon(Icons.close, size: 18, color: AppColors.error),
                  tooltip: 'Dismiss',
                  onPressed: () => player.clearLutError(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),

        // Import & Open folder buttons
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _importLutFile(player),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Import .cube'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryRed,
                  side: BorderSide(
                      color: AppColors.primaryRed.withValues(alpha: 0.5)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => LutService.instance.openLutFolder(),
              icon: const Icon(Icons.folder_open, size: 18),
              label: const Text('Folder'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textSecondaryC(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // LUT list
        Expanded(
          child: lutService.luts.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.color_lens_outlined,
                          size: 48, color: AppColors.textMutedC(context)),
                      const SizedBox(height: 12),
                      Text(
                        'No LUT files imported',
                        style: TextStyle(
                          color: AppColors.textMutedC(context),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Import .cube files to apply color grading',
                        style: TextStyle(
                          color: AppColors.textMutedC(context),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView(
                  children: [
                    for (final category in lutsByCategory.keys) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4),
                        child: Text(
                          category,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMutedC(context),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      ...lutsByCategory[category]!
                          .map((lut) => _buildLutItem(player, lut)),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildLutItem(PlayerProvider player, LutFile lut) {
    final isActive = player.currentLutPath == lut.path;

    return Card(
      margin: const EdgeInsets.only(bottom: 4),
      color: isActive
          ? AppColors.primaryRed.withValues(alpha: 0.1)
          : AppColors.surface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: isActive
            ? const BorderSide(color: AppColors.primaryRed, width: 1)
            : BorderSide.none,
      ),
      child: ListTile(
        dense: true,
        leading: Icon(
          Icons.color_lens,
          color:
              isActive ? AppColors.primaryRed : AppColors.textMutedC(context),
          size: 20,
        ),
        title: Text(
          lut.name,
          style: TextStyle(
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            color: isActive ? AppColors.primaryRed : null,
            fontSize: 13,
          ),
        ),
        subtitle: Text(
          '${lut.category} • ${lut.formattedSize}',
          style: TextStyle(
            fontSize: 11,
            color: AppColors.textMutedC(context),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isActive)
              const Icon(Icons.check_circle,
                  size: 18, color: AppColors.primaryRed)
            else
              IconButton(
                icon: const Icon(Icons.play_arrow, size: 18),
                tooltip: 'Apply',
                onPressed: () => player.applyLut(lut.path, lut.name),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            const SizedBox(width: 8),
            IconButton(
              icon: Icon(Icons.delete_outline,
                  size: 18, color: AppColors.textMutedC(context)),
              tooltip: 'Remove',
              onPressed: () async {
                if (isActive) await player.removeLut();
                await lutService.removeLut(lut);
                if (mounted) setState(() {});
              },
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        onTap: () {
          if (isActive) {
            player.removeLut();
          } else {
            player.applyLut(lut.path, lut.name);
          }
        },
      ),
    );
  }

  Future<void> _importLutFile(PlayerProvider player) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['cube'],
        dialogTitle: 'Select .cube LUT File',
      );

      if (result == null || result.files.isEmpty) return;
      final path = result.files.single.path;
      if (path == null) return;

      // Show category picker
      if (!mounted) return;
      final category = await _showCategoryPicker();
      if (category == null) return;

      final lutFile =
          await LutService.instance.importLut(path, category: category);
      if (lutFile != null && mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Imported: ${lutFile.name}'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error importing LUT: $e')),
        );
      }
    }
  }

  Future<String?> _showCategoryPicker() async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Select Category'),
        content: SizedBox(
          width: MediaQuery.of(context).size.width > 340
              ? 300
              : MediaQuery.of(context).size.width - 80,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: LutService.instance.categories
                .map((cat) => ListTile(
                      leading: const Icon(Icons.folder, size: 20),
                      title: Text(cat),
                      onTap: () => Navigator.pop(ctx, cat),
                    ))
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  LutService get lutService => LutService.instance;
}
