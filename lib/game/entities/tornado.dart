import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import 'enemy.dart';

/// A homing twister / tornado summoned by Alex's Ultimate ability for 3 seconds.
class Tornado extends PositionComponent with HasGameReference<RpgGame> {
  Tornado({
    required Vector2 position,
    required this.damage,
    this.lifetime = 3.0,
    this.speed = 220,
  }) : super(
         position: position,
         size: Vector2.all(28),
         anchor: Anchor.center,
         priority: 28,
       );

  final double damage;
  final double lifetime;
  final double speed;

  double _age = 0;
  double _spin = 0;
  double _hitCooldown = 0;
  Enemy? _target;

  final _windOuter = Paint()
    ..color = const Color(0x9900E5FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;

  final _windInner = Paint()
    ..color = const Color(0xCCFF4081)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  final _corePaint = Paint()..color = const Color(0xFFFFFFFF);

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.run.hasStarted || game.run.gameOver || game.run.gameWon) return;

    _age += dt;
    _spin += dt * 14;
    if (_hitCooldown > 0) _hitCooldown -= dt;

    if (_age >= lifetime) {
      removeFromParent();
      return;
    }

    final target = _pickTarget();
    if (target != null && target.isAlive) {
      final to = target.position - position;
      final dist = to.length;
      if (dist > 5) {
        position.add(to / dist * (speed * dt));
      }

      if (dist <= target.radius + 12 && _hitCooldown <= 0) {
        _hitCooldown = 0.25;
        target.takeDamage(damage, knockback: to.normalized() * 120);
        game.spawnHitSpark(target.position, const Color(0xFF00E5FF));

        if (!target.isAlive) {
          _target = null;
        }
      }
    }
  }

  Enemy? _pickTarget() {
    final current = _target;
    if (current != null && current.isAlive && current.isMounted) return current;
    _target = game.nearestEnemyTo(position);
    return _target;
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(_spin);

    final path1 = Path();
    for (var i = 0; i < 3; i++) {
      final a = i * (math.pi * 2 / 3);
      final p = Offset(math.cos(a) * 12, math.sin(a) * 12);
      if (i == 0) {
        path1.moveTo(p.dx, p.dy);
      } else {
        path1.lineTo(p.dx, p.dy);
      }
    }
    path1.close();
    canvas.drawPath(path1, _windOuter);

    final path2 = Path();
    for (var i = 0; i < 3; i++) {
      final a = _spin + i * (math.pi * 2 / 3);
      final p = Offset(math.cos(a) * 7, math.sin(a) * 7);
      if (i == 0) {
        path2.moveTo(p.dx, p.dy);
      } else {
        path2.lineTo(p.dx, p.dy);
      }
    }
    path2.close();
    canvas.drawPath(path2, _windInner);

    canvas.drawCircle(Offset.zero, 3, _corePaint);
    canvas.restore();
  }
}
