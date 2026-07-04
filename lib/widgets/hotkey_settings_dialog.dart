import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/hotkey_provider.dart';
import '../theme/app_theme.dart';

class HotkeySettingsDialog extends StatelessWidget {
  const HotkeySettingsDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final hotkeyProvider = context.watch<HotkeyProvider>();

    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.keyboard,
                size: 24, color: AppColors.primaryRed),
          ),
          const SizedBox(width: 12),
          const Text('Keyboard Shortcuts'),
          const Spacer(),
          TextButton.icon(
            onPressed: () => _showResetConfirmDialog(context, hotkeyProvider),
            icon: const Icon(Icons.restore, size: 18),
            label: const Text('Reset'),
            style: TextButton.styleFrom(foregroundColor: AppColors.primaryRed),
          ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 590
            ? 550
            : MediaQuery.of(context).size.width - 80,
        height: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Instructions
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      size: 18, color: AppColors.textMutedC(context)),
                  const SizedBox(width: 8),
                  Text(
                    'Click on a shortcut to change it',
                    style: TextStyle(
                        fontSize: 13, color: AppColors.textMutedC(context)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Shortcuts List
            Expanded(
              child: ListView.builder(
                itemCount: PlayerAction.values.length,
                itemBuilder: (context, index) {
                  final action = PlayerAction.values[index];
                  final hotkey = hotkeyProvider.getHotkeyForAction(action);
                  return _HotkeyListItem(
                    action: action,
                    hotkey: hotkey,
                    onEdit: () => _showEditDialog(
                        context, action, hotkey, hotkeyProvider),
                    onClear: () => hotkeyProvider.clearHotkey(action),
                  );
                },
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

  void _showResetConfirmDialog(BuildContext context, HotkeyProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset All Shortcuts?'),
        content: const Text(
            'This will restore all keyboard shortcuts to their default values.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style:
                ElevatedButton.styleFrom(backgroundColor: AppColors.primaryRed),
            onPressed: () {
              provider.resetToDefaults();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Shortcuts reset to defaults'),
                  backgroundColor: AppColors.success,
                ),
              );
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(
    BuildContext context,
    PlayerAction action,
    HotkeyBinding? currentHotkey,
    HotkeyProvider provider,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _HotkeyEditDialog(
        action: action,
        currentHotkey: currentHotkey,
        onSave: (newHotkey) {
          provider.setHotkey(action, newHotkey);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('Shortcut updated for ${_getLabelForAction(action)}'),
              backgroundColor: AppColors.success,
            ),
          );
        },
        onClear: () {
          provider.clearHotkey(action);
        },
      ),
    );
  }

  static String _getLabelForAction(PlayerAction action) {
    switch (action) {
      case PlayerAction.playPause:
        return 'Play / Pause';
      case PlayerAction.seekForward5:
        return 'Seek Forward 5s';
      case PlayerAction.seekForward10:
        return 'Seek Forward 10s';
      case PlayerAction.seekBackward5:
        return 'Seek Backward 5s';
      case PlayerAction.seekBackward10:
        return 'Seek Backward 10s';
      case PlayerAction.volumeUp:
        return 'Volume Up';
      case PlayerAction.volumeDown:
        return 'Volume Down';
      case PlayerAction.toggleMute:
        return 'Toggle Mute';
      case PlayerAction.toggleFullscreen:
        return 'Toggle Fullscreen';
      case PlayerAction.nextTrack:
        return 'Next Track';
      case PlayerAction.previousTrack:
        return 'Previous Track';
      case PlayerAction.toggleSubtitles:
        return 'Toggle Subtitles';
      case PlayerAction.togglePiP:
        return 'Toggle Mini Player';
      case PlayerAction.speedUp:
        return 'Speed Up';
      case PlayerAction.speedDown:
        return 'Speed Down';
      case PlayerAction.takeScreenshot:
        return 'Take Screenshot';
      case PlayerAction.showPlaylist:
        return 'Show Playlist';
      case PlayerAction.showHelp:
        return 'Show Help';
      case PlayerAction.openFile:
        return 'Open File';
      case PlayerAction.frameForward:
        return 'Frame Forward';
      case PlayerAction.frameBackward:
        return 'Frame Backward';
      case PlayerAction.toggleAlwaysOnTop:
        return 'Always on Top';
      case PlayerAction.goToTime:
        return 'Go to Time';
    }
  }
}

class _HotkeyListItem extends StatefulWidget {
  final PlayerAction action;
  final HotkeyBinding? hotkey;
  final VoidCallback onEdit;
  final VoidCallback onClear;

  const _HotkeyListItem({
    required this.action,
    this.hotkey,
    required this.onEdit,
    required this.onClear,
  });

  @override
  State<_HotkeyListItem> createState() => _HotkeyListItemState();
}

class _HotkeyListItemState extends State<_HotkeyListItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 4),
        decoration: BoxDecoration(
          color: _isHovered ? AppColors.surface(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surface(context),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(_getIconForAction(widget.action), size: 20),
          ),
          title: Text(
            _getLabelForAction(widget.action),
            style: const TextStyle(fontSize: 14),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Shortcut Key Chip
              InkWell(
                onTap: widget.onEdit,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: widget.hotkey != null
                        ? AppColors.background(context)
                        : AppColors.surface(context),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _isHovered
                          ? AppColors.primaryRed.withValues(alpha: 0.5)
                          : AppColors.textMutedC(context)
                              .withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _getKeyLabel(widget.hotkey),
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: widget.hotkey != null
                              ? AppColors.textPrimaryC(context)
                              : AppColors.textMutedC(context),
                        ),
                      ),
                      if (_isHovered) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.edit,
                          size: 14,
                          color: AppColors.primaryRed.withValues(alpha: 0.8),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Clear button (only when hovered and has hotkey)
              if (_isHovered && widget.hotkey != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  onPressed: widget.onClear,
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Clear shortcut',
                  style: IconButton.styleFrom(
                    foregroundColor: AppColors.textMutedC(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  IconData _getIconForAction(PlayerAction action) {
    switch (action) {
      case PlayerAction.playPause:
        return Icons.play_arrow;
      case PlayerAction.seekForward5:
        return Icons.forward_5;
      case PlayerAction.seekForward10:
        return Icons.forward_10;
      case PlayerAction.seekBackward5:
        return Icons.replay_5;
      case PlayerAction.seekBackward10:
        return Icons.replay_10;
      case PlayerAction.volumeUp:
        return Icons.volume_up;
      case PlayerAction.volumeDown:
        return Icons.volume_down;
      case PlayerAction.toggleMute:
        return Icons.volume_off;
      case PlayerAction.toggleFullscreen:
        return Icons.fullscreen;
      case PlayerAction.nextTrack:
        return Icons.skip_next;
      case PlayerAction.previousTrack:
        return Icons.skip_previous;
      case PlayerAction.toggleSubtitles:
        return Icons.subtitles;
      case PlayerAction.togglePiP:
        return Icons.picture_in_picture;
      case PlayerAction.speedUp:
        return Icons.fast_forward;
      case PlayerAction.speedDown:
        return Icons.fast_rewind;
      case PlayerAction.takeScreenshot:
        return Icons.camera_alt;
      case PlayerAction.showPlaylist:
        return Icons.playlist_play;
      case PlayerAction.showHelp:
        return Icons.help_outline;
      case PlayerAction.openFile:
        return Icons.folder_open;
      case PlayerAction.frameForward:
        return Icons.skip_next;
      case PlayerAction.frameBackward:
        return Icons.skip_previous;
      case PlayerAction.toggleAlwaysOnTop:
        return Icons.push_pin;
      case PlayerAction.goToTime:
        return Icons.access_time;
    }
  }

  String _getLabelForAction(PlayerAction action) {
    return HotkeySettingsDialog._getLabelForAction(action);
  }

  String _getKeyLabel(HotkeyBinding? hotkey) {
    if (hotkey == null) return 'Not Set';

    final parts = <String>[];
    if (hotkey.ctrl) parts.add('Ctrl');
    if (hotkey.shift) parts.add('Shift');
    if (hotkey.alt) parts.add('Alt');

    final keyLabel = _getKeyName(hotkey.key);
    parts.add(keyLabel);

    return parts.join(' + ');
  }

  String _getKeyName(LogicalKeyboardKey key) {
    final keyMap = {
      LogicalKeyboardKey.space: 'Space',
      LogicalKeyboardKey.enter: 'Enter',
      LogicalKeyboardKey.escape: 'Esc',
      LogicalKeyboardKey.arrowUp: '↑',
      LogicalKeyboardKey.arrowDown: '↓',
      LogicalKeyboardKey.arrowLeft: '←',
      LogicalKeyboardKey.arrowRight: '→',
      LogicalKeyboardKey.backspace: 'Backspace',
      LogicalKeyboardKey.delete: 'Delete',
      LogicalKeyboardKey.tab: 'Tab',
      LogicalKeyboardKey.home: 'Home',
      LogicalKeyboardKey.end: 'End',
      LogicalKeyboardKey.pageUp: 'Page Up',
      LogicalKeyboardKey.pageDown: 'Page Down',
      LogicalKeyboardKey.bracketLeft: '[',
      LogicalKeyboardKey.bracketRight: ']',
    };

    if (keyMap.containsKey(key)) return keyMap[key]!;

    final keyLabel = key.keyLabel;
    if (keyLabel.isNotEmpty) return keyLabel.toUpperCase();

    return key.debugName?.replaceAll('Key ', '') ?? '?';
  }
}

class _HotkeyEditDialog extends StatefulWidget {
  final PlayerAction action;
  final HotkeyBinding? currentHotkey;
  final Function(HotkeyBinding) onSave;
  final VoidCallback onClear;

  const _HotkeyEditDialog({
    required this.action,
    this.currentHotkey,
    required this.onSave,
    required this.onClear,
  });

  @override
  State<_HotkeyEditDialog> createState() => _HotkeyEditDialogState();
}

class _HotkeyEditDialogState extends State<_HotkeyEditDialog> {
  LogicalKeyboardKey? _pressedKey;
  bool _ctrl = false;
  bool _shift = false;
  bool _alt = false;
  bool _isListening = true;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.keyboard, size: 24),
          const SizedBox(width: 12),
          Text(
              'Set Shortcut:  ${HotkeySettingsDialog._getLabelForAction(widget.action)}'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Key Capture Area
          Focus(
            focusNode: _focusNode,
            autofocus: true,
            onKeyEvent: (node, event) {
              if (!_isListening) return KeyEventResult.ignored;

              if (event is KeyDownEvent) {
                // Ignore modifier keys alone
                if (_isModifierKey(event.logicalKey)) {
                  return KeyEventResult.handled;
                }

                setState(() {
                  _pressedKey = event.logicalKey;
                  _ctrl = HardwareKeyboard.instance.isControlPressed;
                  _shift = HardwareKeyboard.instance.isShiftPressed;
                  _alt = HardwareKeyboard.instance.isAltPressed;
                  _isListening = false;
                });
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _pressedKey = null;
                  _ctrl = false;
                  _shift = false;
                  _alt = false;
                  _isListening = true;
                });
                _focusNode.requestFocus();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: MediaQuery.of(context).size.width > 390
                    ? 350
                    : MediaQuery.of(context).size.width - 80,
                height: 120,
                decoration: BoxDecoration(
                  color: AppColors.background(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _isListening ? AppColors.primaryRed : Colors.green,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color:
                          (_isListening ? AppColors.primaryRed : Colors.green)
                              .withValues(alpha: 0.2),
                      blurRadius: 12,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isListening) ...[
                      Icon(Icons.keyboard,
                          size: 32, color: AppColors.textMutedC(context)),
                      const SizedBox(height: 12),
                      Text(
                        'Press any key combination.. .',
                        style: TextStyle(
                            fontSize: 14, color: AppColors.textMutedC(context)),
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_ctrl) _buildKeyChip('Ctrl'),
                          if (_shift) _buildKeyChip('Shift'),
                          if (_alt) _buildKeyChip('Alt'),
                          if (_pressedKey != null)
                            _buildKeyChip(_getKeyName(_pressedKey!),
                                isPrimary: true),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Click here to try again',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textMutedC(context)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Current shortcut info
          if (widget.currentHotkey != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.info_outline,
                      size: 16, color: AppColors.textMutedC(context)),
                  const SizedBox(width: 8),
                  Text(
                    'Current:  ${_getCurrentKeyLabel()}',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textMutedC(context)),
                  ),
                ],
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            widget.onClear();
            Navigator.pop(context);
          },
          child: const Text('Clear Shortcut'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _pressedKey != null
              ? () {
                  widget.onSave(HotkeyBinding(
                    key: _pressedKey!,
                    ctrl: _ctrl,
                    shift: _shift,
                    alt: _alt,
                  ));
                  Navigator.pop(context);
                }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryRed,
            foregroundColor: Colors.white,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }

  Widget _buildKeyChip(String label, {bool isPrimary = false}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isPrimary ? AppColors.primaryRed : AppColors.surface(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isPrimary
              ? AppColors.primaryRed
              : AppColors.textMutedC(context).withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
          color: isPrimary ? Colors.white : AppColors.textSecondaryC(context),
        ),
      ),
    );
  }

  bool _isModifierKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.controlLeft ||
        key == LogicalKeyboardKey.controlRight ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.altLeft ||
        key == LogicalKeyboardKey.altRight ||
        key == LogicalKeyboardKey.metaLeft ||
        key == LogicalKeyboardKey.metaRight;
  }

  String _getKeyName(LogicalKeyboardKey key) {
    final keyMap = {
      LogicalKeyboardKey.space: 'Space',
      LogicalKeyboardKey.enter: 'Enter',
      LogicalKeyboardKey.escape: 'Esc',
      LogicalKeyboardKey.arrowUp: '↑',
      LogicalKeyboardKey.arrowDown: '↓',
      LogicalKeyboardKey.arrowLeft: '←',
      LogicalKeyboardKey.arrowRight: '→',
      LogicalKeyboardKey.backspace: 'Backspace',
      LogicalKeyboardKey.delete: 'Delete',
      LogicalKeyboardKey.tab: 'Tab',
    };

    if (keyMap.containsKey(key)) return keyMap[key]!;

    final keyLabel = key.keyLabel;
    if (keyLabel.isNotEmpty) return keyLabel.toUpperCase();

    return key.debugName?.replaceAll('Key ', '') ?? '?';
  }

  String _getCurrentKeyLabel() {
    if (widget.currentHotkey == null) return 'None';

    final parts = <String>[];
    if (widget.currentHotkey!.ctrl) parts.add('Ctrl');
    if (widget.currentHotkey!.shift) parts.add('Shift');
    if (widget.currentHotkey!.alt) parts.add('Alt');
    parts.add(_getKeyName(widget.currentHotkey!.key));

    return parts.join(' + ');
  }
}
