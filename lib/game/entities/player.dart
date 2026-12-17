import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/palette.dart';
import '../combat/dodge_effect.dart';
import '../entities/enemy.dart';
import '../equipment/equipment.dart';
import '../progression/abilities.dart';
import '../rpg_game.dart';
import '../world/movement.dart';
import 'hero_bolt.dart';

/// The player character.
///
/// `position` is the center of the *feet* hitbox, which is what collides with
/// the world. The visual body is drawn above it, so walking "behind" a wall
/// top edge feels natural.
class Player extends PositionComponent
    with KeyboardHandler, HasGameReference<RpgGame> {
  Player({required Vector2 position})
    : super(
        position: position,
        size: Vector2(20, 16),
        anchor: Anchor.center,
        priority: 15,
      );

  static const double _maxStep = 4;
  static const double _invulnDuration = 0.6;

  final math.Random _rng = math.Random();
  final Vector2 _knockback = Vector2.zero();
  Offset _facing = const Offset(0, 1);
  Offset _aim = const Offset(0, 1);
  Set<LogicalKeyboardKey> _keys = const {};
  double _walkPhase = 0;
  bool _isWalking = false;
  double _attackCooldown = 0;
  double _slashTimer = 0;
  double _hurtFlash = 0;
  double _invuln = 0;

  // Ability timers/state.
  int _hitsSinceNova = 0;

  /// Active dodge (i-frames + dash) — Shift / K / the HUD button.
  final DodgeEffect _dodge = DodgeEffect();

  /// 0..1 dodge cooldown, exposed so the HUD can animate without rebuilding
  /// the whole overlay every frame.
  final ValueNotifier<double> dodgeCharge = ValueNotifier<double>(0);

  Rect get hitbox {
    final isAlex = game.run.selectedHero.id == 'alex';
    return Rect.fromCenter(
      center: Offset(position.x, position.y),
      width: isAlex ? 16 : size.x,
      height: isAlex ? 12 : size.y,
    );
  }

  bool get isInvulnerable => _invuln > 0 || _dodge.isInvulnerable;

  /// Last aim direction, read by weapon-class ultimate bursts.
  Vector2 get aimDirection => Vector2(_aim.dx, _aim.dy);

  /// Dodge cooldown state, read by the HUD button.
  bool get canDodge => _dodge.isReady;
  double get dodgeFraction => _dodge.cooldownFraction;

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keys = keysPressed;
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.space ||
          event.logicalKey == LogicalKeyboardKey.enter) {
        game.useUltimate();
      } else if (event.logicalKey == LogicalKeyboardKey.keyJ) {
        tryAttack();
      } else if (event.logicalKey == LogicalKeyboardKey.shiftLeft ||
          event.logicalKey == LogicalKeyboardKey.shiftRight ||
          event.logicalKey == LogicalKeyboardKey.keyK) {
        tryDodge();
      } else if (event.logicalKey == LogicalKeyboardKey.escape &&
          game.run.hasStarted &&
          !game.run.isPaused &&
          !game.run.isDrafting &&
          !game.run.gameOver &&
          !game.run.gameWon) {
        game.pauseRun();
      }
    }
    return false;
  }

  /// Dashes in the current input direction (or where the player faces) and
  /// grants i-frames. Returns false while on cooldown.
  bool tryDodge({Vector2? direction}) {
    if (!game.run.hasStarted ||
        game.run.gameOver ||
        game.run.gameWon ||
        game.run.isDrafting ||
        game.run.isPaused) {
      return false;
    }

    final input = direction ?? _readInput();
    final dir = input.length2 > 0.01 ? input : Vector2(_facing.dx, _facing.dy);

    _dodge.cooldown = game.run.dodgeCooldown;
    if (!_dodge.tryDodge(dir)) return false;
    dodgeCharge.value = _dodge.cooldownFraction;

    _slashTimer = 0;
    game.spawnShockwave(
      position,
      radius: 26,
      color: const Color(0x888AE9FF),
      lifetime: 0.25,
    );
    return true;
  }

  // --- Combat --------------------------------------------------------------

  /// The closest living enemy whose body is inside the swing radius.
  Enemy? nearestEnemyInReach({double pad = 0}) {
    final reach = game.run.attackRange + pad;
    Enemy? best;
    var bestDistance = double.infinity;
    for (final enemy in game.enemies) {
      if (!enemy.isAlive) continue;
      final distance = enemy.position.distanceTo(position);
      if (distance > reach + enemy.radius) continue;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = enemy;
      }
    }
    return best;
  }

  /// Swings the blade. Auto-aims at the closest enemy in reach, so the attack
  /// never whiffs through a crowd standing on top of the player.
  ///
  /// When [auto] is true the swing is skipped entirely if nothing is in range,
  /// so the idle animation doesn't loop for no reason.
  void tryAttack({bool auto = false}) {
    if (_attackCooldown > 0 || game.run.gameOver || game.run.isDrafting) {
      return;
    }

    final target = nearestEnemyInReach();
    if (target != null) {
      final to = target.position - position;
      if (to.length2 > 0.001) {
        _aim = Offset(to.x, to.y) / to.length;
      }
    } else if (auto) {
      return;
    } else {
      _aim = _facing;
    }

    _attackCooldown = game.run.attackInterval;
    _slashTimer = 0.16;
    _swing();
  }

  void _swing() {
    final weapon = game.run.weaponClass;
    final dir = Vector2(_aim.dx, _aim.dy);
    if (weapon.isRanged) {
      _fireProjectile(weapon, dir);
    } else {
      _swingMelee(weapon, dir);
    }
  }

  /// Rolls one attack's damage: variance, crit chance and crit damage.
  ({double damage, bool crit}) _rollDamage() {
    final run = game.run;
    final crit = _rng.nextDouble() < run.critChance;
    final variance = 0.9 + _rng.nextDouble() * 0.2;
    var damage = run.attackDamage * variance;
    if (crit) damage *= 1.6 + run.totalMods.critDamage;
    return (damage: damage, crit: crit);
  }

  void _swingMelee(WeaponClass weapon, Vector2 dir) {
    final run = game.run;
    final reach = run.attackRange;
    final cleave = run.has(AbilityKind.cleave);
    final arcDot = cleave ? -2.0 : weapon.arcDot;
    final hit = <Enemy>{};

    for (final enemy in List<Enemy>.of(game.enemies)) {
      if (!enemy.isAlive) continue;
      final toEnemy = enemy.position - position;
      final distance = toEnemy.length;
      if (distance > reach + enemy.radius) continue;
      if (distance > 0.001 && toEnemy.normalized().dot(dir) < arcDot) {
        continue;
      }

      final roll = _rollDamage();
      var damage = roll.damage;
      if (enemy.isSlowed) damage *= run.shatterBonus;

      final push = distance > 0.001 ? toEnemy / distance : dir;
      _hitEnemy(
        enemy,
        damage,
        knockback: push * (170 * weapon.knockbackMul),
        crit: roll.crit,
      );
      hit.add(enemy);
    }

    if (run.has(AbilityKind.chain) && hit.isNotEmpty) {
      _chainLightning(hit);
    }

    if (hit.isNotEmpty) {
      game.addShake(
        cleave
            ? 2.4
            : (weapon == WeaponClass.daggers ? 0.8 : 1.2),
        0.1,
      );
    }

    _checkNova();
  }

  /// Fires a staff bolt or bow arrow toward the aim direction.
  void _fireProjectile(WeaponClass weapon, Vector2 dir) {
    final roll = _rollDamage();
    final normalized = dir.length2 > 0.001 ? dir.normalized() : Vector2(0, 1);
    final isBow = weapon == WeaponClass.bow;
    game.world.add(
      HeroBolt(
        position: position + normalized * 14,
        direction: normalized,
        damage: roll.damage,
        crit: roll.crit,
        speed: weapon.projectileSpeed,
        pierce: weapon.pierce,
        visual: isBow ? HeroBoltVisual.arrow : HeroBoltVisual.bolt,
        color: weapon.color,
        knockback: 120 * weapon.knockbackMul,
      ),
    );
  }

  /// Entry point for ranged projectiles so their hits run the exact same
  /// on-hit effects (burn, chill, lifesteal, nova, chain) as melee swings.
  void applyWeaponHit(
    Enemy enemy,
    double damage, {
    required Vector2 knockback,
    bool crit = false,
  }) {
    if (!enemy.isAlive) return;
    final run = game.run;
    final finalDamage = enemy.isSlowed ? damage * run.shatterBonus : damage;
    _hitEnemy(enemy, finalDamage, knockback: knockback, crit: crit);
    if (run.has(AbilityKind.chain)) {
      _chainLightning(<Enemy>{enemy});
    }
    _checkNova();
  }

  /// Applies one instance of damage plus every on-hit effect the run owns.
  void _hitEnemy(
    Enemy enemy,
    double damage, {
    required Vector2 knockback,
    bool crit = false,
    bool countForNova = true,
  }) {
    final run = game.run;
    enemy.takeDamage(damage, knockback: knockback);
    game.spawnDamageText(enemy.position, damage, crit: crit);
    game.spawnHitSpark(
      enemy.position,
      crit ? const Color(0xFFFFD84D) : const Color(0xFFFFE9C2),
    );

    final lifesteal = damage * run.totalMods.lifestealPct;
    if (lifesteal > 0) run.heal(lifesteal);

    if (run.has(AbilityKind.burn)) {
      enemy.applyBurn(dps: run.burnDps, duration: run.burnDuration);
    }
    if (run.has(AbilityKind.chill)) {
      enemy.applySlow(factor: run.slowFactor, duration: run.slowDuration);
    }
    if (countForNova) _hitsSinceNova++;
  }

  void _checkNova() {
    final run = game.run;
    if (run.has(AbilityKind.nova) && _hitsSinceNova >= run.novaEvery) {
      _hitsSinceNova = 0;
      _releaseNova();
    }
  }

  /// Lightning jumps from the player through nearby enemies.
  void _chainLightning(Set<Enemy> alreadyHit) {
    final run = game.run;
    var from = position;
    final exclude = Set<Enemy>.of(alreadyHit);

    for (var jump = 0; jump < run.chainJumps; jump++) {
      final next = game.nearestEnemyTo(
        from,
        maxDistance: 190,
        exclude: exclude,
      );
      if (next == null) break;
      exclude.add(next);
      game.spawnLightning(from, next.position);
      _hitEnemy(
        next,
        run.attackDamage * run.chainDamageFactor,
        knockback: _awayFrom(next.position) * 60,
      );
      from = next.position;
    }
  }

  /// Every fifth hit the blade discharges a ring of force.
  void _releaseNova() {
    final run = game.run;
    const radius = 120.0;
    game.spawnShockwave(
      position,
      radius: radius,
      color: const Color(0xFFFF7A33),
      lifetime: 0.45,
    );
    game.addShake(4.5, 0.25);

    for (final enemy in List<Enemy>.of(game.enemies)) {
      if (!enemy.isAlive) continue;
      if (enemy.position.distanceTo(position) > radius + enemy.radius) {
        continue;
      }
      _hitEnemy(
        enemy,
        run.attackDamage * 1.1,
        knockback: _awayFrom(enemy.position) * 200,
        countForNova: false,
      );
    }
  }

  /// Unit vector pointing from the player towards [point].
  Vector2 _awayFrom(Vector2 point) {
    final to = point - position;
    return to.length2 > 0.001 ? to.normalized() : Vector2(_aim.dx, _aim.dy);
  }

  void onHurt(Vector2 from) {
    _invuln = _invulnDuration;
    _hurtFlash = 0.22;
    final away = position - from;
    if (away.length2 > 0.001) {
      _knockback.setFrom(away.normalized() * 150);
    }
  }

  /// Called when a new run starts.
  void restoreAfterRun() {
    _attackCooldown = 0;
    _slashTimer = 0;
    _hurtFlash = 0;
    _invuln = 0;
    _knockback.setZero();
    _keys = const {};
    _aim = _facing;
    _hitsSinceNova = 0;
    _dodge.reset();
  }

  // --- Movement ------------------------------------------------------------

  Vector2 _readInput() {
    var x = 0.0;
    var y = 0.0;

    if (_keys.any(_isLeft)) x -= 1;
    if (_keys.any(_isRight)) x += 1;
    if (_keys.any(_isUp)) y -= 1;
    if (_keys.any(_isDown)) y += 1;

    final stick = game.joystick.relativeDelta;
    if (stick.length2 > 0.01) {
      x = stick.x;
      y = stick.y;
    }

    final input = Vector2(x, y);
    if (input.length2 > 1) input.normalize();
    return input;
  }

  static bool _isLeft(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.keyA || k == LogicalKeyboardKey.arrowLeft;
  static bool _isRight(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.keyD || k == LogicalKeyboardKey.arrowRight;
  static bool _isUp(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.keyW || k == LogicalKeyboardKey.arrowUp;
  static bool _isDown(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.keyS || k == LogicalKeyboardKey.arrowDown;

  @override
  void update(double dt) {
    super.update(dt);

    if (_attackCooldown > 0) _attackCooldown -= dt;
    if (_slashTimer > 0) _slashTimer -= dt;
    if (_hurtFlash > 0) _hurtFlash -= dt;
    if (_invuln > 0) _invuln -= dt;
    if (_dodge.isReady) _dodge.cooldown = game.run.dodgeCooldown;
    _dodge.update(dt);
    if ((dodgeCharge.value - _dodge.cooldownFraction).abs() > 0.02) {
      dodgeCharge.value = _dodge.cooldownFraction;
    }

    if (!game.run.hasStarted ||
        game.run.gameOver ||
        game.run.gameWon ||
        game.run.isDrafting) {
      _isWalking = false;
      return;
    }

    final input = _readInput();
    _isWalking = input.length2 > 0.0001;

    if (_isWalking) {
      _facing = Offset(input.x, input.y) / input.length;
      _walkPhase += dt * 10;
    }

    final speed = game.run.moveSpeed;
    final step = input * (speed * dt);
    slideMove(position, Vector2(size.x / 2, size.y / 2), step, game.room);

    // Dodge dash is applied on top of normal movement so it can break contact
    // even while the stick is held in the opposite direction.
    if (_dodge.isDashing) {
      slideMove(
        position,
        Vector2(size.x / 2, size.y / 2),
        _dodge.velocity * dt,
        game.room,
        maxStep: _maxStep,
      );
    }

    if (_knockback.length2 > 1) {
      slideMove(
        position,
        Vector2(size.x / 2, size.y / 2),
        _knockback * dt,
        game.room,
        maxStep: _maxStep,
      );
      _knockback.scale(0.85);
    } else {
      _knockback.setZero();
    }

    // Arcade-style auto-attack: no button mashing required while surrounded.
    tryAttack(auto: true);
  }

  // --- Rendering -----------------------------------------------------------

  final _shadowPaint = Paint()..color = const Color(0x66000000);
  final _skinPaint = Paint()..color = Palette.skin;
  final _eyePaint = Paint()..color = Palette.outline;
  final _hurtPaint = Paint()..color = const Color(0x88FF4B4B);
  final _outlinePaint = Paint()
    ..color = Palette.outline
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  final _slashPaint = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3;

  @override
  void render(Canvas canvas) {
    final feet = Offset(size.x / 2, size.y / 2);
    final bob = _isWalking ? math.sin(_walkPhase * 1.3).abs() * -1.8 : 0.0;
    final step = _isWalking ? math.sin(_walkPhase) * 2.2 : 0.0;
    final bodyCenter = feet.translate(0, -12 + bob);

    final blink = isInvulnerable && (_invuln * 20).floor().isEven;

    if (_dodge.isDashing) {
      final dir = _dodge.direction;
      final trail = Paint()..color = const Color(0x668AE9FF);
      for (var i = 1; i <= 3; i++) {
        final back = feet - Offset(dir.x, dir.y) * (i * 7.0);
        canvas.drawRect(
          Rect.fromCenter(
            center: back.translate(0, -8),
            width: 14 - i * 3.0,
            height: 18 - i * 3.0,
          ),
          trail,
        );
      }
    }

    canvas.drawOval(
      Rect.fromCenter(center: feet.translate(0, 1.5), width: 20, height: 7),
      _shadowPaint,
    );

    if (!blink) {
      final hero = game.run.selectedHero;
      final isAlex = hero.id == 'alex';
      final isArthur = hero.id == 'arthur';
      final facingBack = _facing.dy < -0.25;
      final facingSide = !facingBack && _facing.dx.abs() > 0.55;
      final dirX = _facing.dx >= 0 ? 1.0 : -1.0;

      final tunicColor = _hurtFlash > 0 ? _hurtPaint.color : hero.color;
      final tunicDark = _hurtFlash > 0
          ? const Color(0xFFB71C1C)
          : hero.darkColor;
      final tunicPaint = Paint()..color = tunicColor;
      final tunicDarkPaint = Paint()..color = tunicDark;
      final bootPaint = Paint()..color = const Color(0xFF2B201A);
      final beltPaint = Paint()..color = const Color(0xFF4A3022);
      final bucklePaint = Paint()..color = const Color(0xFFE3B04B);

      // 1) Retro Boots (step left/right)
      canvas.drawRect(
        Rect.fromLTWH(feet.dx - 6, feet.dy - 4 + step * 0.6, 5, 5),
        bootPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(feet.dx + 1, feet.dy - 4 - step * 0.6, 5, 5),
        bootPaint,
      );

      // 2) Flowing Cape behind torso when facing front/side, or on top when facing back
      final capeRect = Rect.fromCenter(
        center: bodyCenter.translate(facingSide ? -dirX * 3 : 0, 2),
        width: isAlex ? 16 : 18,
        height: 17,
      );
      if (!facingBack) {
        canvas.drawRect(capeRect, tunicDarkPaint);
      }

      // 3) Weapon behind or beside body
      _drawHeroWeapon(
        canvas,
        bodyCenter,
        isAlex: isAlex,
        isArthur: isArthur,
        facingBack: facingBack,
        facingSide: facingSide,
        dirX: dirX,
        bob: bob,
      );

      // 4) Chunky 16-bit Torso + Shoulder Pads + Belt
      final torsoW = isAlex ? 14.0 : 16.0;
      final torsoRect = Rect.fromCenter(
        center: bodyCenter,
        width: torsoW,
        height: 15,
      );
      canvas.drawRect(torsoRect, tunicPaint);

      // Shoulder pauldrons
      final pauldronColor = isArthur
          ? const Color(0xFFE3B04B)
          : isAlex
          ? const Color(0xFFFF80AB)
          : const Color(0xFF5D89B8);
      final pauldronPaint = Paint()..color = pauldronColor;
      canvas.drawRect(
        Rect.fromLTWH(torsoRect.left - 2, torsoRect.top, 4, 5),
        pauldronPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(torsoRect.right - 2, torsoRect.top, 4, 5),
        pauldronPaint,
      );

      // Belt & gold buckle (visible from front/side)
      canvas.drawRect(
        Rect.fromLTWH(torsoRect.left, torsoRect.bottom - 5, torsoW, 3),
        beltPaint,
      );
      if (!facingBack) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(
              bodyCenter.dx + (facingSide ? dirX * 3 : 0),
              torsoRect.bottom - 3.5,
            ),
            width: 4,
            height: 3,
          ),
          bucklePaint,
        );
      } else {
        // Back view: cape covers the back of the torso
        canvas.drawRect(
          Rect.fromLTWH(torsoRect.left - 1, torsoRect.top + 2, torsoW + 2, 14),
          tunicDarkPaint,
        );
      }
      canvas.drawRect(torsoRect, _outlinePaint);

      // 5) Retro Pixel Head (4-directional: front, side, back — NO eyes on back!)
      final headCenter = feet.translate(facingSide ? dirX * 1.2 : 0, -25 + bob);
      final headRect = Rect.fromCenter(
        center: headCenter,
        width: 14,
        height: 13,
      );

      if (isArthur) {
        final helmetPaint = Paint()..color = const Color(0xFFE3B04B);
        final helmetDark = Paint()..color = const Color(0xFF8B680D);
        final plumePaint = Paint()..color = const Color(0xFFC43A3A);
        // Plume on top
        canvas.drawRect(
          Rect.fromCenter(
            center: headCenter.translate(facingSide ? -dirX * 2 : 0, -8.5),
            width: 5,
            height: 4,
          ),
          plumePaint,
        );
        canvas.drawRect(headRect, helmetPaint);
        canvas.drawRect(headRect, _outlinePaint);

        if (facingBack) {
          // Back plate detail (no visor/eyes)
          canvas.drawRect(
            Rect.fromLTWH(headRect.left + 2, headRect.top + 3, 10, 8),
            helmetDark,
          );
        } else {
          // Visor slit
          final visorLeft = facingSide
              ? (dirX > 0 ? headCenter.dx : headRect.left + 1)
              : headRect.left + 2;
          final visorW = facingSide ? 6.0 : 10.0;
          canvas.drawRect(
            Rect.fromLTWH(visorLeft, headCenter.dy - 1, visorW, 3),
            helmetDark,
          );
          // Glinting eye pixels inside visor
          if (facingSide) {
            canvas.drawRect(
              Rect.fromLTWH(
                headCenter.dx + dirX * 3.2 - 1,
                headCenter.dy - 0.5,
                2,
                2,
              ),
              Paint()..color = const Color(0xFFFFF2B0),
            );
          } else {
            canvas.drawRect(
              Rect.fromLTWH(headCenter.dx - 3.5, headCenter.dy - 0.5, 2, 2),
              Paint()..color = const Color(0xFFFFF2B0),
            );
            canvas.drawRect(
              Rect.fromLTWH(headCenter.dx + 1.5, headCenter.dy - 0.5, 2, 2),
              Paint()..color = const Color(0xFFFFF2B0),
            );
          }
        }
      } else if (isAlex) {
        final hairPaint = Paint()..color = const Color(0xFFD81B60);
        final hairDark = Paint()..color = const Color(0xFF880E4F);
        final hatPaint = Paint()..color = const Color(0xFF6A1B4D);
        final hatBand = Paint()..color = const Color(0xFFE3B04B);

        if (facingBack) {
          // Full back of hair + wizard hat (no eyes!)
          canvas.drawRect(
            Rect.fromLTWH(headRect.left - 1, headRect.top, 16, 16),
            hairPaint,
          );
          canvas.drawRect(
            Rect.fromLTWH(headRect.left + 1, headRect.top + 3, 12, 11),
            hairDark,
          );
        } else {
          // Flowing hair behind face
          canvas.drawRect(
            Rect.fromLTWH(headRect.left - 1, headRect.top + 1, 16, 14),
            hairPaint,
          );
          // Face skin block
          canvas.drawRect(
            Rect.fromLTWH(
              headRect.left + (facingSide && dirX > 0 ? 3 : 1),
              headRect.top + 2,
              facingSide ? 10 : 12,
              10,
            ),
            _skinPaint,
          );
          // Bangs
          canvas.drawRect(
            Rect.fromLTWH(headRect.left + 1, headRect.top, 12, 3.5),
            hairPaint,
          );
          // Crisp pixel eyes (ONLY when facing front or side)
          if (facingSide) {
            final ex = headCenter.dx + dirX * 3.5;
            canvas.drawRect(
              Rect.fromLTWH(ex - 1, headCenter.dy - 1, 2, 3),
              _eyePaint,
            );
          } else {
            canvas.drawRect(
              Rect.fromLTWH(headCenter.dx - 3.5, headCenter.dy - 1, 2, 3),
              _eyePaint,
            );
            canvas.drawRect(
              Rect.fromLTWH(headCenter.dx + 1.5, headCenter.dy - 1, 2, 3),
              _eyePaint,
            );
          }
        }

        // Pointed pixel wizard hat on top
        canvas.drawRect(
          Rect.fromCenter(
            center: headCenter.translate(0, -6),
            width: 18,
            height: 3,
          ),
          hatPaint,
        );
        canvas.drawRect(
          Rect.fromCenter(
            center: headCenter.translate(0, -8.5),
            width: 11,
            height: 3,
          ),
          hatBand,
        );
        final hatPath = Path()
          ..moveTo(headCenter.dx - 6, headCenter.dy - 9.5)
          ..lineTo(
            headCenter.dx + (facingSide ? -dirX * 2 : 0),
            headCenter.dy - 17,
          )
          ..lineTo(headCenter.dx + 6, headCenter.dy - 9.5)
          ..close();
        canvas.drawPath(hatPath, hatPaint);
      } else {
        // Steve: Retro 16-bit warrior with chunky brown hair
        final hairPaint = Paint()..color = const Color(0xFF4A3123);
        final hairHighlight = Paint()..color = const Color(0xFF6B4834);

        if (facingBack) {
          // Back of head covered completely in brown pixel hair (NO eyes!)
          canvas.drawRect(headRect, hairPaint);
          canvas.drawRect(
            Rect.fromLTWH(headRect.left + 2, headRect.top + 2, 10, 4),
            hairHighlight,
          );
          canvas.drawRect(headRect, _outlinePaint);
        } else {
          canvas.drawRect(headRect, _skinPaint);
          // Top hair + bangs
          canvas.drawRect(
            Rect.fromLTWH(headRect.left, headRect.top, 14, 4.5),
            hairPaint,
          );
          canvas.drawRect(
            Rect.fromLTWH(headRect.left + 2, headRect.top + 1, 8, 2),
            hairHighlight,
          );
          if (facingSide) {
            // Back-of-head hair strip
            final hairSideX = dirX > 0 ? headRect.left : headRect.right - 4;
            canvas.drawRect(
              Rect.fromLTWH(hairSideX, headRect.top + 4, 4, 8),
              hairPaint,
            );
            final ex = headCenter.dx + dirX * 3.5;
            canvas.drawRect(
              Rect.fromLTWH(ex - 1, headCenter.dy - 0.5, 2.2, 3),
              _eyePaint,
            );
          } else {
            // Sideburns
            canvas.drawRect(
              Rect.fromLTWH(headRect.left, headRect.top + 4, 2, 3),
              hairPaint,
            );
            canvas.drawRect(
              Rect.fromLTWH(headRect.right - 2, headRect.top + 4, 2, 3),
              hairPaint,
            );
            // Two retro pixel eyes
            canvas.drawRect(
              Rect.fromLTWH(headCenter.dx - 3.6, headCenter.dy - 0.5, 2.2, 3),
              _eyePaint,
            );
            canvas.drawRect(
              Rect.fromLTWH(headCenter.dx + 1.4, headCenter.dy - 0.5, 2.2, 3),
              _eyePaint,
            );
          }
          canvas.drawRect(headRect, _outlinePaint);
        }
      }
    }

    // Swing arc (a full ring when the cleave card is owned). Ranged weapons
    // show a small cast ring instead of a melee arc.
    if (_slashTimer > 0) {
      final t = 1 - _slashTimer / 0.16;
      final run = game.run;
      final weapon = run.weaponClass;
      if (weapon.isRanged) {
        _slashPaint.color = weapon.color.withValues(alpha: (1 - t) * 0.85);
        _slashPaint.strokeWidth = 2 + (1 - t) * 2.5;
        canvas.drawCircle(bodyCenter, 9 + t * 12, _slashPaint);
      } else {
        final reach = run.attackRange.clamp(30.0, 120.0).toDouble();
        _slashPaint.color = Color.fromRGBO(255, 255, 255, (1 - t) * 0.9);
        _slashPaint.strokeWidth = 3 + (1 - t) * 3;
        if (run.has(AbilityKind.cleave)) {
          canvas.drawCircle(bodyCenter, reach * 0.92, _slashPaint);
        } else {
          final angle = math.atan2(_aim.dy, _aim.dx);
          final sweep = weapon == WeaponClass.spear
              ? 0.5
              : weapon == WeaponClass.daggers
              ? 2.4
              : 1.5;
          canvas.drawArc(
            Rect.fromCircle(center: bodyCenter, radius: reach * 0.92),
            angle - sweep / 2 + t * 0.35,
            sweep,
            false,
            _slashPaint,
          );
        }
      }
    }
  }

  void _drawHeroWeapon(
    Canvas canvas,
    Offset bodyCenter, {
    required bool isAlex,
    required bool isArthur,
    required bool facingBack,
    required bool facingSide,
    required double dirX,
    required double bob,
  }) {
    final side = facingSide ? dirX : 1.0;
    final hand = bodyCenter.translate(side * 10, 1 + bob * 0.4);

    if (isAlex) {
      // Wooden magic staff with glowing ember crystal
      canvas.drawRect(
        Rect.fromLTWH(hand.dx - 1, hand.dy - 12, 2.5, 18),
        Paint()..color = const Color(0xFF5D4037),
      );
      canvas.drawRect(
        Rect.fromCenter(center: hand.translate(0.2, -13), width: 5, height: 5),
        Paint()..color = const Color(0xFFFF7A33),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: hand.translate(0.2, -13),
          width: 2.5,
          height: 2.5,
        ),
        Paint()..color = const Color(0xFFFFF2B0),
      );
    } else if (isArthur) {
      // Golden broadsword + small royal shield on opposite arm
      canvas.drawRect(
        Rect.fromLTWH(hand.dx - 1, hand.dy - 12, 3, 13),
        Paint()..color = const Color(0xFFDDE6F5),
      );
      canvas.drawRect(
        Rect.fromLTWH(hand.dx - 3, hand.dy - 1, 7, 2.5),
        Paint()..color = const Color(0xFFE3B04B),
      );
      if (!facingSide) {
        final shieldCenter = bodyCenter.translate(-side * 10, 2);
        canvas.drawRect(
          Rect.fromCenter(center: shieldCenter, width: 7, height: 10),
          Paint()..color = const Color(0xFFE3B04B),
        );
        canvas.drawRect(
          Rect.fromCenter(center: shieldCenter, width: 4, height: 6),
          Paint()..color = const Color(0xFF2F5D8C),
        );
      }
    } else {
      // Steve: Retro iron broadsword with golden guard
      canvas.drawRect(
        Rect.fromLTWH(hand.dx - 1.2, hand.dy - 13, 2.6, 13),
        Paint()..color = const Color(0xFFC9D4E6),
      );
      canvas.drawRect(
        Rect.fromLTWH(hand.dx - 3, hand.dy - 1, 6, 2.2),
        Paint()..color = const Color(0xFFE3B04B),
      );
      canvas.drawRect(
        Rect.fromLTWH(hand.dx - 1, hand.dy + 1, 2, 3),
        Paint()..color = const Color(0xFF5A3A1E),
      );
    }
  }
}
