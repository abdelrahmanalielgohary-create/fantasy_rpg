import 'package:fantasy_rpg/game/world/pathfinder.dart';
import 'package:fantasy_rpg/game/world/room.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final room = Room();
  final finder = PathFinder(room);

  // The inner chamber (rows 7-8, cols 9-14) only opens through a doorway at
  // row 9, cols 11-12. The player spawn is outside it, to the south-east.
  final chamber = Vector2(368, 240);
  final outside = Vector2(448, 336);

  test('line of sight is blocked by the chamber wall', () {
    expect(
      room.hasLineOfSight(chamber, outside, halfWidth: 9, halfHeight: 9),
      isFalse,
    );
  });

  test('line of sight is clear in the open room', () {
    expect(
      room.hasLineOfSight(
        Vector2(96, 160),
        Vector2(200, 160),
        halfWidth: 9,
        halfHeight: 9,
      ),
      isTrue,
    );
  });

  test('path routes around the wall through the doorway', () {
    final path = finder.findPath(chamber, outside);

    expect(path, isNotEmpty, reason: 'the player must be reachable');
    expect(
      path.any((p) {
        final row = room.rowAt(p.y);
        final col = room.colAt(p.x);
        return row == 9 && (col == 11 || col == 12);
      }),
      isTrue,
      reason: 'the route must squeeze through the chamber doorway',
    );
    // No waypoint may sit inside a wall.
    for (final point in path) {
      expect(
        room.isSolidCell(room.colAt(point.x), room.rowAt(point.y)),
        isFalse,
        reason: 'waypoint $point is inside a wall',
      );
    }
  });

  test('same tile returns a single waypoint', () {
    final path = finder.findPath(Vector2(450, 340), Vector2(448, 336));
    expect(path.length, 1);
  });
}
