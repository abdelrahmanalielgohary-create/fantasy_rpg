import 'dart:ui';

import 'package:fantasy_rpg/game/world/room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Room', () {
    test('layout is rectangular', () {
      expect(() => Room.validateLayout(), returnsNormally);
    });

    test('spawn point is walkable', () {
      final room = Room();
      final spawn = room.playerSpawn;
      final feet = Rect.fromCenter(
        center: Offset(spawn.x, spawn.y),
        width: 20,
        height: 16,
      );
      expect(room.collides(feet), isFalse);
    });

    test('border tiles are solid', () {
      final room = Room();
      expect(room.isSolidCell(0, 0), isTrue);
      expect(room.isSolidCell(room.cols - 1, room.rows - 1), isTrue);
      expect(room.isSolidCell(-1, 5), isTrue);
    });

    test('open floor collides with nothing', () {
      final room = Room();
      final open = Rect.fromLTWH(
        Room.tileSize * 2,
        Room.tileSize * 4,
        Room.tileSize,
        Room.tileSize,
      );
      expect(room.collides(open), isFalse);
    });
  });
}
