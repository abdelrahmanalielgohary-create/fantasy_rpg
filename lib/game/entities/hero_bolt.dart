import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import 'enemy.dart';

enum HeroBoltVisual { bolt, arrow }

/// Player projectile for ranged weapon classes (staff bolt, bow arrow).
///
/// Unlike enemy fireballs, a hero bolt routes its damage through
/// [Player.applyWeaponHit] so burn/chill/lifesteal/crit/nova keep working
/// exactly like melee hits.
class HeroBolt extends PositionComponent with HasGameReference<RpgGame> {
  HeroBolt({
    required Vector2 position,
    required this.direction,
    required this.damage,
    this.crit = false,
    this.speed = 340,
    this.pierce = 0,
    this.visual = HeroBoltVisual.bolt,
    this.color = const Color(0xFFFF7A33),
    this.lifetime = 1.4,
    this.knockback = 120,
  }) : super(
         position: position,
         size: Vector2.all(12),
         anchor: Anchor.center,
         priority: 30,
       );

  final Vector2 direction;
  final double damage;
  final bool crit;
  final double speed;
  int pierce;
  final HeroBoltVisual visual;
  final Color color;
  final double lifetime;
  final double knockback;

  double _age = 0;
  final Set<Enemy> _hit = <Enemy>{};

  final _glowPaint = Paint();
  final _corePaint = Paint();
  final _shaftPaint = Paint()
    ..color = const Color(0xFFE8E4F0)
    ..strokeWidth = 2.4
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.run.hasStarted || game.run.gameOver || game.run.gameWon) return;

    _age += dt;
    if (_age >= lifetime) {
      removeFromParent();
      return;
    }

    final step = direction * (speed * dt);
    position.add(step);

    final wallBox = Rect.fromCircle(
      center: Offset(position.x, position.y),
      radius: 4,
    );
    if (game.room.collides(wallBox)) {
      game.spawnHitSpark(position.clone(), color);
      removeFromParent();
      return;
    }

    for (final enemy in List<Enemy>.of(game.enemies)) {
      if (!enemy.isAlive || _hit.contains(enemy)) continue;
      if (position.distanceTo(enemy.position) > enemy.radius + 6) continue;
      _hit.add(enemy);
      final dir = direction.length2 > 0.001 ? direction.normalized() : step;
      game.player.applyWeaponHit(
        enemy,
        damage,
        knockback: dir * knockback,
        crit: crit,
      );
      game.spawnHitSpark(enemy.position.clone(), color);
      if (pierce <= 0) {
        removeFromParent();
        return;
      }
      pierce--;
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    _glowPaint.color = color.withValues(alpha: 0.45);
    _corePaint.color = color;

    if (visual == HeroBoltVisual.arrow) {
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
        _corePaint,
      );
      canvas.restore();
      return;
    }

    final back = direction.length2 > 0.001
        ? direction.normalized() * -8
        : Vector2.zero();
    canvas.drawCircle(c, 8, _glowPaint);
    canvas.drawCircle(c, 4, _corePaint);
    canvas.drawCircle(
      c + Offset(back.x, back.y),
      2.5,
      _glowPaint,
    );
  }
}
