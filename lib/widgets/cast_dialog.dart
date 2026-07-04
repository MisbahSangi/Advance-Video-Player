import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cast_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';

class CastDialog extends StatefulWidget {
  const CastDialog({super.key});

  @override
  State<CastDialog> createState() => _CastDialogState();
}

class _CastDialogState extends State<CastDialog> {
  @override
  Widget build(BuildContext context) {
    final castProvider = context.watch<CastProvider>();
    final playerProvider = context.watch<PlayerProvider>();

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.cast, size: 24),
          const SizedBox(width: 12),
          const Text('Cast to Device'),
          const Spacer(),
          if (castProvider.state == CastState.discovering)
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () => castProvider.startDiscovery(),
              tooltip: 'Refresh',
            ),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 490
            ? 450
            : MediaQuery.of(context).size.width - 80,
        height: 400,
        child: Column(
          children: [
            // Connected Device (if any)
            if (castProvider.isConnected) ...[
              _buildConnectedDevice(castProvider, playerProvider),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
            ],

            // Device List Header
            Row(
              children: [
                const Text(
                  'Available Devices',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const Spacer(),
                Text(
                  '${castProvider.devices.length} found',
                  style: TextStyle(
                      color: AppColors.textMutedC(context), fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Device List
            Expanded(
              child: castProvider.devices.isEmpty
                  ? _buildEmptyState(castProvider)
                  : _buildDeviceList(castProvider),
            ),

            // Error Message
            if (castProvider.errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        castProvider.errorMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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

  Widget _buildConnectedDevice(
      CastProvider castProvider, PlayerProvider playerProvider) {
    final device = castProvider.connectedDevice!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          // Device Info
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  device.icon,
                  color: Theme.of(context).colorScheme.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Connected • ${device.typeLabel}',
                          style: TextStyle(
                            color: AppColors.textMutedC(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => castProvider.disconnect(),
                tooltip: 'Disconnect',
              ),
            ],
          ),

          // Now Playing (if casting)
          if (castProvider.currentMediaTitle != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface(context),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.music_video, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          castProvider.currentMediaTitle!,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Playback Controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.replay_10),
                        onPressed: () => castProvider.seek(
                          castProvider.position - const Duration(seconds: 10),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: Icon(
                            castProvider.isPlaying
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                          color: Colors.black,
                          onPressed: () {
                            if (castProvider.isPlaying) {
                              castProvider.pause();
                            } else {
                              castProvider.play();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.forward_10),
                        onPressed: () => castProvider.seek(
                          castProvider.position + const Duration(seconds: 10),
                        ),
                      ),
                      const SizedBox(width: 16),
                      IconButton(
                        icon: const Icon(Icons.stop),
                        onPressed: () => castProvider.stop(),
                        tooltip: 'Stop',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          // Cast Current Media Button
          if (castProvider.currentMediaUrl == null &&
              playerProvider.currentMediaUri != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.cast_connected),
                label: const Text('Cast Current Video'),
                onPressed: () {
                  castProvider.castMedia(
                    playerProvider.currentMediaUri!,
                    title: playerProvider.currentMediaName,
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(CastProvider castProvider) {
    if (castProvider.state == CastState.discovering) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(
              'Searching for devices...',
              style: TextStyle(color: AppColors.textMutedC(context)),
            ),
            const SizedBox(height: 8),
            Text(
              'Make sure your device is on the same network',
              style:
                  TextStyle(fontSize: 12, color: AppColors.textMutedC(context)),
            ),
          ],
        ),
      );
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cast, size: 64, color: AppColors.textMutedC(context)),
          const SizedBox(height: 16),
          Text(
            'No devices found',
            style:
                TextStyle(color: AppColors.textMutedC(context), fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            'Make sure your cast device is turned on\nand connected to the same network',
            style:
                TextStyle(fontSize: 12, color: AppColors.textMutedC(context)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh),
            label: const Text('Search Again'),
            onPressed: () => castProvider.startDiscovery(),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceList(CastProvider castProvider) {
    return ListView.builder(
      itemCount: castProvider.devices.length,
      itemBuilder: (context, index) {
        final device = castProvider.devices[index];
        final isConnected = castProvider.connectedDevice?.id == device.id;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: isConnected
                ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                : AppColors.surface(context),
            borderRadius: BorderRadius.circular(12),
            border: isConnected
                ? Border.all(color: Theme.of(context).colorScheme.primary)
                : null,
          ),
          child: ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isConnected
                    ? Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.2)
                    : AppColors.textMutedC(context).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                device.icon,
                color: isConnected
                    ? Theme.of(context).colorScheme.primary
                    : AppColors.textMutedC(context),
              ),
            ),
            title: Text(
              device.name,
              style: TextStyle(
                fontWeight: isConnected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.typeLabel,
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textMutedC(context)),
                ),
                if (device.manufacturer != null)
                  Text(
                    device.manufacturer!,
                    style: TextStyle(
                        fontSize: 11, color: AppColors.textMutedC(context)),
                  ),
              ],
            ),
            trailing: isConnected
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Connected',
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                : castProvider.state == CastState.connecting
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : IconButton(
                        icon: const Icon(Icons.cast),
                        onPressed: () => castProvider.connect(device),
                        tooltip: 'Connect',
                      ),
            onTap: isConnected ? null : () => castProvider.connect(device),
          ),
        );
      },
    );
  }
}
