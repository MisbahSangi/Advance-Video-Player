import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/equalizer_provider.dart';
import '../theme/app_theme.dart';

class EqualizerDialog extends StatefulWidget {
  const EqualizerDialog({super.key});

  @override
  State<EqualizerDialog> createState() => _EqualizerDialogState();
}

class _EqualizerDialogState extends State<EqualizerDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _presetNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _presetNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final eq = context.watch<EqualizerProvider>();

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.equalizer, size: 24),
          const SizedBox(width: 12),
          const Text('Audio Equalizer'),
          const Spacer(),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                eq.isEnabled ? 'ON' : 'OFF',
                style: TextStyle(
                  fontSize: 12,
                  color: eq.isEnabled
                      ? AppColors.success
                      : AppColors.textMutedC(context),
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: eq.isEnabled,
                onChanged: (value) => eq.setEnabled(value),
              ),
            ],
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 740
            ? 700
            : MediaQuery.of(context).size.width - 80,
        height: 500,
        child: Column(
          children: [
            TabBar(
              controller: _tabController,
              isScrollable: (Platform.isAndroid || Platform.isIOS),
              tabAlignment: (Platform.isAndroid || Platform.isIOS)
                  ? TabAlignment.start
                  : null,
              tabs: const [
                Tab(text: 'Equalizer'),
                Tab(text: 'Presets'),
                Tab(text: 'Quick Controls'),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildEqualizerTab(eq),
                  _buildPresetsTab(eq),
                  _buildQuickControlsTab(eq),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => eq.resetToFlat(),
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildEqualizerTab(EqualizerProvider eq) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.primaryRed.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'Preset: ${eq.currentPresetName}',
            style: const TextStyle(
              color: AppColors.primaryRed,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Expanded(
          child: (Platform.isAndroid || Platform.isIOS)
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(eq.bands.length, (index) {
                      final band = eq.bands[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: _buildBandSlider(eq, index, band),
                      );
                    }),
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(eq.bands.length, (index) {
                    final band = eq.bands[index];
                    return _buildBandSlider(eq, index, band);
                  }),
                ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          icon: const Icon(Icons.save),
          label: const Text('Save as Custom Preset'),
          onPressed: () => _showSavePresetDialog(eq),
        ),
      ],
    );
  }

  Widget _buildBandSlider(EqualizerProvider eq, int index, EqualizerBand band) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '${band.gain > 0 ? '+' : ''}${band.gain.toStringAsFixed(1)}',
          style: const TextStyle(
            fontSize: 11,
            fontFamily: 'monospace',
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 200,
          child: RotatedBox(
            quarterTurns: -1,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 6,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              ),
              child: Slider(
                value: band.gain,
                min: -12,
                max: 12,
                onChanged: eq.isEnabled
                    ? (value) => eq.setBandGain(index, value)
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          band.label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          'Hz',
          style: TextStyle(
            fontSize: 9,
            color: AppColors.textMutedC(context),
          ),
        ),
      ],
    );
  }

  Widget _buildPresetsTab(EqualizerProvider eq) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Built-in Presets',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: EqualizerProvider.builtInPresets.map((preset) {
              final isSelected = eq.currentPresetName == preset.name;
              return ChoiceChip(
                avatar: Icon(preset.icon, size: 18),
                label: Text(preset.name),
                selected: isSelected,
                onSelected: (_) => eq.applyPreset(preset),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text(
                'Custom Presets',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const Spacer(),
              if (eq.customPresets.isNotEmpty)
                TextButton(
                  onPressed: () => _showClearCustomPresetsDialog(eq),
                  child: const Text('Clear All'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (eq.customPresets.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              child: Column(
                children: [
                  Icon(Icons.folder_open,
                      size: 48, color: AppColors.textMutedC(context)),
                  const SizedBox(height: 12),
                  Text(
                    'No custom presets',
                    style: TextStyle(color: AppColors.textMutedC(context)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Adjust the equalizer and save your own presets',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textMutedC(context)),
                  ),
                ],
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: eq.customPresets.map((preset) {
                final isSelected = eq.currentPresetName == preset.name;
                return InputChip(
                  avatar: const Icon(Icons.tune, size: 18),
                  label: Text(preset.name),
                  selected: isSelected,
                  onPressed: () => eq.applyCustomPreset(preset),
                  onDeleted: () => eq.deleteCustomPreset(preset.name),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickControlsTab(EqualizerProvider eq) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Bass Control
          _buildQuickControl(
            icon: Icons.speaker,
            label: 'Bass',
            value: eq.bass,
            min: -12,
            max: 12,
            onChanged: eq.isEnabled ? (v) => eq.setBass(v) : null,
            valueFormatter: (v) =>
                '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)} dB',
          ),
          const SizedBox(height: 24),

          // Treble Control
          _buildQuickControl(
            icon: Icons.graphic_eq,
            label: 'Treble',
            value: eq.treble,
            min: -12,
            max: 12,
            onChanged: eq.isEnabled ? (v) => eq.setTreble(v) : null,
            valueFormatter: (v) =>
                '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)} dB',
          ),
          const SizedBox(height: 24),

          // Balance Control
          _buildBalanceControl(eq),
          const SizedBox(height: 24),

          // Loudness Control
          _buildQuickControl(
            icon: Icons.volume_up,
            label: 'Loudness Normalization',
            value: eq.loudness,
            min: 0,
            max: 100,
            onChanged: eq.isEnabled ? (v) => eq.setLoudness(v) : null,
            valueFormatter: (v) => '${v.toStringAsFixed(1)} %',
          ),
        ],
      ),
    );
  }

  Widget _buildQuickControl({
    required IconData icon,
    required String label,
    required double value,
    required double min,
    required double max,
    required Function(double)? onChanged,
    required String Function(double) valueFormatter,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                valueFormatter(value),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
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

  Widget _buildBalanceControl(EqualizerProvider eq) {
    final balanceValue = eq.balance;

    String getBalanceLabel() {
      if (balanceValue.abs() < 5) return 'Center';
      if (balanceValue < 0) return 'Left ${balanceValue.abs().toInt()}%';
      return 'Right ${balanceValue.toInt()}%';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.speaker_group, size: 20),
            const SizedBox(width: 8),
            const Text(
              'Balance',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                getBalanceLabel(),
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Text('L', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 8),
                  activeTrackColor: AppColors.primaryRed,
                  inactiveTrackColor:
                      AppColors.primaryRed.withValues(alpha: 0.3),
                ),
                child: Slider(
                  value: balanceValue,
                  min: -100,
                  max: 100,
                  onChanged: eq.isEnabled ? (v) => eq.setBalance(v) : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text('R', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        Center(
          child: GestureDetector(
            onTap: eq.isEnabled ? () => eq.setBalance(0) : null,
            child: Text(
              'Tap to center',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMutedC(context),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showSavePresetDialog(EqualizerProvider eq) {
    _presetNameController.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Custom Preset'),
        content: TextField(
          controller: _presetNameController,
          decoration: const InputDecoration(
            labelText: 'Preset Name',
            hintText: 'Enter a name for this preset',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = _presetNameController.text.trim();
              if (name.isNotEmpty) {
                eq.saveCustomPreset(name);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Preset "$name" saved'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showClearCustomPresetsDialog(EqualizerProvider eq) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Custom Presets? '),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            onPressed: () {
              eq.clearAllCustomPresets();
              Navigator.pop(ctx);
            },
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }
}
