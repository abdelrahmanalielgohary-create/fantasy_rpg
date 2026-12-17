import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';

/// How an enemy projectile looks. Behaviour (movement, wall collision, player
/// hit) is shared so a new ranged enemy only has to pick a visual.
enum ProjectileVisual { fire, arrow }

/// A projectile fired by a ranged enemy (`caster`, `archer`).
class Fireball extends PositionComponent with HasGameReference<RpgGame> {
  Fireball({
    required Vector2 position,
    required this.direction,
    required this.damage,
    this.speed = 180,
    this.lifetime = 3.5,
    this.visual = ProjectileVisual.fire,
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
  final ProjectileVisual visual;

  double _age = 0;

  final _glowPaint = Paint()..color = const Color(0x88FF5722);
  final _corePaint = Paint()..color = const Color(0xFFFFD84D);
  final _shaftPaint = Paint()
    ..color = const Color(0xFFE8E4F0)
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round;
  final _tipPaint = Paint()..color = const Color(0xFFFFD84D);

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

    // Projectiles no longer fly through walls: they burst on the first solid
    // tile, so cover actually protects the player from ranged enemies.
    final wallBox = Rect.fromCircle(
      center: Offset(position.x, position.y),
      radius: 4,
    );
    if (game.room.collides(wallBox)) {
      game.spawnHitSpark(
        position.clone(),
        visual == ProjectileVisual.fire
            ? const Color(0xFFFF5722)
            : const Color(0xFFE8E4F0),
      );
      removeFromParent();
      return;
    }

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
    if (visual == ProjectileVisual.arrow) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(math.atan2(direction.y, direction.x));
      canvas.drawLine(const Offset(-9, 0), const Offset(7, 0), _shaftPaint);
      canvas.drawPath(
        Path()
          ..moveTo(11, 0)
          ..lineTo(5, -4)
          ..lineTo(5, 4)
          ..close(),
        _tipPaint,
      );
      canvas.restore();
      return;
    }
    canvas.drawCircle(c, 8, _glowPaint);
    canvas.drawCircle(c, 4, _corePaint);
  }
}
