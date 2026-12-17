import 'dart:math' as math;

import 'package:fantasy_rpg/core/meta_stats.dart';
import 'package:fantasy_rpg/game/entities/enemy.dart';
import 'package:fantasy_rpg/game/equipment/equipment.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:fantasy_rpg/game/run/stages.dart';
import 'package:fantasy_rpg/game/run/wave_director.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:fantasy_rpg/game/world/arena.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('stage catalog', () {
    test('stages are numbered, mapped and fully configured', () {
      expect(StageCatalog.count, greaterThanOrEqualTo(2));
      for (var i = 0; i < StageCatalog.count; i++) {
        final stage = StageCatalog.all[i];
        expect(stage.number, i + 1);
        expect(stage.roster, isNotEmpty);
        expect(stage.roster, isNot(contains(EnemyKind.boss)));
        expect(stage.waveCount, greaterThan(0));
        expect(stage.loot.maxDropsPerRun, greaterThan(0));
        expect(stage.loot.maxBossDropsPerRun, greaterThan(0));
        expect(stage.spawn.hpGrowth, greaterThan(1));
        expect(stage.spawn.damageGrowth, greaterThan(1));
      }
      final arenaIds = StageCatalog.all.map((s) => s.arenaId).toSet();
      expect(arenaIds.length, StageCatalog.count, reason: 'unique maps');
      expect(arenaIds, ArenaCatalog.all.map((a) => a.id).toSet());
    });

    test('stage 1 and stage 2 load different maps', () {
      expect(StageCatalog.forNumber(1).arenaId, 'castle');
      expect(StageCatalog.forNumber(2).arenaId, 'forest');
      expect(
        StageCatalog.forNumber(1).arena.id,
        isNot(StageCatalog.forNumber(2).arena.id),
      );
      expect(StageCatalog.forArena('dungeon').number, 5);
    });

    test('stage lookups clamp instead of throwing', () {
      expect(StageCatalog.forNumber(0).number, 1);
      expect(StageCatalog.forNumber(99).number, StageCatalog.count);
      expect(StageCatalog.tryForArena('missing'), isNull);
    });
  });

  group('stage progression', () {
    test('selecting a locked stage is ignored', () {
      final run = RunState(loadSaved: false);
      run.selectStage(3);
      expect(run.selectedStage, 1);
      expect(run.selectedArena.id, 'castle');
    });

    test('victory unlocks the next stage; the last stage does not overflow', () {
      final run = RunState(loadSaved: false);
      for (var n = 1; n <= StageCatalog.count; n++) {
        run.unlockStage(n);
        run.selectStage(n);
        run.reset();
        run.startGame();
        run.triggerVictory();
      }
      expect(run.unlockedStage, StageCatalog.count);
      expect(run.hasNextStage, isFalse);
    });

    test('the map follows the stage through a continuation', () {
      final run = RunState(loadSaved: false);
      expect(run.selectedArena.id, 'castle');
      run.startGame();
      run.triggerVictory();
      run.goToNextStage();
      expect(run.stage, 2);
      expect(run.selectedStage, 2);
      expect(run.selectedArena.id, 'forest');
      expect(run.lastCoinsAwarded, 0, reason: 'new reward period');
    });

    test('legacy arena purchases migrate into stage unlocks', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'save_version': 5,
        'unlocked_stage': 1,
        'selected_stage': 1,
        'selected_arena': 'desert',
        'unlocked_arenas': <String>['desert'],
      });
      final run = RunState();
      await pumpEventQueue();
      expect(run.unlockedStage, 3);
      expect(run.selectedStage, 3);
      expect(run.selectedArena.id, 'desert');
    });

    test('a saved stage selection wins over the legacy arena', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'save_version': 5,
        'unlocked_stage': 2,
        'selected_stage': 2,
        'selected_arena': 'castle',
        'unlocked_arenas': <String>[],
      });
      final run = RunState();
      await pumpEventQueue();
      expect(run.unlockedStage, 2);
      expect(run.selectedStage, 2);
      expect(run.selectedArena.id, 'forest');
    });
  });

  group('difficulty is one source of truth', () {
    test('quantity is 1x / 3x / 9x and nothing else changes', () {
      expect(WaveDensity.easy.countScale, 1);
      expect(WaveDensity.medium.countScale, 3);
      expect(WaveDensity.hell.countScale, 9);

      for (var wave = 1; wave <= 12; wave++) {
        final easy = WavePlan.forWave(wave);
        final medium = WavePlan.forWave(wave, density: WaveDensity.medium);
        final hell = WavePlan.forWave(wave, density: WaveDensity.hell);

        expect(easy.hpMul, medium.hpMul);
        expect(easy.hpMul, hell.hpMul);
        expect(easy.damageMul, hell.damageMul);
        expect(easy.speedMul, hell.speedMul);
        expect(easy.bossCount, hell.bossCount);
        expect(easy.eliteChance, hell.eliteChance);

        if (easy.bossWave) {
          expect(medium.minionCount, closeTo(easy.minionCount * 3, 3));
          expect(hell.minionCount, closeTo(easy.minionCount * 9, 9));
        } else {
          expect(medium.count, closeTo(easy.count * 3, 3));
          expect(hell.count, closeTo(easy.count * 9, 9));
        }
      }
    });

    test('legacy difficulty ids migrate', () {
      expect(WaveDensity.fromId('normal'), WaveDensity.easy);
      expect(WaveDensity.fromId('intense'), WaveDensity.medium);
      expect(WaveDensity.fromId('hell'), WaveDensity.hell);
      expect(WaveDensity.fromId('easy'), WaveDensity.easy);
      expect(WaveDensity.fromId('medium'), WaveDensity.medium);
      expect(WaveDensity.fromId('garbage'), WaveDensity.easy);
    });

    test('daily challenge count stacks once on top of difficulty', () {
      final chaos = DailyChallenge.all.firstWhere((c) => c.id == 'chaos_tide');
      final easy = WavePlan.forWave(4, challenge: chaos);
      final medium = WavePlan.forWave(
        4,
        density: WaveDensity.medium,
        challenge: chaos,
      );
      final plain = WavePlan.forWave(4);
      final plainMedium = WavePlan.forWave(4, density: WaveDensity.medium);

      expect(easy.count, closeTo(plain.count * 1.25, 1));
      expect(medium.count, closeTo(plainMedium.count * 1.25, 1));
      expect(medium.count, closeTo(easy.count * 3, 3));
    });

    test('stage HP growth is stage-specific, not compounded twice', () {
      final stage1 = WavePlan.forWave(10);
      final stage2 = WavePlan.forWave(10, stage: 2);
      expect(stage1.hpMul, closeTo(math.pow(1.20, 9).toDouble(), 1e-9));
      expect(stage2.hpMul, closeTo(math.pow(1.21, 9).toDouble(), 1e-9));
      expect(
        stage2.hpMul,
        lessThan(math.pow(1.20 * 1.15, 9).toDouble()),
        reason: 'the old Stage 2 double multiplier is gone',
      );
    });
  });

  group('live spawning uses the difficulty config', () {
    final flameTester = FlameTester(() => RpgGame(autoStart: true));

    flameTester.testGameWidget(
      'wave queue totals match each difficulty exactly once',
      verify: (game, tester) async {
        for (final density in WaveDensity.values) {
          game.run.selectWaveDensity(density);
          game.waves.start();
          final plan = WavePlan.forWave(1, density: density);
          expect(
            game.run.xpToNext,
            plan.count + plan.minionCount,
            reason: '${density.name} queue',
          );
        }
      },
    );

    flameTester.testGameWidget(
      'spawned enemies keep identical HP/damage across difficulties',
      verify: (game, tester) async {
        final seen = <String, ({double hp, double damage, double speed})>{};
        for (final density in WaveDensity.values) {
          game.run.selectWaveDensity(density);
          game.restartRun();
          for (var i = 0; i < 90 && game.enemies.isEmpty; i++) {
            game.update(1 / 60);
          }
          expect(game.enemies, isNotEmpty, reason: density.name);
          final enemy = game.enemies.first;
          seen[density.name] = (
            hp: enemy.maxHp,
            damage: enemy.touchDamage,
            speed: enemy.speedMul,
          );
        }
        expect(seen['medium']!.hp, seen['easy']!.hp);
        expect(seen['hell']!.hp, seen['easy']!.hp);
        expect(seen['hell']!.damage, seen['easy']!.damage);
        expect(seen['hell']!.speed, seen['easy']!.speed);
      },
    );
  });

  group('equipment progression', () {
    test('stage 1 only rolls stage-1 items', () {
      final random = math.Random(3);
      final seen = <String>{};
      for (var i = 0; i < 300; i++) {
        final item = EquipmentCatalog.rollDrop(
          random,
          EquipmentLoadout.starter(),
          stage: 1,
        );
        expect(item, isNotNull);
        expect(item!.minStage, lessThanOrEqualTo(1));
        seen.add(item.id);
      }
      final stage1Pool = EquipmentCatalog.all
          .where((item) => item.minStage <= 1 && !EquipmentCatalog.starterIds.contains(item.id))
          .map((item) => item.id)
          .toSet();
      expect(seen, stage1Pool);

      final complete = EquipmentLoadout(owned: stage1Pool);
      expect(EquipmentCatalog.rollDrop(random, complete, stage: 1), isNull);
    });

    test('higher stages unlock higher-tier items', () {
      final stage1 = EquipmentCatalog.all
          .where((item) => item.minStage <= 1)
          .map((item) => item.id)
          .toSet();
      final all = EquipmentCatalog.all.map((item) => item.id).toSet();
      expect(stage1.length, lessThan(all.length));

      for (final item in EquipmentCatalog.all) {
        expect(item.minStage, inInclusiveRange(0, StageCatalog.count));
      }
      expect(
        EquipmentCatalog.rollDrop(
          math.Random(4),
          EquipmentLoadout(
            owned: all.difference(<String>{'phoenix_heart'}),
          ),
          stage: 4,
        ),
        isNull,
        reason: 'the stage-5 item cannot drop on stage 4',
      );
      expect(
        EquipmentCatalog.rollDrop(
          math.Random(4),
          EquipmentLoadout(
            owned: all.difference(<String>{'phoenix_heart'}),
          ),
          stage: 5,
        )?.id,
        'phoenix_heart',
      );
    });

    test('one stage cannot exhaust the whole collection', () {
      final run = RunState(loadSaved: false);
      final ownedFromStage1 = <String>{};
      for (var session = 0; session < 10; session++) {
        run.reset();
        for (var i = 0; i < 3; i++) {
          final item = run.grantRandomEquipment(boss: i == 2);
          if (item != null) ownedFromStage1.add(item.id);
        }
      }
      expect(ownedFromStage1, isNotEmpty);
      expect(
        ownedFromStage1.every((id) => EquipmentCatalog.byId(id).minStage <= 1),
        isTrue,
      );
      final allStage1 = EquipmentCatalog.all
          .where((item) => item.minStage <= 1 && !EquipmentCatalog.starterIds.contains(item.id))
          .length;
      expect(ownedFromStage1.length, allStage1);
      expect(
        run.loadout.owned.length,
        lessThan(EquipmentCatalog.all.length),
        reason: 'still missing the later-stage gear',
      );
    });

    test('regular and boss drop budgets are separate and reset per stage', () {
      final run = RunState(loadSaved: false);
      expect(run.grantRandomEquipment(), isNotNull);
      expect(run.grantRandomEquipment(), isNotNull);
      expect(run.grantRandomEquipment(), isNull, reason: 'regular budget spent');
      expect(run.grantRandomEquipment(boss: true), isNotNull);
      expect(
        run.grantRandomEquipment(boss: true),
        isNull,
        reason: 'boss budget spent',
      );

      run.goToStage(2);
      expect(run.grantRandomEquipment(), isNotNull);
      expect(run.grantRandomEquipment(boss: true), isNotNull);
    });

    test('difficulty never changes the drop budget', () {
      for (final density in WaveDensity.values) {
        final run = RunState(loadSaved: false)
          ..selectWaveDensity(density);
        var drops = 0;
        for (var i = 0; i < 6; i++) {
          if (run.grantRandomEquipment() != null) drops++;
        }
        expect(drops, 2, reason: density.name);
      }
    });
  });
}
