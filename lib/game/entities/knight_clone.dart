import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import 'arrow.dart';

/// A loyal knight clone summoned by Arthur's Ultimate ability.
/// They stay near the player and shoot arrows at enemies.
class KnightClone extends PositionComponent with HasGameReference<RpgGame> {
  KnightClone({
    required Vector2 position,
    required this.damage,
    required this.index,
    this.lifetime = 3.0,
    this.orbitRadius = 42,
  }) : super(
         position: position,
         size: Vector2.all(20),
         anchor: Anchor.center,
         priority: 25,
       );

  final double damage;
  final double lifetime;
  final int index;
  final double orbitRadius;

  double _age = 0;
  double _shootCooldown = 0;
  double _wobble = 0;

  final _shadowPaint = Paint()..color = const Color(0x44000000);
  final _armorPaint = Paint()..color = const Color(0xFFD4A017);
  final _darkArmorPaint = Paint()..color = const Color(0xFF8B680D);
  final _skinPaint = Paint()..color = const Color(0xFFE9C6A0);
  final _eyePaint = Paint()..color = const Color(0xFF101018);

  @override
  void update(double dt) {
    super.update(dt);
    if (!game.run.hasStarted || game.run.gameOver || game.run.gameWon) return;

    _age += dt;
    _wobble += dt * 10;
    if (_shootCooldown > 0) _shootCooldown -= dt;

    if (_age >= lifetime) {
      removeFromParent();
      return;
    }

    // Stay near Arthur (orbiting)
    final player = game.player;
    final angle = (_age * 1.5) + (index * math.pi * 2 / 3);
    final targetPos =
        player.position +
        Vector2(math.cos(angle), math.sin(angle)) * orbitRadius;

    // Smoothly follow the target position
    position.lerp(targetPos, dt * 8);

    // Shooting logic
    if (_shootCooldown <= 0) {
      final enemy = game.nearestEnemyTo(position);
      if (enemy != null && enemy.position.distanceTo(position) < 250) {
        _shootCooldown = 0.8;
        final toEnemy = enemy.position - position;
        game.world.add(
          Arrow(
            position: position.clone(),
            angle: math.atan2(toEnemy.y, toEnemy.x),
            damage: damage * 0.8,
          ),
        );
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final bob = math.sin(_wobble) * 1.5;

    canvas.drawOval(
      Rect.fromCenter(center: c + const Offset(0, 8), width: 18, height: 6),
      _shadowPaint,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c + Offset(0, 4 + bob), width: 18, height: 20),
        const Radius.circular(6),
      ),
      _armorPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c + Offset(0, 7 + bob), width: 18, height: 10),
        const Radius.circular(5),
      ),
      _darkArmorPaint,
    );

    canvas.drawCircle(c + Offset(0, -8 + bob), 6, _skinPaint);
    canvas.drawCircle(c + Offset(-2, -8 + bob), 1.2, _eyePaint);
    canvas.drawCircle(c + Offset(2, -8 + bob), 1.2, _eyePaint);

    // Draw a tiny bow or indicator?
    final bowPaint = Paint()
      ..color = const Color(0xFF5D4037)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawArc(
      Rect.fromCenter(center: c + const Offset(6, 4), width: 12, height: 16),
      -math.pi / 2,
      math.pi,
      false,
      bowPaint,
    );
  }
}
