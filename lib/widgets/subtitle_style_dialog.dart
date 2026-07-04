import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

class SubtitleStyleDialog extends StatefulWidget {
  const SubtitleStyleDialog({super.key});

  @override
  State<SubtitleStyleDialog> createState() => _SubtitleStyleDialogState();
}

class _SubtitleStyleDialogState extends State<SubtitleStyleDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    // Apply current subtitle settings to MPV on dialog open
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyToMpv();
    });
  }

  /// Push current subtitle settings to MPV
  void _applyToMpv() {
    if (!mounted) return;
    final settings = context.read<SettingsProvider>();
    final player = context.read<PlayerProvider>();
    player.applySubtitleStyle(
      fontSize: settings.subtitleSize,
      color: settings.subtitleColor,
      bold: settings.subtitleBold,
      italic: settings.subtitleItalic,
      outline: settings.subtitleOutline,
      outlineColor: settings.subtitleOutlineColor,
      backgroundOpacity: settings.subtitleBackgroundOpacity,
      backgroundColor: settings.subtitleBackgroundColor,
      position: settings.subtitlePosition,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    // Apply subtitle settings to MPV whenever they change
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyToMpv());

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.subtitles,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Subtitle Appearance'),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 490
            ? 450
            : MediaQuery.of(context).size.width - 80,
        height: 480,
        child: Column(
          children: [
            // Preview
            _buildPreview(settings),

            const SizedBox(height: 16),

            // Tabs
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Text'),
                Tab(text: 'Background'),
                Tab(text: 'Position'),
              ],
            ),

            const SizedBox(height: 16),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildTextTab(settings),
                  _buildBackgroundTab(settings),
                  _buildPositionTab(settings),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            settings.resetSubtitleSettings();
            _applyToMpv();
          },
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: () {
            _applyToMpv();
            Navigator.pop(context);
          },
          child: const Text('Done'),
        ),
      ],
    );
  }

  Widget _buildPreview(SettingsProvider settings) {
    return Container(
      height: 80,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(8),
        image: const DecorationImage(
          image: AssetImage('assets/images/subtitle_preview_bg.png'),
          fit: BoxFit.cover,
          opacity: 0.5,
        ),
      ),
      child: Center(
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: settings.subtitleBackgroundOpacity > 0 ? 6 : 2,
          ),
          decoration: BoxDecoration(
            color: settings.subtitleBackgroundColor
                .withValues(alpha: settings.subtitleBackgroundOpacity),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            'Sample Subtitle Text',
            style: TextStyle(
              fontSize: settings.subtitleSize,
              fontWeight:
                  settings.subtitleBold ? FontWeight.bold : FontWeight.normal,
              fontStyle:
                  settings.subtitleItalic ? FontStyle.italic : FontStyle.normal,
              color: settings.subtitleColor,
              shadows: settings.subtitleOutline
                  ? [
                      Shadow(
                        color: settings.subtitleOutlineColor,
                        blurRadius: 2,
                        offset: const Offset(1, 1),
                      ),
                      Shadow(
                        color: settings.subtitleOutlineColor,
                        blurRadius: 2,
                        offset: const Offset(-1, -1),
                      ),
                      Shadow(
                        color: settings.subtitleOutlineColor,
                        blurRadius: 2,
                        offset: const Offset(1, -1),
                      ),
                      Shadow(
                        color: settings.subtitleOutlineColor,
                        blurRadius: 2,
                        offset: const Offset(-1, 1),
                      ),
                    ]
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextTab(SettingsProvider settings) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Font Size
          _buildSliderOption(
            icon: Icons.format_size,
            label: 'Font Size',
            value: settings.subtitleSize,
            min: 12,
            max: 48,
            divisions: 18,
            valueLabel: '${settings.subtitleSize.toInt()}px',
            onChanged: (v) => settings.setSubtitleSize(v),
          ),

          const SizedBox(height: 20),

          // Font Color
          _buildColorPicker(
            label: 'Text Color',
            selectedColor: settings.subtitleColor,
            onColorSelected: (color) => settings.setSubtitleColor(color),
          ),

          const SizedBox(height: 20),

          // Font Style
          const Text(
            'Text Style',
            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildStyleChip(
                label: 'Bold',
                icon: Icons.format_bold,
                isSelected: settings.subtitleBold,
                onTap: () => settings.setSubtitleBold(!settings.subtitleBold),
              ),
              const SizedBox(width: 8),
              _buildStyleChip(
                label: 'Italic',
                icon: Icons.format_italic,
                isSelected: settings.subtitleItalic,
                onTap: () =>
                    settings.setSubtitleItalic(!settings.subtitleItalic),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Outline
          Row(
            children: [
              Expanded(
                child: _buildSwitchOption(
                  label: 'Text Outline',
                  value: settings.subtitleOutline,
                  onChanged: (v) => settings.setSubtitleOutline(v),
                ),
              ),
            ],
          ),

          if (settings.subtitleOutline) ...[
            const SizedBox(height: 12),
            _buildColorPicker(
              label: 'Outline Color',
              selectedColor: settings.subtitleOutlineColor,
              onColorSelected: (color) =>
                  settings.setSubtitleOutlineColor(color),
              compact: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBackgroundTab(SettingsProvider settings) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Background Opacity
          _buildSliderOption(
            icon: Icons.opacity,
            label: 'Background Opacity',
            value: settings.subtitleBackgroundOpacity,
            min: 0,
            max: 1,
            divisions: 10,
            valueLabel:
                '${(settings.subtitleBackgroundOpacity * 100).toInt()}%',
            onChanged: (v) => settings.setSubtitleBackgroundOpacity(v),
          ),

          const SizedBox(height: 20),

          // Background Color
          _buildColorPicker(
            label: 'Background Color',
            selectedColor: settings.subtitleBackgroundColor,
            onColorSelected: (color) =>
                settings.setSubtitleBackgroundColor(color),
            includeTransparent: true,
          ),

          const SizedBox(height: 20),

          // Presets
          const Text(
            'Quick Presets',
            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildPresetChip(
                label: 'Classic',
                onTap: () {
                  settings.setSubtitleColor(Colors.white);
                  settings.setSubtitleBackgroundOpacity(0.0);
                  settings.setSubtitleOutline(true);
                  settings.setSubtitleOutlineColor(Colors.black);
                },
              ),
              _buildPresetChip(
                label: 'Box',
                onTap: () {
                  settings.setSubtitleColor(Colors.white);
                  settings.setSubtitleBackgroundOpacity(0.75);
                  settings.setSubtitleBackgroundColor(Colors.black);
                  settings.setSubtitleOutline(false);
                },
              ),
              _buildPresetChip(
                label: 'Netflix',
                onTap: () {
                  settings.setSubtitleColor(Colors.white);
                  settings.setSubtitleBackgroundOpacity(0.0);
                  settings.setSubtitleOutline(true);
                  settings.setSubtitleOutlineColor(Colors.black);
                  settings.setSubtitleSize(24);
                  settings.setSubtitleBold(true);
                },
              ),
              _buildPresetChip(
                label: 'Yellow',
                onTap: () {
                  settings.setSubtitleColor(Colors.yellow);
                  settings.setSubtitleBackgroundOpacity(0.0);
                  settings.setSubtitleOutline(true);
                  settings.setSubtitleOutlineColor(Colors.black);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPositionTab(SettingsProvider settings) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Vertical Position
          _buildSliderOption(
            icon: Icons.vertical_align_bottom,
            label: 'Vertical Position',
            value: settings.subtitlePosition.toDouble(),
            min: 0,
            max: 100,
            divisions: 20,
            valueLabel: '${settings.subtitlePosition}%',
            onChanged: (v) => settings.setSubtitlePosition(v.toInt()),
          ),

          const SizedBox(height: 8),
          Text(
            'Higher value moves text lower on screen',
            style: TextStyle(fontSize: 12, color: Colors.grey[500]),
          ),

          const SizedBox(height: 24),

          // Quick Position Buttons
          const Text(
            'Quick Positions',
            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildPositionButton(
                  label: 'Top',
                  icon: Icons.vertical_align_top,
                  onTap: () => settings.setSubtitlePosition(10),
                  isSelected: settings.subtitlePosition <= 20,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildPositionButton(
                  label: 'Middle',
                  icon: Icons.vertical_align_center,
                  onTap: () => settings.setSubtitlePosition(50),
                  isSelected: settings.subtitlePosition > 20 &&
                      settings.subtitlePosition < 80,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildPositionButton(
                  label: 'Bottom',
                  icon: Icons.vertical_align_bottom,
                  onTap: () => settings.setSubtitlePosition(90),
                  isSelected: settings.subtitlePosition >= 80,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Horizontal Alignment (if supported)
          const Text(
            'Horizontal Alignment',
            style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildPositionButton(
                  label: 'Left',
                  icon: Icons.format_align_left,
                  onTap: () => settings.setSubtitleAlignment(TextAlign.left),
                  isSelected: settings.subtitleAlignment == TextAlign.left,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildPositionButton(
                  label: 'Center',
                  icon: Icons.format_align_center,
                  onTap: () => settings.setSubtitleAlignment(TextAlign.center),
                  isSelected: settings.subtitleAlignment == TextAlign.center,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildPositionButton(
                  label: 'Right',
                  icon: Icons.format_align_right,
                  onTap: () => settings.setSubtitleAlignment(TextAlign.right),
                  isSelected: settings.subtitleAlignment == TextAlign.right,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSliderOption({
    required IconData icon,
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String valueLabel,
    required Function(double) onChanged,
  }) {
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
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                valueLabel,
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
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
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildColorPicker({
    required String label,
    required Color selectedColor,
    required Function(Color) onColorSelected,
    bool compact = false,
    bool includeTransparent = false,
  }) {
    final colors = [
      Colors.white,
      Colors.yellow,
      Colors.orange,
      Colors.red,
      Colors.pink,
      Colors.purple,
      Colors.blue,
      Colors.cyan,
      Colors.green,
      Colors.black,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ...colors.map((color) => _buildColorButton(
                  color: color,
                  isSelected: selectedColor == color,
                  onTap: () => onColorSelected(color),
                  compact: compact,
                )),
          ],
        ),
      ],
    );
  }

  Widget _buildColorButton({
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
    bool compact = false,
  }) {
    final size = compact ? 28.0 : 36.0;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected
                ? AppColors.primaryRed
                : AppColors.textMutedC(context).withValues(alpha: 0.3),
            width: isSelected ? 3 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.primaryRed.withValues(alpha: 0.4),
                    blurRadius: 8,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: isSelected
            ? Icon(
                Icons.check,
                size: compact ? 14 : 18,
                color: color == Colors.white || color == Colors.yellow
                    ? Colors.black
                    : Colors.white,
              )
            : null,
      ),
    );
  }

  Widget _buildStyleChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryRed : AppColors.surface(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppColors.primaryRed : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchOption({
    required String label,
    required bool value,
    required Function(bool) onChanged,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }

  Widget _buildPresetChip({
    required String label,
    required VoidCallback onTap,
  }) {
    return ActionChip(
      label: Text(label),
      onPressed: onTap,
    );
  }

  Widget _buildPositionButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryRed : AppColors.surface(context),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Icon(icon, size: 24),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
