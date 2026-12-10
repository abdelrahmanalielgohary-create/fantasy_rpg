import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import '../world/movement.dart';

enum EnemyKind { slime, wisp, brute, boss }

/// Base stats per enemy archetype, before wave scaling.
class EnemyBlueprint {
  const EnemyBlueprint({
    required this.hp,
    required this.damage,
    required this.speed,
    required this.radius,
    required this.color,
  });

  final double hp;
  final double damage;
  final double speed;
  final double radius;
  final Color color;
}

const Map<EnemyKind, EnemyBlueprint> enemyBlueprints = {
  EnemyKind.slime: EnemyBlueprint(
    hp: 24,
    damage: 4,
    speed: 46,
    radius: 12,
    color: Color(0xFF6FBF73),
  ),
  EnemyKind.wisp: EnemyBlueprint(
    hp: 16,
    damage: 4,
    speed: 82,
    radius: 10,
    color: Color(0xFF6FB8E8),
  ),
  EnemyKind.brute: EnemyBlueprint(
    hp: 70,
    damage: 9,
    speed: 36,
    radius: 17,
    color: Color(0xFFC4694E),
  ),
  EnemyKind.boss: EnemyBlueprint(
    hp: 260,
    damage: 16,
    speed: 30,
    radius: 28,
    color: Color(0xFFA45BD6),
  ),
};

class Enemy extends PositionComponent with HasGameReference<RpgGame> {
  Enemy({
    required this.kind,
    required Vector2 position,
    required this.hpMul,
    required this.damageMul,
  })  : blueprint = enemyBlueprints[kind]!,
        super(
          position: position,
          size: Vector2.all(enemyBlueprints[kind]!.radius * 2),
          anchor: Anchor.center,
          priority: 10,
        ) {
    maxHp = blueprint.hp * hpMul;
    hp = maxHp;
    touchDamage = blueprint.damage * damageMul;
  }

  final EnemyKind kind;
  final EnemyBlueprint blueprint;
  final double hpMul;
  final double damageMul;

  late double maxHp;
  late double hp;
  late double touchDamage;

  double get radius => blueprint.radius;

  final Vector2 _knockback = Vector2.zero();
  double _hitFlash = 0;
  double _touchCooldown = 0;
  double _wobble = 0;
  bool _dead = false;

  // Progress watchdog: an enemy that cannot reach the player (cornered behind
  // a wall) would otherwise stall the wave forever.
  final Vector2 _lastPos = Vector2.zero();
  double _travel = 0;
  double _travelWindow = 0;
  double _stuckWindows = 0;

  bool get isAlive => !_dead;

  void takeDamage(double amount, {Vector2? knockback}) {
    if (_dead) return;
    hp -= amount;
    _hitFlash = 0.12;
    if (knockback != null) _knockback.add(knockback);
    if (hp <= 0 && !_dead) {
      _dead = true;
      game.onEnemyKilled(this);
      removeFromParent();
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_dead) return;

    _wobble += dt * (6 + blueprint.speed * 0.03);
    if (_hitFlash > 0) _hitFlash -= dt;
    if (_touchCooldown > 0) _touchCooldown -= dt;

    final toPlayer = game.player.position - position;
    final distance = toPlayer.length;
    final stopDistance = radius + 15;

    if (distance > stopDistance) {
      final dir = toPlayer / distance;
      final step = dir * (blueprint.speed * dt);
      slideMove(position, Vector2.all(radius * 0.8), step, game.room);
    }

    // Knockback decays fast so it reads as an impact, not a slide.
    if (_knockback.length2 > 1) {
      slideMove(position, Vector2.all(radius * 0.8), _knockback * dt, game.room);
      _knockback.scale(0.82);
    } else {
      _knockback.setZero();
    }

    if (distance <= stopDistance + 6 && _touchCooldown <= 0) {
      _touchCooldown = 0.9;
      game.onPlayerHit(touchDamage, from: position);
    }

    _watchProgress(dt, distance, stopDistance);
  }

