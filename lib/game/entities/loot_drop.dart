import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';

/// An equipment drop left on the floor by an enemy, elite or boss.
///
/// It drifts toward the player when close and grants a random unowned item
/// (or coins when the collection is complete) when touched.
class LootDrop extends PositionComponent with HasGameReference<RpgGame> {
  LootDrop({required Vector2 position, this.boss = false})
    : super(
        position: position,
        size: Vector2.all(16),
        anchor: Anchor.center,
        priority: 24,
      );

  final bool boss;

  double _age = 0;
  bool _picked = false;

  Color get color =>
      boss ? const Color(0xFFE3B04B) : const Color(0xFFC084FC);

  @override
  void update(double dt) {
    super.update(dt);
    if (_picked ||
        !game.run.hasStarted ||
        game.run.gameOver ||
        game.run.gameWon) {
      return;
    }
    _age += dt;

    final toPlayer = game.player.position - position;
    final distance = toPlayer.length;
    if (distance < 95 && distance > 0.001) {
      position.add(toPlayer / distance * (110 * dt));
    }

    if (position.distanceTo(game.player.position) < 24) {
      _picked = true;
      game.collectLootDrop(this);
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final pulse = 0.5 + 0.5 * math.sin(_age * 5);
    final glow = Paint()..color = color.withValues(alpha: 0.22 + pulse * 0.18);
    final body = Paint()..color = color;
    final core = Paint()..color = const Color(0xFFFFF2B0);

    canvas.drawCircle(c, 14 + pulse * 3, glow);

    // Diamond gem.
    final path = Path()
      ..moveTo(c.dx, c.dy - 8)
      ..lineTo(c.dx + 7, c.dy)
      ..lineTo(c.dx, c.dy + 8)
      ..lineTo(c.dx - 7, c.dy)
      ..close();
    canvas.drawPath(path, body);
    canvas.drawCircle(c.translate(-2, -2), 2.2, core);

    if (boss) {
      // Small crown notch so boss loot reads as special.
      final crown = Paint()..color = const Color(0xFFFFF2B0);
      canvas.drawRect(
        Rect.fromCenter(center: c.translate(0, -11), width: 10, height: 3),
        crown,
      );
    }
  }
}
