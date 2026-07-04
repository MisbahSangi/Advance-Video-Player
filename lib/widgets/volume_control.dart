import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/player_provider.dart';

class VolumeControl extends StatelessWidget {
  const VolumeControl({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context. watch<PlayerProvider>();

    return Row(
      mainAxisSize: MainAxisSize. min,
      children: [
        IconButton(
          icon: Icon(
            _getVolumeIcon(player),
            color: Colors.white,
            size: 24,
          ),
          onPressed:  () => player.toggleMute(),
          padding: const EdgeInsets.all(8),
          constraints: const BoxConstraints(),
        ),
        SizedBox(
          width: 100,
          child:  SliderTheme(
            data: const SliderThemeData(
              trackHeight: 4,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value:  player.isMuted ? 0 : player.volume,
              max:  100,
              activeColor: Colors.white,
              inactiveColor: Colors. white38,
              onChanged: (value) => player.setVolume(value),
            ),
          ),
        ),
      ],
    );
  }

  IconData _getVolumeIcon(PlayerProvider player) {
    if (player.isMuted || player.volume == 0) return Icons.volume_off;
    if (player.volume < 50) return Icons.volume_down;
    return Icons.volume_up;
  }
}