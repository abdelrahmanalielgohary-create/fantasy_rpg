import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/services.dart';

import '../../core/palette.dart';
import '../rpg_game.dart';
import '../world/room.dart';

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
        );

  static const double walkSpeed = 155;

  /// Max movement per collision sub-step. Keeps fast movement from
  /// tunneling through a 32px wall even at low frame rates.
  static const double _maxStep = 4;

  final Vector2 _velocity = Vector2.zero();
  Offset _facing = const Offset(0, 1);
  Set<LogicalKeyboardKey> _keys = const {};
  double _walkPhase = 0;
  bool _isWalking = false;

  Rect get hitbox => Rect.fromCenter(
        center: Offset(position.x, position.y),
        width: size.x,
        height: size.y,
      );

  @override
  bool onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keys = keysPressed;
    // Returning false lets other handlers (pause menu, etc.) see the event.
    return false;
  }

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

    final input = _readInput();
    _isWalking = input.length2 > 0.0001;

    if (_isWalking) {
      _facing = Offset(input.x, input.y) / input.length;
      _velocity.setValues(
        input.x * walkSpeed * dt,
        input.y * walkSpeed * dt,
      );
      _walkPhase += dt * 10;
    } else {
      _velocity.setZero();
    }

    _moveWithCollision(_velocity);
  }

  void _moveWithCollision(Vector2 delta) {
    final room = game.room;
    // Axis-separated movement so the player slides along walls instead of
    // getting stuck on corners.
    _moveAxis(delta.x, 0, room);
    _moveAxis(0, delta.y, room);
  }

  void _moveAxis(double dx, double dy, Room room) {
    final total = math.sqrt(dx * dx + dy * dy);
    if (total == 0) return;

    final ux = dx / total;
    final uy = dy / total;
    var remaining = total;

    while (remaining > 0) {
      final step = math.min(_maxStep, remaining);
      final next = hitbox.shift(Offset(ux * step, uy * step));
      if (room.collides(next)) break;
      position.x += ux * step;
      position.y += uy * step;
      remaining -= step;
    }
  }

  // --- Rendering -----------------------------------------------------------

  final _shadowPaint = Paint()..color = const Color(0x66000000);
  final _cloakPaint = Paint()..color = Palette.cloak;
  final _cloakDarkPaint = Paint()..color = Palette.cloakDark;
  final _skinPaint = Paint()..color = Palette.skin;
  final _hairPaint = Paint()..color = Palette.hair;
  final _eyePaint = Paint()..color = Palette.outline;
  final _outlinePaint = Paint()
    ..color = Palette.outline
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;

  @override
  void render(Canvas canvas) {
    final feet = Offset(size.x / 2, size.y / 2);
    final bob = _isWalking ? math.sin(_walkPhase) * 1.2 : 0.0;
    final bodyCenter = feet.translate(0, -12 + bob);

    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(center: feet.translate(0, 1), width: 21, height: 8),
      _shadowPaint,
    );

    // Cloak / torso.
    final torso = Rect.fromCenter(center: bodyCenter, width: 20, height: 23);
    final rr = RRect.fromRectAndRadius(torso, const Radius.circular(8));
    canvas.drawRRect(rr, _cloakPaint);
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

    // Head.
    final headCenter = feet.translate(_facing.dx * 1.6, -27 + bob);
    final headRect = Rect.fromCircle(center: headCenter, radius: 6.6);
    canvas.drawCircle(headCenter, 6.6, _skinPaint);
    // Hair cap on the back side of the head.
    canvas.drawArc(
      headRect,
      math.pi * 0.95,
      math.pi * 1.1,
      true,
      _hairPaint,
    );
    canvas.drawCircle(headCenter, 6.6, _outlinePaint);

    // Eyes point toward the facing direction.
    final eyeBase = headCenter + _facing * 3.4;
    final perp = Offset(-_facing.dy, _facing.dx);
    canvas.drawCircle(eyeBase + perp * 2.1, 1.15, _eyePaint);
    canvas.drawCircle(eyeBase - perp * 2.1, 1.15, _eyePaint);
  }
}
