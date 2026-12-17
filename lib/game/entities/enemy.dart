import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import '../world/arena.dart';
import '../world/movement.dart';
import 'fireball.dart';

enum EnemyKind { slime, wisp, brute, caster, archer, bomber, boss }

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
  EnemyKind.caster: EnemyBlueprint(
    hp: 32,
    damage: 6,
    speed: 42,
    radius: 12,
    color: Color(0xFFFF5722),
  ),
  EnemyKind.archer: EnemyBlueprint(
    hp: 28,
    damage: 5,
    speed: 54,
    radius: 12,
    color: Color(0xFF9C7BE8),
  ),
  EnemyKind.bomber: EnemyBlueprint(
    hp: 22,
    damage: 9,
    speed: 68,
    radius: 12,
    color: Color(0xFFE3534B),
  ),
  EnemyKind.boss: EnemyBlueprint(
    hp: 260,
    damage: 16,
    speed: 30,
    radius: 28,
    color: Color(0xFFA45BD6),
  ),
};

/// One enemy on the arena.
///
/// Every [EnemyKind] has its own movement/attack pattern:
/// * `slime`  — steady chaser, melee contact damage.
/// * `wisp`   — fast chaser that weaves side to side.
/// * `brute`  — tank; winds up and charges in a straight line.
/// * `caster` — keeps its distance and lobs fireballs.
/// * `archer` — kites at mid range and shoots arrows.
/// * `bomber` — rushes in, lights a fuse and explodes in an area.
/// * `boss`   — phases, bullet hell (see `BossBulletHell`), telegraphed slam
///              and a charge.
class Enemy extends PositionComponent with HasGameReference<RpgGame> {
  Enemy({
    required this.kind,
    required Vector2 position,
    required this.hpMul,
    required this.damageMul,
    this.speedMul = 1,
    this.isElite = false,
  }) : blueprint = enemyBlueprints[kind]!,
       super(
         position: position,
         size: Vector2.all(enemyBlueprints[kind]!.radius * 2),
         anchor: Anchor.center,
         priority: 10,
       ) {
    final eliteHp = isElite ? 1.35 : 1.0;
    final eliteDamage = isElite ? 1.2 : 1.0;
    maxHp = blueprint.hp * hpMul * eliteHp;
    hp = maxHp;
    touchDamage = blueprint.damage * damageMul * eliteDamage;
  }

  final EnemyKind kind;
  final EnemyBlueprint blueprint;
  final double hpMul;
  final double damageMul;

  /// Wave speed scaling (1.0 = base speed).
  final double speedMul;

  /// Elites are tougher, hit harder and are drawn with a golden ring.
  final bool isElite;

  late double maxHp;
  late double hp;
  late double touchDamage;

  double get radius => blueprint.radius;

  static const double explosionRadius = 78;

  final Vector2 _knockback = Vector2.zero();
  double _hitFlash = 0;
  double _touchCooldown = 0;
  double _wobble = 0;
  bool _dead = false;
  double _shootTimer = 0;

  // Movement / attack state. The weave side is derived from the spawn point so
  // navigation is reproducible instead of depending on wall-clock randomness.
  late final int _side =
      math.Random((position.x * 7 + position.y * 13).toInt()).nextBool()
      ? 1
      : -1;
  double _chargeCooldown = 1.4;
  double _chargeWindup = 0;
  double _chargeTime = 0;
  final Vector2 _chargeDir = Vector2.zero();
  double _fuse = 0;
  double _slamTimer = 0;
  double _slamWindup = 0;
  double _slamRadius = 0;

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

  double get _speedScale =>
      (_slowTimer > 0 ? _slowFactor : 1) *
      speedMul *
      (isElite ? 1.08 : 1.0);

  bool get isSlowed => _slowTimer > 0;
  bool get isBurning => _burnTimer > 0;

  /// True while a bomber's fuse is lit.
  bool get isFusing => _fuse > 0;

  /// True while a brute/boss is telegraphing an attack.
  bool get isWindingUp => _chargeWindup > 0 || _slamWindup > 0;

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
    final dir = distance > 0.001 ? toPlayer / distance : Vector2(0, 1);

    switch (kind) {
      case EnemyKind.slime:
        _updateSlime(dt, dir, distance);
      case EnemyKind.wisp:
        _updateWisp(dt, dir, distance);
      case EnemyKind.brute:
        _updateBrute(dt, dir, distance);
      case EnemyKind.caster:
        _updateCaster(dt, dir, distance);
      case EnemyKind.archer:
        _updateArcher(dt, dir, distance);
      case EnemyKind.bomber:
        _updateBomber(dt, dir, distance);
      case EnemyKind.boss:
        _updateBoss(dt, dir, distance);
    }
    if (_dead) return;

