import 'package:flutter/material.dart';

import '../core/palette.dart';

/// Screen-space HUD drawn as a normal Flutter widget on top of the game
/// canvas. Keeping UI in Flutter (instead of Flame components) gives us full
/// styling and animation for free, and is where menus, the inventory and the
/// skill tree will live later.
class HudOverlay extends StatelessWidget {
  const HudOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'M0  ·  PROTOTYPE',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: Palette.accent,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'WASD / arrows / left stick to move',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 0.4,
              color: Palette.textDim,
            ),
          ),
        ],
      ),
    );
  }
}
