import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import '../world/movement.dart';
import 'fireball.dart';

enum EnemyKind { slime, wisp, brute, boss, caster }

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
  EnemyKind.caster: EnemyBlueprint(
    hp: 32,
    damage: 6,
    speed: 42,
    radius: 12,
    color: Color(0xFFFF5722),
  ),
};

class Enemy extends PositionComponent with HasGameReference<RpgGame> {
  Enemy({
    required this.kind,
    required Vector2 position,
    required this.hpMul,
    required this.damageMul,
  }) : blueprint = enemyBlueprints[kind]!,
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
  double _bossAbilityTimer = 0;
  double _shootTimer = 0;

  // Progress watchdog
  final Vector2 _lastPos = Vector2.zero();
  double _travel = 0;
  double _travelWindow = 0;
  double _stuckWindows = 0;

  // Navigation
  final List<Vector2> _path = <Vector2>[];
  int _pathIndex = 0;
  double _repathTimer = 0;
  bool _hasPath = false;

  static const double _repathInterval = 0.35;

  // Status effects
  double _slowTimer = 0;
  double _slowFactor = 1;
  double _burnDps = 0;
  double _burnTimer = 0;

  double get _speedScale => _slowTimer > 0 ? _slowFactor : 1;

  bool get isSlowed => _slowTimer > 0;
  bool get isBurning => _burnTimer > 0;

  void applySlow({required double factor, required double duration}) {
    _slowFactor = factor;
    _slowTimer = math.max(_slowTimer, duration);
  }

  void applyBurn({required double dps, required double duration}) {
    _burnDps = math.max(_burnDps, dps);
    _burnTimer = math.max(_burnTimer, duration);
  }

  Vector2 get collisionHalfSize => Vector2.all(radius * 0.8);

  bool get isAlive => !_dead;

  /// 1.0 at full health, 0.0 when dead. Drives boss phases and the HP bar.
  double get hpFraction => maxHp <= 0 ? 0 : (hp / maxHp).clamp(0.0, 1.0);

  void takeDamage(double amount, {Vector2? knockback, bool flash = true}) {
    if (_dead) return;
    hp -= amount;
    if (flash) _hitFlash = 0.12;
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
    if (_dead || !game.run.hasStarted || game.run.gameOver || game.run.gameWon) {
      return;
    }

    if (kind == EnemyKind.boss) {
      _bossAbilityTimer += dt;
      if (_bossAbilityTimer >= 3.0) {
        _bossAbilityTimer = 0;
        final isFinalBoss = game.waves.wave >= 10;
        game.spawnShockwave(
          position,
          radius: isFinalBoss ? 140 : 100,
          color: isFinalBoss
              ? const Color(0xFF00E5FF)
              : const Color(0xFFFF7A33),
          lifetime: 0.5,
        );
        game.addShake(isFinalBoss ? 6 : 3, 0.3);
      }
    }

    if (kind == EnemyKind.caster) {
      _shootTimer += dt;
      if (_shootTimer >= 2.2) {
        _shootTimer = 0;
        final toPlayer = game.player.position - position;
        if (toPlayer.length2 > 0.001) {
          game.world.add(
            Fireball(
              position: position.clone(),
              direction: toPlayer.normalized(),
              damage: touchDamage,
            ),
          );
        }
      }
    }

    _wobble += dt * (6 + blueprint.speed * 0.03);
    if (_hitFlash > 0) _hitFlash -= dt;
    if (_touchCooldown > 0) _touchCooldown -= dt;
    if (_slowTimer > 0) _slowTimer -= dt;
    if (_burnTimer > 0) {
      _burnTimer -= dt;
      takeDamage(_burnDps * dt, flash: false);
      if (_dead) return;
    }

    final toPlayer = game.player.position - position;
    final distance = toPlayer.length;
    final stopDistance = kind == EnemyKind.caster ? 130.0 : radius + 15;

    if (distance > stopDistance) {
      _navigate(dt, toPlayer, distance);
    }

    if (_knockback.length2 > 1) {
      slideMove(position, collisionHalfSize, _knockback * dt, game.room);
      _knockback.scale(0.82);
    } else {
      _knockback.setZero();
    }

    final isAlex = game.run.selectedHero.id == 'alex';
    final touchBuffer = isAlex ? 3.0 : 6.0;
    if (kind != EnemyKind.caster &&
        distance <= stopDistance + touchBuffer &&
        _touchCooldown <= 0) {
      _touchCooldown = 0.9;
      game.onPlayerHit(touchDamage, from: position);
    }

    _watchProgress(dt, distance, stopDistance);
  }

