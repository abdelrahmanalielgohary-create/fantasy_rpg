import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import 'enemy.dart';

/// Homing star shard fired by the `seeker` ability.
class SeekerBolt extends PositionComponent with HasGameReference<RpgGame> {
  SeekerBolt({
    required Vector2 position,
    required this.damage,
    this.speed = 250,
    this.lifetime = 3,
  }) : super(
         position: position,
         size: Vector2.all(10),
         anchor: Anchor.center,
         priority: 30,
       );

  final double damage;
  final double speed;
  final double lifetime;

  double _age = 0;
  double _spin = 0;
  Enemy? _target;

  final _glowPaint = Paint()..color = const Color(0x669BD8FF);
  final _corePaint = Paint()..color = const Color(0xFFCFE9FF);

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.run.hasStarted || game.run.gameOver || game.run.gameWon) return;
    _age += dt;
    _spin += dt * 12;
    if (_age >= lifetime) {
      removeFromParent();
      return;
    }

    final target = _pickTarget();
    if (target == null) return;

    final to = target.position - position;
    final distance = to.length;
    if (distance <= target.radius + 5) {
      target.takeDamage(damage, knockback: to / math.max(distance, 1) * 60);
      game.spawnHitSpark(target.position, const Color(0xFF9BD8FF));
      removeFromParent();
      return;
    }

    position.add(to / distance * (speed * dt));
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
    canvas.drawCircle(c, 6, _glowPaint);
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final angle = _spin + i * math.pi / 2;
      final p = c + Offset(math.cos(angle), math.sin(angle)) * 4.2;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, _corePaint);
  }
}
