import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';

/// A tiny XP pickup that flies to the player. Keeping it as an entity (instead
/// of granting xp instantly) is what makes kills feel rewarding.
class EssenceOrb extends PositionComponent with HasGameReference<RpgGame> {
  EssenceOrb({required Vector2 position, required this.value})
    : super(
        position: position,
        size: Vector2.all(12),
        anchor: Anchor.center,
        priority: 20,
      );

  final int value;
  double _age = 0;

  final _glow = Paint()..color = const Color(0x44E3B04B);
  final _core = Paint()..color = const Color(0xFFE3B04B);

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;

    final toPlayer = game.player.position - position;
    final distance = toPlayer.length;
    final magnetBonus = game.run.pets.pickupMagnetRange;
    final magnetized =
        _age > 0.18 || (magnetBonus > 0 && distance <= magnetBonus);

    if (magnetized && distance > 0.001) {
      // Accelerate: slow at first, then a satisfying zip into the player.
      final speed = 120 + _age * 900 + magnetBonus * 1.4;
      position.add(toPlayer / distance * (speed * dt));
    }

    if (distance < 14) {
      game.run.addEssence(value);
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final pulse = 1 + math.sin(_age * 18) * 0.15;
    canvas.drawCircle(c, 5.5 * pulse, _glow);
    canvas.drawCircle(c, 3.2 * pulse, _core);
  }
}
