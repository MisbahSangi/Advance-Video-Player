import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

class GoToTimeDialog extends StatefulWidget {
  const GoToTimeDialog({super.key});

  @override
  State<GoToTimeDialog> createState() => _GoToTimeDialogState();
}

class _GoToTimeDialogState extends State<GoToTimeDialog> {
  final _hoursController = TextEditingController(text: '0');
  final _minutesController = TextEditingController(text: '0');
  final _secondsController = TextEditingController(text: '0');
  final _hoursFocus = FocusNode();
  final _minutesFocus = FocusNode();
  final _secondsFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Pre-fill with current position
    final player = context.read<PlayerProvider>();
    final pos = player.position;
    _hoursController.text = pos.inHours.toString();
    _minutesController.text = (pos.inMinutes % 60).toString();
    _secondsController.text = (pos.inSeconds % 60).toString();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _secondsFocus.requestFocus();
      _secondsController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _secondsController.text.length,
      );
    });
  }

  @override
  void dispose() {
    _hoursController.dispose();
    _minutesController.dispose();
    _secondsController.dispose();
    _hoursFocus.dispose();
    _minutesFocus.dispose();
    _secondsFocus.dispose();
    super.dispose();
  }

  void _seek() {
    final hours = int.tryParse(_hoursController.text) ?? 0;
    final minutes = int.tryParse(_minutesController.text) ?? 0;
    final seconds = int.tryParse(_secondsController.text) ?? 0;

    final target = Duration(hours: hours, minutes: minutes, seconds: seconds);
    final player = context.read<PlayerProvider>();

    // Clamp to duration
    final clamped = target > player.duration ? player.duration : target;
    player.seekTo(clamped);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final dur = player.duration;
    final durStr =
        '${dur.inHours.toString().padLeft(2, '0')}:${(dur.inMinutes % 60).toString().padLeft(2, '0')}:${(dur.inSeconds % 60).toString().padLeft(2, '0')}';

    return Dialog(
      backgroundColor: AppColors.dialog(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.access_time, color: AppColors.primaryRed),
                const SizedBox(width: 12),
                const Text(
                  'Go to Time',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Text(
                  'Duration: $durStr',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMutedC(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildTimeField(_hoursController, _hoursFocus, 'HH'),
                _buildSeparator(),
                _buildTimeField(_minutesController, _minutesFocus, 'MM'),
                _buildSeparator(),
                _buildTimeField(_secondsController, _secondsFocus, 'SS'),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _seek,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryRed,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Go'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeField(
      TextEditingController controller, FocusNode focus, String hint) {
    return SizedBox(
      width: 64,
      child: TextField(
        controller: controller,
        focusNode: focus,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimaryC(context),
        ),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        decoration: InputDecoration(
          hintText: hint,
          hintStyle:
              TextStyle(color: AppColors.textMutedC(context), fontSize: 28),
          filled: true,
          fillColor: AppColors.textMutedC(context).withValues(alpha: 0.1),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        ),
        onSubmitted: (_) => _seek(),
      ),
    );
  }

  Widget _buildSeparator() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        ':',
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: AppColors.textMutedC(context),
        ),
      ),
    );
  }
}