  void _watchProgress(double dt, double distance, double stopDistance) {
    if (_lastPos.isZero()) {
      _lastPos.setFrom(position);
      return;
    }

    _travel += position.distanceTo(_lastPos);
    _lastPos.setFrom(position);
    _travelWindow += dt;
    if (_travelWindow < 1) return;

    final closing = distance > stopDistance + 10;
    if (closing && _travel < 14) {
      _stuckWindows++;
      if (_stuckWindows >= 2) {
        _stuckWindows = 0;
        game.relocateEnemyNear(this);
      }
    } else {
      _stuckWindows = 0;
    }

    _travel = 0;
    _travelWindow = 0;
  }

  // --- Rendering -----------------------------------------------------------

  final _shadowPaint = Paint()..color = const Color(0x55000000);
  final _eyePaint = Paint()..color = const Color(0xFF101018);
  final _hpBackPaint = Paint()..color = const Color(0xCC101018);
  final _hpFillPaint = Paint()..color = const Color(0xFFE3534B);
  final _outlinePaint = Paint()
    ..color = const Color(0x66000000)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;

  @override
  void render(Canvas canvas) {
    final center = Offset(size.x / 2, size.y / 2);
    final r = radius;
    final bob = math.sin(_wobble) * (r * 0.08);

    canvas.drawOval(
      Rect.fromCenter(center: center.translate(0, r * 0.75), width: r * 2, height: r * 0.7),
      _shadowPaint,
    );

    final bodyPaint = Paint()
      ..color = _hitFlash > 0 ? const Color(0xFFFFFFFF) : blueprint.color;

    if (kind == EnemyKind.wisp) {
      final path = Path()
        ..moveTo(center.dx, center.dy - r + bob)
        ..lineTo(center.dx + r, center.dy + bob)
        ..lineTo(center.dx, center.dy + r + bob)
        ..lineTo(center.dx - r, center.dy + bob)
        ..close();
      canvas.drawPath(path, bodyPaint);
      canvas.drawPath(path, _outlinePaint);
    } else {
      canvas.drawCircle(center.translate(0, bob), r, bodyPaint);
      canvas.drawCircle(center.translate(0, bob), r, _outlinePaint);
    }

    // Eyes look at the player.
    final toPlayer = game.player.position - position;
    final look = toPlayer.length2 > 0
        ? (toPlayer..normalize())
        : Vector2(0, 1);
    final eyeY = center.dy + bob - r * 0.15;
    final eyeSpread = r * 0.35;
    final eyeOffset = Offset(look.x, look.y) * (r * 0.16);
    final eyeR = math.max(1.2, r * 0.13);
    canvas.drawCircle(
      Offset(center.dx - eyeSpread, eyeY) + eyeOffset,
      eyeR,
      _eyePaint,
    );
    canvas.drawCircle(
      Offset(center.dx + eyeSpread, eyeY) + eyeOffset,
      eyeR,
      _eyePaint,
    );

    // Boss gets a crown so it never gets lost in the crowd.
    if (kind == EnemyKind.boss) {
      final crown = Paint()..color = const Color(0xFFE3B04B);
      final y = center.dy + bob - r - 6;
      for (var i = -1; i <= 1; i++) {
        final x = center.dx + i * r * 0.55;
        canvas.drawPath(
          Path()
            ..moveTo(x - 4, y + 6)
            ..lineTo(x, y - 6)
            ..lineTo(x + 4, y + 6)
            ..close(),
          crown,
        );
      }
    }

    // Health bar, only once damaged.
    if (hp < maxHp) {
      final w = r * 1.8;
      final h = 3.0;
      final top = center.dy - r - 10;
      final left = center.dx - w / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, w, h),
          const Radius.circular(1.5),
        ),
        _hpBackPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, w * (hp / maxHp).clamp(0, 1), h),
          const Radius.circular(1.5),
        ),
        _hpFillPaint,
      );
    }
  }
}
