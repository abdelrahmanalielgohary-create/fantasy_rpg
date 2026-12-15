import 'package:fantasy_rpg/entities/boss.dart';
import 'package:fantasy_rpg/entities/player.dart' show PetCompanion;
import 'package:fantasy_rpg/game/entities/enemy.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final flameTester = FlameTester(() => RpgGame(autoStart: true));

  flameTester.testGameWidget(
    'a boss spawns with a bullet-hell pattern',
    verify: (game, tester) async {
      game.spawnEnemy(kind: EnemyKind.boss, hpMul: 4, damageMul: 1);

      expect(game.enemies.where((e) => e.kind == EnemyKind.boss), hasLength(1));
      expect(game.world.children.whereType<BossBulletHell>(), hasLength(1));

      // Long enough for the first ring (1.6s) to be fired.
      for (var i = 0; i < 140; i++) {
        game.update(1 / 60);
      }

      final bullets = game.world.children.whereType<BossProjectile>().toList();
      expect(bullets, isNotEmpty, reason: 'the boss must shoot rings');

      // Bullets travel away from the spawn point instead of sitting still.
      final boss = game.enemies.firstWhere((e) => e.kind == EnemyKind.boss);
      final moved = bullets.where(
        (b) => b.position.distanceTo(boss.position) > 24,
      );
      expect(moved, isNotEmpty);
    },
  );

  flameTester.testGameWidget(
    'the boss escalates to aimed volleys as it loses health',
    verify: (game, tester) async {
      game.spawnEnemy(kind: EnemyKind.boss, hpMul: 4, damageMul: 1);

      final boss = game.enemies.firstWhere((e) => e.kind == EnemyKind.boss);
      boss.takeDamage(boss.maxHp * 0.5);
      expect(boss.hpFraction, closeTo(0.5, 0.01));

      for (var i = 0; i < 200; i++) {
        game.update(1 / 60);
      }

      expect(
        game.world.children.whereType<BossProjectile>(),
        isNotEmpty,
        reason: 'phase 2 keeps firing',
      );
    },
  );

  flameTester.testGameWidget(
    'dying bosses stop firing',
    verify: (game, tester) async {
      game.spawnEnemy(kind: EnemyKind.boss, hpMul: 1, damageMul: 1);

      final boss = game.enemies.firstWhere((e) => e.kind == EnemyKind.boss);
      boss.takeDamage(boss.maxHp * 10);
      for (var i = 0; i < 10; i++) {
        game.update(1 / 60);
      }

      expect(boss.isAlive, isFalse);
      expect(game.world.children.whereType<BossBulletHell>(), isEmpty);
    },
  );

  flameTester.testGameWidget(
    'the hero gets a pet companion that fights on its own',
    verify: (game, tester) async {
      expect(game.world.children.whereType<PetCompanion>(), hasLength(1));

      // Park an enemy inside the wolf's bite range but outside the player's
      // attack arc, then let the companion do its thing.
      final enemy = Enemy(
        kind: EnemyKind.slime,
        position: game.player.position + Vector2(0, -66),
        hpMul: 6,
        damageMul: 1,
      );
      game.enemies.add(enemy);
      await game.world.add(enemy);
      final hpBefore = enemy.hp;

      for (var i = 0; i < 150; i++) {
        game.update(1 / 60);
      }

      expect(
        enemy.hp,
        lessThan(hpBefore),
        reason: 'the companion attacks on its own timer',
      );
    },
  );

  flameTester.testGameWidget(
    'dodging grants i-frames that ignore a touch',
    verify: (game, tester) async {
      game.player.tryDodge(direction: Vector2(1, 0));
      expect(game.player.isInvulnerable, isTrue);

      await game.world.add(
        Enemy(
          kind: EnemyKind.slime,
          position: game.player.position.clone(),
          hpMul: 1,
          damageMul: 1,
        ),
      );
      final hpBefore = game.run.hp;

      for (var i = 0; i < 4; i++) {
        game.update(1 / 60);
      }

      expect(game.run.hp, hpBefore, reason: 'i-frames must block the touch');
    },
  );
}
