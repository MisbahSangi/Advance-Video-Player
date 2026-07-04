import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/control_bar_provider.dart';
import '../theme/app_theme.dart';

class ControlBarSettingsDialog extends StatelessWidget {
  const ControlBarSettingsDialog({super.key});

  /// Map button IDs to their display icons
  static IconData _getIcon(String id) {
    switch (id) {
      case 'screenshot':
        return Icons.camera_alt_outlined;
      case 'loop':
        return Icons.repeat;
      case 'speed':
        return Icons.speed_rounded;
      case 'playlist':
        return Icons.playlist_play;
      case 'fullscreen':
        return Icons.fullscreen_rounded;
      default:
        return Icons.widgets;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controlBar = context.watch<ControlBarProvider>();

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
          const Text('Control Bar'),
          const Spacer(),
          TextButton(
            onPressed: controlBar.resetToDefault,
            child: const Text('Reset', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 460
            ? 420
            : MediaQuery.of(context).size.width - 80,
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Info
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border:
                    Border.all(color: AppColors.info.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: AppColors.info, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Toggle buttons on/off and drag to reorder. Play/Pause, Previous, Next, and Seek buttons are always visible.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryC(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Section label
            Text(
              'Customizable Buttons',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimaryC(context),
              ),
            ),
            const SizedBox(height: 8),

            // Reorderable button list
            Expanded(
              child: ReorderableListView.builder(
                itemCount: controlBar.buttons.length,
                buildDefaultDragHandles: false,
                onReorder: controlBar.reorderButtons,
                proxyDecorator: (child, index, animation) {
                  return AnimatedBuilder(
                    animation: animation,
                    builder: (context, child) {
                      return Material(
                        elevation: 4,
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        child: child,
                      );
                    },
                    child: child,
                  );
                },
                itemBuilder: (context, index) {
                  final button = controlBar.buttons[index];
                  return _buildButtonItem(
                    context,
                    controlBar,
                    button,
                    index,
                  );
                },
              ),
            ),

            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),

            // Preview
            Text(
              'Preview',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimaryC(context),
              ),
            ),
            const SizedBox(height: 8),
            _buildPreview(context, controlBar),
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

  Widget _buildButtonItem(
    BuildContext context,
    ControlBarProvider controlBar,
    ControlBarButton button,
    int index,
  ) {
    return Container(
      key: ValueKey(button.id),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: button.visible
            ? AppColors.primaryRed.withValues(alpha: 0.08)
            : AppColors.surface(context),
        borderRadius: BorderRadius.circular(8),
        border: button.visible
            ? Border.all(color: AppColors.primaryRed.withValues(alpha: 0.2))
            : null,
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Icon(Icons.drag_handle,
                  color: AppColors.textMutedC(context), size: 20),
            ),
            const SizedBox(width: 8),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: button.visible
                    ? AppColors.primaryRed.withValues(alpha: 0.15)
                    : AppColors.card(context),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                _getIcon(button.id),
                color: button.visible
                    ? AppColors.primaryRed
                    : AppColors.textMutedC(context),
                size: 18,
              ),
            ),
          ],
        ),
        title: Text(
          button.label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: button.visible ? FontWeight.w600 : FontWeight.normal,
            color: button.visible
                ? AppColors.textPrimaryC(context)
                : AppColors.textMutedC(context),
          ),
        ),
        trailing: Switch(
          value: button.visible,
          onChanged: (_) => controlBar.toggleButton(button.id),
          activeTrackColor: AppColors.primaryRed,
        ),
      ),
    );
  }

  Widget _buildPreview(BuildContext context, ControlBarProvider controlBar) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Always-visible: volume
          const Icon(Icons.volume_up, color: Colors.white54, size: 18),
          const Spacer(),

          // Always-visible: seek back, prev, play, next, seek forward
          const Icon(Icons.replay_10, color: Colors.white54, size: 16),
          const SizedBox(width: 4),
          const Icon(Icons.skip_previous, color: Colors.white54, size: 16),
          const SizedBox(width: 4),
          Container(
            width: 28,
            height: 28,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.play_arrow, color: Colors.black, size: 18),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.skip_next, color: Colors.white54, size: 16),
          const SizedBox(width: 4),
          const Icon(Icons.forward_10, color: Colors.white54, size: 16),

          const Spacer(),

          // Customizable buttons (visible ones only)
          ...controlBar.visibleButtons.map((btn) {
            return Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Icon(
                _getIcon(btn.id),
                color: Colors.white70,
                size: 16,
              ),
            );
          }),
        ],
      ),
    );
  }
}
