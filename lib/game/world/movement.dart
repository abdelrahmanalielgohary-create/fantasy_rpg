import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import 'room.dart';

/// Moves [position] by [delta] while sliding along walls instead of sticking
/// to them. Used by both the player and enemies so movement feels identical.
///
/// [halfSize] is half of the collision box.
void slideMove(
  Vector2 position,
  Vector2 halfSize,
  Vector2 delta,
  Room room, {
  double maxStep = 4,
}) {
  if (delta.x != 0) {
    _moveAxis(position, halfSize, delta.x, 0, room, maxStep);
  }
  if (delta.y != 0) {
    _moveAxis(position, halfSize, 0, delta.y, room, maxStep);
  }
}

void _moveAxis(
  Vector2 position,
  Vector2 halfSize,
  double dx,
  double dy,
  Room room,
  double maxStep,
) {
  final total = math.sqrt(dx * dx + dy * dy);
  if (total == 0) return;
  final ux = dx / total;
  final uy = dy / total;
  var remaining = total;

  while (remaining > 0) {
    final step = math.min(maxStep, remaining);
    final nx = position.x + ux * step;
    final ny = position.y + uy * step;
    final box = Rect.fromCenter(
      center: Offset(nx, ny),
      width: halfSize.x * 2,
      height: halfSize.y * 2,
    );
    if (room.collides(box)) break;
    position.setValues(nx, ny);
    remaining -= step;
  }
}
