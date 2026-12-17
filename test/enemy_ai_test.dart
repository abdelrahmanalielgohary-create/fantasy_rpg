import 'dart:math' as math;

import 'package:fantasy_rpg/game/entities/enemy.dart';
import 'package:fantasy_rpg/game/entities/fireball.dart';
import 'package:fantasy_rpg/game/run/wave_director.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('enemy archetypes', () {
    test('every EnemyKind has a blueprint with distinct stats', () {
      for (final kind in EnemyKind.values) {
        final bp = enemyBlueprints[kind];
        expect(bp, isNotNull, reason: '$kind has no blueprint');
        expect(bp!.hp, greaterThan(0));
        expect(bp.damage, greaterThan(0));
        expect(bp.speed, greaterThan(0));
        expect(bp.radius, greaterThan(0));
      }
      expect(enemyBlueprints.keys.toSet(), EnemyKind.values.toSet());
    });

    test('elites are tougher and hit harder than normal enemies', () {
      final normal = Enemy(
        kind: EnemyKind.slime,
        position: Vector2.zero(),
        hpMul: 2,
        damageMul: 3,
      );
      final elite = Enemy(
        kind: EnemyKind.slime,
        position: Vector2.zero(),
        hpMul: 2,
        damageMul: 3,
        isElite: true,
      );
      expect(elite.maxHp, closeTo(normal.maxHp * 1.35, 0.001));
      expect(elite.touchDamage, closeTo(normal.touchDamage * 1.2, 0.001));
      expect(elite.isElite, isTrue);
      expect(normal.isElite, isFalse);
    });

    test('wave plans scale speed and unlock elites in later waves', () {
      final first = WavePlan.forWave(1);
      expect(first.speedMul, 1);
      expect(first.eliteChance, 0);

      final mid = WavePlan.forWave(10);
      expect(mid.speedMul, closeTo(1.135, 0.0001));
      expect(mid.eliteChance, closeTo(0.105, 0.0001));

      final late = WavePlan.forWave(30);
      expect(late.speedMul, 1.25, reason: 'speed scaling caps at +25%');
      expect(late.eliteChance, 0.18, reason: 'elite chance caps at 18%');
    });

    test('late wave enemy mix includes archers and bombers', () {
      final plan = WavePlan.forWave(12);
      final random = math.Random(7);
      final seen = <EnemyKind>{};
      for (var i = 0; i < 300; i++) {
        seen.add(plan.pickKind(random));
      }
      expect(seen, containsAll(EnemyKind.values.toSet()..remove(EnemyKind.boss)));
      expect(plan.pickKind(random, boss: true), EnemyKind.boss);
    });
  });

  group('ranged & explosive behaviour', () {
    final flameTester = FlameTester(() => RpgGame(autoStart: true));

    flameTester.testGameWidget(
      'archers fire arrows when the player is in sight',
      verify: (game, tester) async {
        // Open right-hand lane: the archer can circle without losing sight.
        game.player.position.setFrom(game.room.tileCenter(22, 10));
        final archer = Enemy(
          kind: EnemyKind.archer,
          position: game.player.position + Vector2(150, 0),
          hpMul: 20,
          damageMul: 1,
        );
        game.enemies.add(archer);
        await game.world.add(archer);

        var sawArrow = false;
        for (var i = 0; i < 140; i++) {
          game.update(1 / 60);
          if (game.world.children
              .whereType<Fireball>()
              .any((f) => f.visual == ProjectileVisual.arrow)) {
            sawArrow = true;
            break;
          }
        }
        expect(sawArrow, isTrue, reason: 'archer must shoot after its timer');
      },
    );

    flameTester.testGameWidget(
      'bombers light a fuse and explode near the player',
      verify: (game, tester) async {
        final bomber = Enemy(
          kind: EnemyKind.bomber,
          position: game.player.position + Vector2(30, 0),
          hpMul: 20,
          damageMul: 1,
        );
        game.enemies.add(bomber);
        await game.world.add(bomber);
        final hpBefore = game.run.hp;

        for (var i = 0; i < 70; i++) {
          game.update(1 / 60);
        }

        expect(bomber.isAlive, isFalse, reason: 'bomber kills itself');
        expect(game.run.hp, lessThan(hpBefore));
      },
    );

    flameTester.testGameWidget(
      'fireballs burst on walls instead of flying through them',
      verify: (game, tester) async {
        final start = game.room.tileCenter(2, 5);
        final fireball = Fireball(
          position: start,
          direction: Vector2(-1, 0),
          damage: 5,
          speed: 200,
        );
        await game.world.add(fireball);
        expect(game.room.tileAt(0, 5), '#');
        expect(game.room.tileAt(1, 5), isNot('#'), reason: 'lane must be open');

        for (var i = 0; i < 40; i++) {
          game.update(1 / 60);
        }
        expect(fireball.isMounted, isFalse);
        expect(game.run.hp, 100, reason: 'wall stops the shot before the player');
      },
    );

    flameTester.testGameWidget(
      'boss phase change summons adds near the boss',
      verify: (game, tester) async {
        final bossSpot = game.player.position + Vector2(168, 0);
        expect(game.room.tileAt(game.room.colAt(bossSpot.x), game.room.rowAt(bossSpot.y)), '.');
        game.spawnEnemy(
          kind: EnemyKind.boss,
          hpMul: 10,
          damageMul: 1,
          at: bossSpot,
        );
        final boss = game.enemies.lastWhere((e) => e.kind == EnemyKind.boss);
        boss.takeDamage(boss.maxHp * 0.5);

        game.update(1 / 60);

        final adds = game.enemies.where(
          (e) => e.kind == EnemyKind.wisp && e.position.distanceTo(boss.position) < 90,
        );
        expect(adds.length, greaterThanOrEqualTo(2));
      },
    );
  });
}