  void _navigate(double dt, Vector2 toPlayer, double distance) {
    final room = game.room;
    final half = collisionHalfSize;
    final speed = blueprint.speed * _speedScale;

    if (room.hasLineOfSight(
      position,
      game.player.position,
      halfWidth: half.x,
      halfHeight: half.y,
    )) {
      _hasPath = false;
      if (distance > 0.001) {
        slideMove(position, half, toPlayer / distance * (speed * dt), room);
      }
      return;
    }

    _repathTimer -= dt;
    if (!_hasPath || _repathTimer <= 0) {
      _repathTimer = _repathInterval;
      _path
        ..clear()
        ..addAll(game.pathFinder.findPath(position, game.player.position));
      _pathIndex = 0;
      _hasPath = _path.isNotEmpty;
    }

    if (!_hasPath) {
      if (distance > 0.001) {
        slideMove(position, half, toPlayer / distance * (speed * dt), room);
      }
      return;
    }

    while (_pathIndex + 1 < _path.length &&
        room.hasLineOfSight(
          position,
          _path[_pathIndex + 1],
          halfWidth: half.x,
          halfHeight: half.y,
        )) {
      _pathIndex++;
    }

    final target = _path[_pathIndex];
    final toWaypoint = target - position;
    if (toWaypoint.length2 < 64) {
      if (_pathIndex + 1 < _path.length) {
        _pathIndex++;
      } else {
        return;
      }
    }

    final remaining = target - position;
    if (remaining.length2 > 0.0001) {
      slideMove(position, half, remaining.normalized() * (speed * dt), room);
    }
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
    final isStage2 = game.run.stage == 2;

    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(0, r * 0.75),
        width: r * 2,
        height: r * 0.7,
      ),
      _shadowPaint,
    );

    var baseColor = blueprint.color;
    if (isStage2) {
      if (kind == EnemyKind.slime) {
        baseColor = const Color(0xFF4CAF50); // Goblin Green
      }
      if (kind == EnemyKind.wisp) {
        baseColor = const Color(0xFF26A69A); // Forest Spirit
      }
      if (kind == EnemyKind.brute) {
        baseColor = const Color(0xFF388E3C); // Orc Warrior
      }
      if (kind == EnemyKind.caster) {
        baseColor = const Color(0xFF7B1FA2); // Goblin Mage
      }
    }

    final bodyPaint = Paint()
      ..color = _hitFlash > 0
          ? const Color(0xFFFFFFFF)
          : isBurning
          ? Color.lerp(baseColor, const Color(0xFFFF7A33), 0.55)!
          : isSlowed
          ? Color.lerp(baseColor, const Color(0xFF9BD8FF), 0.5)!
          : baseColor;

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

    // Goblin pointed ears in Stage 2 (or for Goblin/Slime)
    if (isStage2 && (kind == EnemyKind.slime || kind == EnemyKind.caster)) {
      final earPaint = Paint()..color = baseColor;
      final earLeft = Path()
        ..moveTo(center.dx - r + 2, center.dy - 2 + bob)
        ..lineTo(center.dx - r - 8, center.dy - 6 + bob)
        ..lineTo(center.dx - r + 2, center.dy + 4 + bob)
        ..close();
      final earRight = Path()
        ..moveTo(center.dx + r - 2, center.dy - 2 + bob)
        ..lineTo(center.dx + r + 8, center.dy - 6 + bob)
        ..lineTo(center.dx + r - 2, center.dy + 4 + bob)
        ..close();
      canvas.drawPath(earLeft, earPaint);
      canvas.drawPath(earRight, earPaint);
    }

    // Eyes look at the player
    final toPlayer = game.player.position - position;
    final look = toPlayer.length2 > 0 ? (toPlayer..normalize()) : Vector2(0, 1);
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

    // Boss crown & aura
    if (kind == EnemyKind.boss) {
      final isFinalBoss = game.waves.wave >= 10;
      final bossColor = isFinalBoss
          ? const Color(0xFF8B5CF6)
          : const Color(0xFFFF5722);
      final crownColor = isFinalBoss
          ? const Color(0xFF00E5FF)
          : const Color(0xFFE3B04B);

      final auraPaint = Paint()
        ..color = bossColor.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4;
      canvas.drawCircle(center.translate(0, bob), r + 6, auraPaint);

      final y = center.dy + bob - r - 10;
      for (var i = -1; i <= 1; i++) {
        final x = center.dx + i * r * 0.55;
        canvas.drawPath(
          Path()
            ..moveTo(x - 6, y + 10)
            ..lineTo(x, y - 10)
            ..lineTo(x + 6, y + 10)
            ..close(),
          Paint()..color = crownColor,
        );
      }
    }

    // Health bar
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
