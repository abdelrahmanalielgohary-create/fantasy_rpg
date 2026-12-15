import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';

/// A fireball projectile shot by the `caster` enemy type.
class Fireball extends PositionComponent with HasGameReference<RpgGame> {
  Fireball({
    required Vector2 position,
    required this.direction,
    required this.damage,
    this.speed = 180,
    this.lifetime = 3.5,
  }) : super(
         position: position,
         size: Vector2.all(12),
         anchor: Anchor.center,
         priority: 22,
       );

  final Vector2 direction;
  final double damage;
  final double speed;
  final double lifetime;

  double _age = 0;

  final _glowPaint = Paint()..color = const Color(0x88FF5722);
  final _corePaint = Paint()..color = const Color(0xFFFFD84D);

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.run.hasStarted || game.run.gameOver || game.run.gameWon) return;

    _age += dt;
    if (_age >= lifetime) {
      removeFromParent();
      return;
    }

    position.add(direction * (speed * dt));

    // Check hit on player
    final isAlex = game.run.selectedHero.id == 'alex';
    final hitDist = isAlex ? 10.0 : 14.0;
    if (position.distanceTo(game.player.position) < hitDist) {
      if (!game.player.isInvulnerable) {
        game.onPlayerHit(damage, from: position);
        game.spawnHitSpark(position, const Color(0xFFFF5722));
        removeFromParent();
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(c, 8, _glowPaint);
    canvas.drawCircle(c, 4, _corePaint);
  }
}
