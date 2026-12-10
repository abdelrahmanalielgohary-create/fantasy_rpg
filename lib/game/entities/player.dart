import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/services.dart';

import '../../core/palette.dart';
import '../entities/enemy.dart';
import '../rpg_game.dart';
import '../world/movement.dart';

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

  Rect get hitbox => Rect.fromCenter(
        center: Offset(position.x, position.y),
        width: size.x,
        height: size.y,
      );

  bool get isInvulnerable => _invuln > 0;

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keys = keysPressed;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.space ||
            event.logicalKey == LogicalKeyboardKey.keyJ)) {
      tryAttack();
    }
    return false;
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
    final run = game.run;
    final dir = Vector2(_aim.dx, _aim.dy);
    final reach = run.attackRange;

    for (final enemy in List<Enemy>.of(game.enemies)) {
      if (!enemy.isAlive) continue;
      final toEnemy = enemy.position - position;
      final distance = toEnemy.length;
      if (distance > reach + enemy.radius) continue;
      if (distance > 0.001 && toEnemy.normalized().dot(dir) < 0.1) continue;

      final crit = _rng.nextDouble() < run.critChance;
      final variance = 0.9 + _rng.nextDouble() * 0.2;
      var damage = run.attackDamage * variance;
      if (crit) damage *= 1.6 + run.mods.critDamage;

      final push = distance > 0.001 ? toEnemy / distance : dir;
      enemy.takeDamage(damage, knockback: push * 170);

      final lifesteal = damage * run.mods.lifestealPct;
      if (lifesteal > 0) run.heal(lifesteal);
    }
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

    if (game.run.gameOver || game.run.isDrafting) {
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
  final _cloakPaint = Paint()..color = Palette.cloak;
  final _cloakDarkPaint = Paint()..color = Palette.cloakDark;
  final _skinPaint = Paint()..color = Palette.skin;
  final _hairPaint = Paint()..color = Palette.hair;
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
    final bob = _isWalking ? math.sin(_walkPhase) * 1.2 : 0.0;
    final bodyCenter = feet.translate(0, -12 + bob);

    // Blink while invulnerable.
    final blink = _invuln > 0 && (_invuln * 20).floor().isEven;

    canvas.drawOval(
      Rect.fromCenter(center: feet.translate(0, 1), width: 21, height: 8),
      _shadowPaint,
    );

    if (!blink) {
      final torso = Rect.fromCenter(center: bodyCenter, width: 20, height: 23);
      final rr = RRect.fromRectAndRadius(torso, const Radius.circular(8));
      canvas.drawRRect(rr, _hurtFlash > 0 ? _hurtPaint : _cloakPaint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: bodyCenter.translate(0, 3),
            width: 20,
            height: 14,
          ),
          const Radius.circular(7),
        ),
        _cloakDarkPaint,
      );
      canvas.drawRRect(rr, _outlinePaint);

      final headCenter = feet.translate(_facing.dx * 1.6, -27 + bob);
      final headRect = Rect.fromCircle(center: headCenter, radius: 6.6);
      canvas.drawCircle(headCenter, 6.6, _skinPaint);
      canvas.drawArc(headRect, math.pi * 0.95, math.pi * 1.1, true, _hairPaint);
      canvas.drawCircle(headCenter, 6.6, _outlinePaint);

      final eyeBase = headCenter + _facing * 3.4;
      final perp = Offset(-_facing.dy, _facing.dx);
      canvas.drawCircle(eyeBase + perp * 2.1, 1.15, _eyePaint);
      canvas.drawCircle(eyeBase - perp * 2.1, 1.15, _eyePaint);
    }

    // Swing arc.
    if (_slashTimer > 0) {
      final t = 1 - _slashTimer / 0.16;
      final angle = math.atan2(_aim.dy, _aim.dx);
      final reach = game.run.attackRange;
      _slashPaint.color = Color.fromRGBO(255, 255, 255, (1 - t) * 0.9);
      _slashPaint.strokeWidth = 3 + (1 - t) * 3;
      canvas.drawArc(
        Rect.fromCircle(center: bodyCenter, radius: reach * 0.92),
        angle - 1.15 + t * 0.35,
        1.5,
        false,
        _slashPaint,
      );
    }
  }
}
