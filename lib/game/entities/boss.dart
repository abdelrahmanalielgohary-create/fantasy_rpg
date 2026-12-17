import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import 'enemy.dart';

/// A single boss projectile.
///
/// Bullets are `PositionComponent`s (not part of the boss) so they keep
/// travelling after the boss moves or dies, the way a bullet-hell pattern is
/// expected to behave.
class BossProjectile extends PositionComponent with HasGameReference<RpgGame> {
  BossProjectile({
    required Vector2 position,
    required this.velocity,
    required this.damage,
    this.radius = 5,
    this.color = const Color(0xFFFF7A33),
    this.lifetime = 5,
  }) : super(
         position: position,
         size: Vector2.all(radius * 2),
         anchor: Anchor.center,
         priority: 35,
       );

  final Vector2 velocity;
  final double damage;
  final double radius;
  final Color color;
  final double lifetime;

  double _age = 0;

  final _glowPaint = Paint()
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
  final _corePaint = Paint();
  final _trailPaint = Paint()
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= lifetime) {
      removeFromParent();
      return;
    }

    position += velocity * dt;

    final wallBox = Rect.fromCircle(
      center: Offset(position.x, position.y),
      radius: radius,
    );
    if (game.room.collides(wallBox)) {
      game.spawnHitSpark(position.clone(), color);
      removeFromParent();
      return;
    }

    final player = game.player;
    if (!game.run.gameOver &&
        position.distanceTo(player.position) <= radius + 9) {
      game.onPlayerHit(damage, from: position);
      game.spawnHitSpark(position.clone(), color);
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    _glowPaint.color = color.withValues(alpha: 0.35);
    _corePaint.color = color;
    _trailPaint.color = color.withValues(alpha: 0.45);

    final back = velocity.normalized() * -radius * 2.2;
    canvas.drawLine(c + Offset(back.x, back.y), c, _trailPaint);
    canvas.drawCircle(c, radius * 1.5, _glowPaint);
    canvas.drawCircle(c, radius * 0.7, _corePaint);
  }
}

/// Bullet-hell brain attached to a boss.
///
/// The boss walks and melees like any other enemy; this component layers the
/// ranged pattern on top and raises its intensity as the boss loses health:
///
/// * phase 1 (>66% hp): slow rings
/// * phase 2 (>33% hp): rings + aimed volley
/// * phase 3 (<=33% hp): dense rotating spiral, the "last stand"
class BossBulletHell extends Component with HasGameReference<RpgGame> {
  BossBulletHell({required this.boss});

  final Enemy boss;
  static const int maxBullets = 220;

  final math.Random _random = math.Random();

  double _ringTimer = 1.6;
  double _volleyTimer = 0.9;
  double _spiralTimer = 0;
  double _spiralAngle = 0;
  int _lastPhase = 1;

  double get _hp => boss.hpFraction;

  int get phase {
    if (_hp > 0.66) return 1;
    if (_hp > 0.33) return 2;
    return 3;
  }

  int get _liveBullets =>
      game.world.children.whereType<BossProjectile>().length;

  Color get _bulletColor => switch (phase) {
    1 => const Color(0xFFFF7A33),
    2 => const Color(0xFFFF4B4B),
    _ => const Color(0xFFFFD84D),
  };

  @override
  void update(double dt) {
    super.update(dt);
    if (!boss.isAlive || !boss.isMounted) {
      removeFromParent();
      return;
    }
    if (!game.run.hasStarted || game.run.gameOver || game.run.gameWon) return;

    // Entering a new phase summons adds so the fight escalates in waves.
    final currentPhase = phase;
    if (currentPhase != _lastPhase) {
      _lastPhase = currentPhase;
      _summonAdds(currentPhase);
    }

    final speed = 70 + phase * 18.0;
    final damage = boss.touchDamage * (0.45 + phase * 0.1);

    // Rings: a breathing pattern that punishes standing still.
    _ringTimer -= dt;
    final ringEvery = switch (phase) {
      1 => 2.4,
      2 => 2.0,
      _ => 1.7,
    };
    if (_ringTimer <= 0) {
      _ringTimer = ringEvery;
      _fireRing(count: 8 + phase * 4, speed: speed, damage: damage);
    }

    // Aimed volley from phase 2 on.
    if (phase >= 2) {
      _volleyTimer -= dt;
      if (_volleyTimer <= 0) {
        _volleyTimer = phase == 2 ? 1.6 : 1.05;
        _fireAimed(
          count: phase == 2 ? 3 : 5,
          speed: speed * 1.25,
          damage: damage,
        );
      }
    }

    // Spiral in the final phase.
    if (phase >= 3) {
      _spiralTimer -= dt;
      if (_spiralTimer <= 0) {
        _spiralTimer = 0.09;
        _spiralAngle += 0.42;
        _fire(
          Vector2(math.cos(_spiralAngle), math.sin(_spiralAngle)) *
              (speed * 1.1),
          damage,
          4,
        );
        _fire(
          Vector2(
                math.cos(_spiralAngle + math.pi),
                math.sin(_spiralAngle + math.pi),
              ) *
              (speed * 1.1),
          damage,
          4,
        );
      }
    }
  }

  /// Phase 2 calls two wisps, phase 3 calls three slimes. Capped so a long
  /// boss fight can never flood the arena.
  void _summonAdds(int newPhase) {
    if (game.enemies.length >= 45) return;
    final kind = newPhase == 2 ? EnemyKind.wisp : EnemyKind.slime;
    final count = newPhase == 2 ? 2 : 3;
    for (var i = 0; i < count; i++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final spot = game.freeSpotNear(boss.position, angle, 46);
      if (spot == null) continue;
      game.spawnEnemy(
        kind: kind,
        hpMul: boss.hpMul * 0.6,
        damageMul: boss.damageMul,
        at: spot,
        speedMul: 1.1,
      );
    }
    game.spawnShockwave(
      boss.position,
      radius: 70,
      color: _bulletColor,
      lifetime: 0.4,
    );
  }

  void _fireRing({
    required int count,
    required double speed,
    required double damage,
  }) {
    final offset = _random.nextDouble() * math.pi * 2;
    for (var i = 0; i < count; i++) {
      final angle = offset + i * (math.pi * 2 / count);
      _fire(Vector2(math.cos(angle), math.sin(angle)) * speed, damage, 5);
    }
    game.addShake(1.2, 0.1);
  }

  void _fireAimed({
    required int count,
    required double speed,
    required double damage,
  }) {
    final toPlayer = game.player.position - boss.position;
    if (toPlayer.length2 < 0.001) return;
    final base = math.atan2(toPlayer.y, toPlayer.x);
    const spread = 0.16;
    for (var i = 0; i < count; i++) {
      final angle = base + (i - (count - 1) / 2) * spread;
      _fire(Vector2(math.cos(angle), math.sin(angle)) * speed, damage, 6);
    }
  }

  void _fire(Vector2 velocity, double damage, double radius) {
    if (_liveBullets >= maxBullets) return;
    game.world.add(
      BossProjectile(
        position: boss.position.clone(),
        velocity: velocity,
        damage: damage,
        radius: radius,
        color: _bulletColor,
      ),
    );
  }
}
