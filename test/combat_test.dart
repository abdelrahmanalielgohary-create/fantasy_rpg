import 'package:fantasy_rpg/game/entities/enemy.dart';
import 'package:fantasy_rpg/game/entities/essence_orb.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:ui';

/// Drops an enemy at an exact offset from the player, next to it.
Future<Enemy> _spawnNextTo(
  RpgGame game,
  Vector2 offset, {
  EnemyKind? kind,
}) async {
  final enemy = Enemy(
    kind: kind ?? EnemyKind.slime,
    position: game.player.position + offset,
    hpMul: 1,
    damageMul: 1,
  );
  game.enemies.add(enemy);
  await game.world.add(enemy);
  return enemy;
}

void main() {
  final flameTester = FlameTester(() => RpgGame(autoStart: true));

  flameTester.testGameWidget(
    'a wave-1 slime dies from two swings',
    verify: (game, tester) async {
      // Default facing is down, so put the slime right in front of the player.
      final enemy = await _spawnNextTo(game, Vector2(0, 40));

      game.player.tryAttack();
      game.update(1 / 60);

      expect(enemy.hp, lessThan(enemy.maxHp));
      expect(enemy.isAlive, isTrue, reason: 'one hit must not be enough');
      expect(game.run.kills, 0);

      // Wait out the attack cooldown, then swing again.
      for (var i = 0; i < 40; i++) {
        game.update(1 / 60);
      }
      game.player.tryAttack();
      game.update(1 / 60);

      expect(enemy.isAlive, isFalse);
      expect(game.run.kills, 1);
      expect(game.enemies.contains(enemy), isFalse);
      expect(game.world.children.whereType<EssenceOrb>(), isNotEmpty);
    },
  );

  flameTester.testGameWidget(
    'the attack cooldown blocks spam',
    verify: (game, tester) async {
      final enemy = await _spawnNextTo(game, Vector2(0, 40));

      game.player.tryAttack();
      game.player.tryAttack();
      game.player.tryAttack();
      game.update(1 / 60);

      // 3 swings at 12 damage would be 36 — the slime only has 24 hp.
      expect(enemy.hp, greaterThan(0));
    },
  );

  flameTester.testGameWidget(
    'auto attack kills a nearby enemy with no player input',
    verify: (game, tester) async {
      final enemy = await _spawnNextTo(game, Vector2(0, 45));

      for (var i = 0; i < 90; i++) {
        game.update(1 / 60);
      }

      expect(enemy.isAlive, isFalse);
      expect(game.run.kills, 1);
    },
  );

  flameTester.testGameWidget(
    'enemies out of reach are left alone',
    verify: (game, tester) async {
      final enemy = await _spawnNextTo(game, Vector2(0, 220));

      for (var i = 0; i < 5; i++) {
        game.update(1 / 60);
      }

      expect(enemy.hp, enemy.maxHp);
    },
  );

  flameTester.testGameWidget(
    'an enemy stuck behind a wall is relocated instead of stalling the wave',
    verify: (game, tester) async {
      // Inside the 2x2 wall block at the top-left of the room.
      final stuckAt = Vector2(176, 96);
      final enemy = Enemy(
        kind: EnemyKind.slime,
        position: stuckAt.clone(),
        hpMul: 1,
        damageMul: 1,
      );
      game.enemies.add(enemy);
      await game.world.add(enemy);

      for (var i = 0; i < 240; i++) {
        game.update(1 / 60);
      }

      expect(
        enemy.position.distanceTo(stuckAt),
        greaterThan(40),
        reason: 'the watchdog must move a cornered enemy toward the player',
      );
      expect(
        game.room.collides(
          Rect.fromCenter(
            center: Offset(enemy.position.x, enemy.position.y),
            width: enemy.collisionHalfSize.x * 2,
            height: enemy.collisionHalfSize.y * 2,
          ),
        ),
        isFalse,
      );
    },
  );

  flameTester.testGameWidget(
    'an enemy walks around the wall instead of grinding into it',
    verify: (game, tester) async {
      // Player stands outside the inner chamber, the enemy starts inside it.
      // There is no straight line between them: the only way out is the
      // doorway at the bottom of the chamber.
      final enemy = Enemy(
        kind: EnemyKind.brute,
        position: Vector2(368, 240),
        hpMul: 30,
        damageMul: 1,
      );
      game.enemies.add(enemy);
      await game.world.add(enemy);

      final startDistance = enemy.position.distanceTo(game.player.position);
      expect(startDistance, greaterThan(100));

      var minDistance = startDistance;
      for (var i = 0; i < 600; i++) {
        game.update(1 / 60);
        final d = enemy.position.distanceTo(game.player.position);
        if (d < minDistance) minDistance = d;
      }

      expect(
        minDistance,
        lessThan(48),
        reason: 'the enemy must path through the doorway, not push the wall',
      );
    },
  );

  flameTester.testGameWidget(
    'a touching enemy damages the player and grants i-frames',
    verify: (game, tester) async {
      await _spawnNextTo(game, Vector2(12, 0));
      final hpBefore = game.run.hp;

      for (var i = 0; i < 6; i++) {
        game.update(1 / 60);
      }

      expect(game.run.hp, lessThan(hpBefore));
      expect(game.player.isInvulnerable, isTrue);

      // Second touch during i-frames must not stack damage.
      final hpAfterFirst = game.run.hp;
      for (var i = 0; i < 6; i++) {
        game.update(1 / 60);
      }
      expect(game.run.hp, hpAfterFirst);
    },
  );
}