    if (_knockback.length2 > 1) {
      slideMove(position, collisionHalfSize, _knockback * dt, game.room);
      _knockback.scale(0.82);
    } else {
      _knockback.setZero();
    }

    _separate(dt);
    _watchProgress(dt, distance, _stopDistance);
  }

  double get _stopDistance => switch (kind) {
    EnemyKind.caster => 120.0,
    EnemyKind.archer => 150.0,
    EnemyKind.bomber => 40.0,
    _ => radius + 15,
  };

  // --- Per-kind behaviour --------------------------------------------------

  void _updateSlime(double dt, Vector2 dir, double distance) {
    final stop = radius + 15;
    if (distance > stop) _chase(dt, dir);
    _touch(touchDamage, distance, stop + 6);
  }

  void _updateWisp(double dt, Vector2 dir, double distance) {
    final stop = radius + 14;
    if (distance > stop) {
      final strafe = math.sin(_wobble * 1.7) * 0.9;
      _chase(dt, dir, strafe: strafe);
    }
    _touch(touchDamage, distance, stop + 6);
  }

  void _updateBrute(double dt, Vector2 dir, double distance) {
    if (_chargeWindup > 0) {
      _chargeWindup -= dt;
      if (_chargeWindup <= 0) {
        _chargeTime = 0.4;
        _chargeDir.setFrom(dir);
      }
      return;
    }
    if (_chargeTime > 0) {
      _chargeTime -= dt;
      final speed = blueprint.speed * _speedScale * 3.6;
      _step(dt, _chargeDir * (speed * dt));
      _touch(touchDamage * 1.5, distance, radius + 16);
      if (_chargeTime <= 0) _chargeCooldown = 3.0;
      return;
    }
    _chargeCooldown -= dt;
    final stop = radius + 15;
    final canSee = game.room.hasLineOfSight(
      position,
      game.player.position,
      halfWidth: collisionHalfSize.x,
      halfHeight: collisionHalfSize.y,
    );
    if (_chargeCooldown <= 0 &&
        distance < 230 &&
        distance > 50 &&
        canSee) {
      _chargeWindup = 0.55;
      game.spawnShockwave(
        position,
        radius: 26,
        color: const Color(0x55FFB74D),
        lifetime: 0.55,
      );
      return;
    }
    if (distance > stop) _chase(dt, dir);
    _touch(touchDamage, distance, stop + 6);
  }

  void _updateCaster(double dt, Vector2 dir, double distance) {
    if (distance < 95) {
      _retreat(dt, dir, 1.0);
    } else if (distance > 155) {
      _chase(dt, dir);
    } else {
      _orbit(dt, dir, 0.5);
    }
    _shootTimer += dt;
    if (_shootTimer >= 2.2) {
      if (distance < 340 &&
          game.room.hasLineOfSight(
            position,
            game.player.position,
            halfWidth: 4,
            halfHeight: 4,
          )) {
        _shootTimer = 0;
        game.world.add(
          Fireball(
            position: position.clone(),
            direction: dir.clone(),
            damage: touchDamage,
            speed: 175,
          ),
        );
      } else {
        _shootTimer = 1.5;
      }
    }
  }

  void _updateArcher(double dt, Vector2 dir, double distance) {
    if (distance < 125) {
      _retreat(dt, dir, 1.15);
    } else if (distance > 215) {
      _chase(dt, dir, speedScale: 1.05);
    } else {
      _orbit(dt, dir, 0.55);
    }
    _shootTimer += dt;
    if (_shootTimer >= 1.9) {
      if (distance < 360 &&
          game.room.hasLineOfSight(
            position,
            game.player.position,
            halfWidth: 4,
            halfHeight: 4,
          )) {
        _shootTimer = 0;
        game.world.add(
          Fireball(
            position: position.clone(),
            direction: dir.clone(),
            damage: touchDamage,
            speed: 255,
            visual: ProjectileVisual.arrow,
          ),
        );
      } else {
        _shootTimer = 1.3;
      }
    }
  }

  void _updateBomber(double dt, Vector2 dir, double distance) {
    if (_fuse > 0) {
      _fuse -= dt;
      if (_fuse <= 0) _explode();
      return;
    }
    if (distance <= 44) {
      _fuse = 0.75;
      game.spawnShockwave(
        position,
        radius: explosionRadius,
        color: const Color(0x44E3534B),
        lifetime: 0.75,
      );
      return;
    }
    _chase(dt, dir, speedScale: 1.05);
  }

  void _explode() {
    if (_dead) return;
    game.spawnShockwave(
      position,
      radius: explosionRadius,
      color: const Color(0xFFE3534B),
      lifetime: 0.4,
    );
    game.addShake(4.5, 0.25);
    if (position.distanceTo(game.player.position) <= explosionRadius) {
      game.onPlayerHit(touchDamage * 1.6, from: position);
    }
    takeDamage(maxHp * 2 + 1, flash: false);
  }

  void _updateBoss(double dt, Vector2 dir, double distance) {
    final isFinal = game.waves.wave >= 10;
    final slamRadius = isFinal ? 150.0 : 112.0;

    if (_slamWindup > 0) {
      _slamWindup -= dt;
      if (distance > radius + 15) _chase(dt, dir, speedScale: 0.35);
      if (_slamWindup <= 0) {
        game.spawnShockwave(
          position,
          radius: _slamRadius,
          color: isFinal
              ? const Color(0xFF00E5FF)
              : const Color(0xFFFF7A33),
          lifetime: 0.5,
        );
        game.addShake(isFinal ? 6 : 3.5, 0.3);
        if (position.distanceTo(game.player.position) <= _slamRadius + 6) {
          game.onPlayerHit(
            touchDamage * (isFinal ? 1.6 : 1.3),
            from: position,
          );
        }
      }
    } else {
      _slamTimer += dt;
      if (_slamTimer >= 2.6) {
        _slamTimer = 0;
        _slamWindup = 0.55;
        _slamRadius = slamRadius;
        // Telegraph: a faint ring shows the exact danger zone.
        game.spawnShockwave(
          position,
          radius: slamRadius,
          color: const Color(0x33FFD84D),
          lifetime: 0.55,
        );
      } else if (distance > radius + 15) {
        _chase(dt, dir, speedScale: _bossSpeedScale);
      }
    }
    _touch(touchDamage, distance, radius + 21);
  }

  double get _bossSpeedScale {
    final frac = hpFraction;
    if (frac <= 0.33) return 1.35;
    if (frac <= 0.66) return 1.18;
    return 1.0;
  }

  // --- Movement helpers ----------------------------------------------------

  void _step(double dt, Vector2 delta) {
    slideMove(position, collisionHalfSize, delta, game.room);
  }

  void _touch(double damage, double distance, double reach) {
    if (_touchCooldown > 0 || distance > reach) return;
    _touchCooldown = 0.9;
    game.onPlayerHit(damage, from: position);
  }

  /// Chases the player in a straight line when there is line of sight,
  /// otherwise follows a real path around walls. [strafe] weaves sideways.
  void _chase(
    double dt,
    Vector2 dir, {
    double speedScale = 1,
    double strafe = 0,
  }) {
    final speed = blueprint.speed * _speedScale * speedScale;
    final half = collisionHalfSize;
    if (game.room.hasLineOfSight(
      position,
      game.player.position,
      halfWidth: half.x,
      halfHeight: half.y,
    )) {
      _hasPath = false;
      var move = dir;
      if (strafe != 0) {
        move = Vector2(dir.x - dir.y * strafe, dir.y + dir.x * strafe);
        if (move.length2 > 0.0001) move.normalize();
      }
      _step(dt, move * (speed * dt));
      return;
    }
    _followPath(dt, speed, dir);
  }

  void _followPath(double dt, double speed, Vector2 fallbackDir) {
    final room = game.room;
    final half = collisionHalfSize;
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
      _step(dt, fallbackDir * (speed * dt));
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
      _step(dt, remaining.normalized() * (speed * dt));
    }
  }

  /// Backs away from the player; slides sideways if a wall is behind.
  void _retreat(double dt, Vector2 dir, double speedScale) {
    final speed = blueprint.speed * _speedScale * speedScale;
    final half = collisionHalfSize;
    final probe = Rect.fromCenter(
      center: Offset(
        position.x - dir.x * 12,
        position.y - dir.y * 12,
      ),
      width: half.x * 2,
      height: half.y * 2,
    );
    if (game.room.collides(probe)) {
      final side = Vector2(-dir.y, dir.x) * _side.toDouble();
      _step(dt, side * (speed * dt));
    } else {
      _step(dt, -dir * (speed * dt));
    }
  }

  /// Circles the player at the current distance.
  void _orbit(double dt, Vector2 dir, double speedScale) {
    final speed = blueprint.speed * _speedScale * speedScale;
    final side = Vector2(-dir.y, dir.x) * _side.toDouble();
    _step(dt, side * (speed * dt));
  }

  /// Lightweight crowd separation so mobs spread around the player instead of
  /// stacking on one pixel. Capped above 90 enemies to protect frame time.
  void _separate(double dt) {
    final others = game.enemies;
    if (others.length < 2 || others.length > 90) return;
    var pushX = 0.0;
    var pushY = 0.0;
    for (final other in others) {
      if (identical(other, this) || !other.isAlive) continue;
      final dx = position.x - other.position.x;
      final dy = position.y - other.position.y;
      final min = radius + other.radius;
      final d2 = dx * dx + dy * dy;
      if (d2 >= min * min || d2 < 0.0001) continue;
      final d = math.sqrt(d2);
      final overlap = (min - d) / min;
      pushX += dx / d * overlap;
      pushY += dy / d * overlap;
    }
    if (pushX == 0 && pushY == 0) return;
    final scale = kind == EnemyKind.boss ? 0.15 : 1.0;
    final push = Vector2(pushX, pushY) * (60 * dt * scale);
    _step(dt, push);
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
    if (closing && _travel < 14 && kind != EnemyKind.bomber) {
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
  final _ringPaint = Paint()..style = PaintingStyle.stroke;

  @override
  void render(Canvas canvas) {
    final center = Offset(size.x / 2, size.y / 2);
    final r = radius;
    final bob = math.sin(_wobble) * (r * 0.08);
    final isStage2 = game.run.currentStage.arena.biome == Biome.forest;

    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(0, r * 0.75),
        width: r * 2,
        height: r * 0.7,
      ),
      _shadowPaint,
    );

    // Fuse / wind-up telegraphs are drawn under the body.
    if (kind == EnemyKind.bomber && _fuse > 0) {
      final t = (1 - _fuse / 0.75).clamp(0.0, 1.0);
      _ringPaint
        ..color = const Color(0xFFE3534B).withValues(alpha: 0.85)
        ..strokeWidth = 2.5;
      canvas.drawCircle(center, explosionRadius * t, _ringPaint);
    }
    if (isWindingUp) {
      final pulse = 0.5 + 0.5 * math.sin(_wobble * 6);
      _ringPaint
        ..color = const Color(0xFFFFB74D).withValues(alpha: 0.4 + pulse * 0.5)
        ..strokeWidth = 2;
      canvas.drawCircle(center.translate(0, bob), r + 7 + pulse * 3, _ringPaint);
    }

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
      if (kind == EnemyKind.archer) {
        baseColor = const Color(0xFF5E8C3A);
      }
      if (kind == EnemyKind.bomber) {
        baseColor = const Color(0xFFB7472A);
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
    } else if (kind == EnemyKind.archer) {
      // Hooded diamond shape so archers read differently from casters.
      final path = Path()
        ..moveTo(center.dx, center.dy - r + bob)
        ..lineTo(center.dx + r * 0.9, center.dy + bob)
        ..lineTo(center.dx, center.dy + r + bob)
        ..lineTo(center.dx - r * 0.9, center.dy + bob)
        ..close();
      canvas.drawPath(path, bodyPaint);
      canvas.drawPath(path, _outlinePaint);
    } else {
      canvas.drawCircle(center.translate(0, bob), r, bodyPaint);
      canvas.drawCircle(center.translate(0, bob), r, _outlinePaint);
    }

    // Bomber fuse: pulsing core.
    if (kind == EnemyKind.bomber) {
      final lit = _fuse > 0;
      final blink = lit && (_wobble * 14).floor().isEven;
      canvas.drawCircle(
        center.translate(0, bob),
        r * 0.42,
        Paint()
          ..color = blink ? const Color(0xFFFFF2B0) : const Color(0xFF7A1F1F),
      );
      // Little lit fuse on top.
      canvas.drawRect(
        Rect.fromCenter(
          center: center.translate(0, -r + bob),
          width: 3,
          height: 6,
        ),
        Paint()..color = const Color(0xFF4A3022),
      );
      if (lit) {
        canvas.drawCircle(
          center.translate(0, -r - 3 + bob),
          2.4,
          Paint()..color = const Color(0xFFFFD84D),
        );
      }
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

    // Elite ring.
    if (isElite) {
      _ringPaint
        ..color = const Color(0xFFE3B04B)
        ..strokeWidth = 1.8;
      canvas.drawCircle(center.translate(0, bob), r + 3, _ringPaint);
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
