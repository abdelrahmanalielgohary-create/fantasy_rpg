import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';

/// A random treasure chest that spawns every 3 waves.
class Chest extends PositionComponent with HasGameReference<RpgGame> {
  Chest({required Vector2 position})
    : super(
        position: position,
        size: Vector2(28, 28),
        anchor: Anchor.center,
        priority: 25,
      );

  bool _opened = false;

  final _chestPaint = Paint()..color = const Color(0xFFC88A32);
  final _rimPaint = Paint()..color = const Color(0xFFE3B04B);
  final _lockPaint = Paint()..color = const Color(0xFFFFF2B0);
  final _glowPaint = Paint()..color = const Color(0x55E3B04B);

  @override
  void update(double dt) {
    super.update(dt);
    if (_opened ||
        !game.run.hasStarted ||
        game.run.gameOver ||
        game.run.gameWon) {
      return;
    }

    if (position.distanceTo(game.player.position) < 32) {
      _opened = true;
      _openChest();
    }
  }

  void _openChest() {
    game.spawnHitSpark(position, const Color(0xFFE3B04B));
    game.spawnShockwave(
      position,
      radius: 72,
      color: const Color(0xFFB06FE8),
      lifetime: 0.38,
    );
    game.openChestDraft();
    removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(c, 18, _glowPaint);

    canvas.drawRect(
      Rect.fromCenter(center: c, width: 24, height: 18),
      _chestPaint,
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(c.dx, c.dy - 6), width: 26, height: 6),
      _rimPaint,
    );
    canvas.drawRect(
      Rect.fromCenter(center: c, width: 6, height: 6),
      _lockPaint,
    );
  }
}
