import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../../core/palette.dart';

/// Screen-space HUD. Added to the game root, not to the world, so it is not
/// affected by the camera.
class Hud extends PositionComponent {
  Hud() : super(priority: 1000);

  @override
  Future<void> onLoad() async {
    final titlePaint = TextPaint(
      style: const TextStyle(
        fontSize: 13,
        height: 1.2,
        fontWeight: FontWeight.w700,
        color: Palette.accent,
        letterSpacing: 1.1,
      ),
    );
    final hintPaint = TextPaint(
      style: const TextStyle(
        fontSize: 10.5,
        height: 1.3,
        color: Palette.textDim,
        letterSpacing: 0.4,
      ),
    );

    add(
      TextComponent(
        text: 'M0  ·  PROTOTYPE',
        position: Vector2(14, 12),
        textRenderer: titlePaint,
      ),
    );
    add(
      TextComponent(
        text: 'WASD / arrows / left stick to move',
        position: Vector2(14, 32),
        textRenderer: hintPaint,
      ),
    );
  }
}
