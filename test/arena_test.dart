import 'dart:ui';

import 'package:fantasy_rpg/game/entities/enemy.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:fantasy_rpg/game/world/arena.dart';
import 'package:fantasy_rpg/game/world/pathfinder.dart';
import 'package:fantasy_rpg/game/world/room.dart';
import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';

int _reachableWalkableTiles(ArenaDefinition arena) {
  final seen = <int>{};
  final startRow = arena.layout.indexWhere((r) => r.contains('p'));
  final startCol = arena.layout[startRow].indexOf('p');
  final queue = <(int, int)>[(startCol, startRow)];
  seen.add(startRow * arena.cols + startCol);
  while (queue.isNotEmpty) {
    final (c, r) = queue.removeLast();
    for (final (dc, dr) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final nc = c + dc;
      final nr = r + dr;
      if (nc < 0 || nr < 0 || nc >= arena.cols || nr >= arena.rows) continue;
      final tile = arena.layout[nr][nc];
      if (tile == '#' || tile == '~' || tile == 'o') continue;
      final id = nr * arena.cols + nc;
      if (seen.add(id)) queue.add((nc, nr));
    }
  }
  return seen.length;
}

void main() {
  group('arena catalog', () {
    test('every arena layout is rectangular and has a spawn', () {
      expect(() => ArenaCatalog.validateAll(), returnsNormally);
      final ids = ArenaCatalog.all.map((a) => a.id).toSet();
      expect(ids.length, ArenaCatalog.all.length, reason: 'unique ids');
      expect(ArenaCatalog.all.length, greaterThanOrEqualTo(5));
    });

    test('every biome is represented', () {
      final biomes = ArenaCatalog.all.map((a) => a.biome).toSet();
      expect(biomes, Biome.values.toSet());
    });

    test('every arena spawn is walkable and the map is mostly connected', () {
      for (final arena in ArenaCatalog.all) {
        final room = Room(arena: arena);
        final spawn = room.playerSpawn;
        final box = Rect.fromCenter(
          center: Offset(spawn.x, spawn.y),
          width: 20,
          height: 16,
        );
        expect(room.collides(box), isFalse, reason: '${arena.id} spawn blocked');

        var walkable = 0;
        for (var r = 0; r < arena.rows; r++) {
          for (var c = 0; c < arena.cols; c++) {
            final t = arena.layout[r][c];
            if (t != '#' && t != '~' && t != 'o') walkable++;
          }
        }
        final reachable = _reachableWalkableTiles(arena);
        expect(
          reachable / walkable,
          greaterThan(0.85),
          reason: '${arena.id} has a large unreachable pocket',
        );
      }
    });

    test('pathfinder routes around obstacles on every arena', () {
      for (final arena in ArenaCatalog.all) {
        final room = Room(arena: arena);
        final finder = PathFinder(room);
        final spawn = room.playerSpawn;
        // Pick a reachable walkable tile far from the spawn.
        Vector2? target;
        var best = 0.0;
        for (var r = 1; r < arena.rows - 1; r++) {
          for (var c = 1; c < arena.cols - 1; c++) {
            if (arena.layout[r][c] != '.') continue;
            final center = room.tileCenter(c, r);
            final d = center.distanceTo(spawn);
            if (d > best) {
              best = d;
              target = center;
            }
          }
        }
        expect(target, isNotNull, reason: '${arena.id} has no floor tiles');
        final path = finder.findPath(spawn, target!);
        expect(path, isNotEmpty, reason: '${arena.id} path should exist');
        // Every waypoint must be a walkable tile.
        for (final waypoint in path) {
          final c = room.colAt(waypoint.x);
          final r = room.rowAt(waypoint.y);
          expect(
            room.isSolidCell(c, r),
            isFalse,
            reason: '${arena.id} path crosses a solid tile at $c,$r',
          );
        }
        expect(path.last.distanceTo(target), lessThan(1));
      }
    });
  });

  group('arena progression', () {
    test('free arenas start unlocked, paid ones start locked', () {
      final run = RunState(loadSaved: false);
      expect(run.selectedArena.id, 'castle');
      expect(run.isArenaUnlocked('castle'), isTrue);
      expect(run.isArenaUnlocked('forest'), isTrue);
      expect(run.isArenaUnlocked('desert'), isFalse);
      expect(run.selectArena('desert'), isFalse);
      expect(run.selectedArena.id, 'castle');
    });

    test('unlocking an arena spends coins and selects it', () {
      final run = RunState(loadSaved: false);
      expect(run.unlockArena('desert'), isFalse, reason: 'no coins yet');

      run.talents.coins = 50;
      expect(run.unlockArena('desert'), isTrue);
      expect(run.talents.coins, 10);
      expect(run.selectedArena.id, 'desert');
      expect(run.isArenaUnlocked('desert'), isTrue);

      // Switching back to a free arena costs nothing.
      expect(run.selectArena('castle'), isTrue);
      expect(run.selectedArena.id, 'castle');
      expect(run.talents.coins, 10);
    });

    test('unlocking an already owned arena does not charge twice', () {
      final run = RunState(loadSaved: false);
      run.talents.coins = 100;
      expect(run.unlockArena('ruins'), isTrue);
      expect(run.talents.coins, 40);
      expect(run.unlockArena('ruins'), isTrue);
      expect(run.talents.coins, 40);
    });
  });

  group('arena in game', () {
    final flameTester = FlameTester(() => RpgGame());

    flameTester.testGameWidget(
      'selecting an arena rebuilds the room for the next run',
      verify: (game, tester) async {
        expect(game.room.arena.id, 'castle');

        expect(game.run.selectArena('forest'), isTrue);
        game.startGame();

        expect(game.room.arena.id, 'forest');
        expect(game.room.cols, ArenaCatalog.forest.cols);
        expect(
          game.player.position.distanceTo(game.room.playerSpawn),
          lessThan(0.01),
        );

        for (var i = 0; i < 40; i++) {
          game.update(1 / 60);
        }
        expect(game.enemies, isNotEmpty, reason: 'wave must spawn on new map');
      },
    );

    flameTester.testGameWidget(
      'every arena runs a wave and paths enemies toward the player',
      verify: (game, tester) async {
        for (final arena in ArenaCatalog.all) {
          game.run.talents.coins = 999;
          game.run.unlockArena(arena.id);
          expect(game.run.selectedArena.id, arena.id);

          game.restartRun();
          expect(game.room.arena.id, arena.id);

          game.spawnEnemy(
            kind: EnemyKind.slime,
            hpMul: 50,
            damageMul: 1,
          );
          final enemy = game.enemies.last;
          final before = enemy.position.distanceTo(game.player.position);
          for (var i = 0; i < 90; i++) {
            game.update(1 / 60);
          }
          final after = enemy.position.distanceTo(game.player.position);
          expect(
            after,
            lessThan(before + 5),
            reason: '${arena.id}: enemy should close in or hold, not stall',
          );
          expect(game.run.gameOver, isFalse);
          game.run.damagePlayer(0);
          game.restartRun();
        }
      },
    );
  });
}
