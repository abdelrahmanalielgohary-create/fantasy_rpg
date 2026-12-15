import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import 'enemy.dart';

/// Blades that circle the player, granted by the `orbit` ability.
///
/// A single component owns all the blades so the game only ever has to add one
/// node; how many are visible is read from the run state every frame, which
/// means picking the card up mid-run works with no extra wiring.
class OrbitBlades extends PositionComponent with HasGameReference<RpgGame> {
  OrbitBlades() : super(priority: 40, anchor: Anchor.center);

  static const double orbitRadius = 62;
  static const double bladeRadius = 11;
  static const double angularSpeed = 3.1;
  static const double hitInterval = 0.5;

  double _angle = 0;
  final Map<Enemy, double> _cooldowns = <Enemy, double>{};

  final _bladePaint = Paint()..color = const Color(0xFFDCE6FF);
  final _bladeCorePaint = Paint()..color = const Color(0xFF8FB4FF);
  final _trailPaint = Paint()
    ..color = const Color(0x559BD8FF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;

  int get _count => game.run.orbitBlades;

  @override
  void update(double dt) {
    super.update(dt);

    for (final entry in _cooldowns.entries.toList()) {
      final next = entry.value - dt;
      if (next <= 0 || !entry.key.isAlive) {
        _cooldowns.remove(entry.key);
      } else {
        _cooldowns[entry.key] = next;
      }
    }

    final count = _count;
    if (count == 0 ||
        game.run.gameOver ||
        game.run.gameWon ||
        !game.run.hasStarted) {
      return;
    }

    _angle += dt * angularSpeed;
    position.setFrom(game.player.position);

    final damage = game.run.attackDamage * 0.55;
    for (var i = 0; i < count; i++) {
      final blade = _bladePosition(i, count);
      for (final enemy in List<Enemy>.of(game.enemies)) {
        if (!enemy.isAlive) continue;
        if (_cooldowns.containsKey(enemy)) continue;
        if (blade.distanceTo(enemy.position) > bladeRadius + enemy.radius) {
          continue;
        }
        _cooldowns[enemy] = hitInterval;
        final toEnemy = enemy.position - position;
        final knockDir = toEnemy.length2 > 0.001
            ? toEnemy.normalized()
            : Vector2(1, 0);
        enemy.takeDamage(damage, knockback: knockDir * 90);
        game.spawnHitSpark(enemy.position, const Color(0xFF9BD8FF));
      }
    }
  }

  Vector2 _bladePosition(int index, int count) {
    final angle = _angle + index * (math.pi * 2 / count);
    return position + Vector2(math.cos(angle), math.sin(angle)) * orbitRadius;
  }

  @override
  void render(Canvas canvas) {
    final count = _count;
    if (count == 0) return;

    final center = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(center, orbitRadius, _trailPaint);

    for (var i = 0; i < count; i++) {
      final blade = _bladePosition(i, count) - position + size / 2;
      final angle = _angle + i * (math.pi * 2 / count) + math.pi / 2;
      canvas.save();
      canvas.translate(blade.x, blade.y);
      canvas.rotate(angle);
      final path = Path()
        ..moveTo(0, -bladeRadius)
        ..lineTo(bladeRadius * 0.55, bladeRadius * 0.5)
        ..lineTo(0, bladeRadius * 0.2)
        ..lineTo(-bladeRadius * 0.55, bladeRadius * 0.5)
        ..close();
      canvas.drawPath(path, _bladePaint);
      canvas.drawCircle(Offset.zero, 2.4, _bladeCorePaint);
      canvas.restore();
    }
  }
}
