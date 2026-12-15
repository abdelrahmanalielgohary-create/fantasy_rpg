import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';

/// A simple arrow projectile shot by Arthur's clones.
class Arrow extends PositionComponent with HasGameReference<RpgGame> {
  Arrow({
    required Vector2 position,
    required double angle,
    required this.damage,
    this.speed = 320,
    this.lifetime = 2.0,
  }) : super(
         position: position,
         angle: angle,
         size: Vector2(14, 4),
         anchor: Anchor.center,
         priority: 22,
       );

  final double damage;
  final double speed;
  final double lifetime;

  double _age = 0;
  final _paint = Paint()..color = const Color(0xFFE8E4F0);

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.run.hasStarted || game.run.gameOver || game.run.gameWon) return;

    _age += dt;
    if (_age >= lifetime) {
      removeFromParent();
      return;
    }

    final move = Vector2(math.cos(angle), math.sin(angle)) * (speed * dt);
    position.add(move);

    // Hit detection
    for (final enemy in game.enemies) {
      if (!enemy.isAlive) continue;
      if (position.distanceTo(enemy.position) < enemy.radius + 6) {
        enemy.takeDamage(damage, knockback: move.normalized() * 60);
        game.spawnHitSpark(position, const Color(0xFFE8E4F0));
        removeFromParent();
        return;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y), _paint);
    // Tip
    canvas.drawPath(
      Path()
        ..moveTo(size.x, -2)
        ..lineTo(size.x + 6, size.y / 2)
        ..lineTo(size.x, size.y + 2)
        ..close(),
      _paint,
    );
  }
}
