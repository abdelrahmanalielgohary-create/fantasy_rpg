import 'dart:math' as math;

import 'package:fantasy_rpg/core/meta_stats.dart';
import 'package:fantasy_rpg/core/pets.dart';
import 'package:fantasy_rpg/core/quests.dart';
import 'package:fantasy_rpg/core/save_manager.dart';
import 'package:fantasy_rpg/core/talents.dart';
import 'package:fantasy_rpg/game/combat/relic_system.dart';
import 'package:fantasy_rpg/game/engine.dart';
import 'package:fantasy_rpg/game/entities/enemy.dart';
import 'package:fantasy_rpg/game/equipment/equipment.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:fantasy_rpg/game/run/wave_director.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:fantasy_rpg/ui/game_over_overlay.dart';
import 'package:fantasy_rpg/ui/hud_overlay.dart';
import 'package:fantasy_rpg/ui/victory_overlay.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Picks every card the current draft asks for.
void _drainDraft(RpgGame game) {
  var guard = 0;
  while (game.run.draft != null && guard++ < 10) {
    game.pickUpgrade(game.run.draft!.choices.first);
  }
}

/// Advances the game frame by frame, optionally killing everything that
/// spawns and answering any draft that opens.
void _autoPlay(RpgGame game, int frames, {bool kill = true}) {
  for (var i = 0; i < frames; i++) {
    game.update(1 / 60);
    if (game.run.draft != null) _drainDraft(game);
    if (kill) {
      for (final enemy in List<Enemy>.of(game.enemies)) {
        enemy.takeDamage(1e9);
      }
    }
  }
}

Future<void> _pump(WidgetTester tester, Widget child, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(1280, 720),
      builder: (context, _) => MaterialApp(
        home: Scaffold(backgroundColor: Colors.black, body: child),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('integration: engine + game loop', () {
    final flameTester = FlameTester(() => RpgGame());

    flameTester.testGameWidget(
      'engine drives menu → playing → paused → playing → menu',
      verify: (game, tester) async {
        final engine = GameEngine(gameFactory: () => game);
        expect(engine.flow, GameFlow.menu);

        engine.startRun();
        expect(engine.flow, GameFlow.playing);
        expect(game.run.hasStarted, isTrue);

        for (var i = 0; i < 40; i++) {
          game.update(1 / 60);
        }
        expect(game.enemies, isNotEmpty);

        engine.pause();
        expect(engine.flow, GameFlow.paused);
        engine.resume();
        expect(engine.flow, GameFlow.playing);

        engine.ultimate();
        expect(game.run.ultimateCooldown, greaterThan(0));

        engine.quitToMenu();
        expect(engine.flow, GameFlow.menu);
        expect(game.run.hasStarted, isFalse);
        expect(game.run.stats.totalRuns, 1);
        engine.dispose();
      },
    );

    flameTester.testGameWidget(
      'clearing wave 1 levels up, opens a draft and starts wave 2',
      verify: (game, tester) async {
        game.startGame();
        expect(game.run.wave, 1);

        _autoPlay(game, 600);

        expect(game.run.gameOver, isFalse);
        expect(game.run.level, greaterThanOrEqualTo(2));
        expect(game.run.wave, greaterThanOrEqualTo(2));
        expect(game.run.taken, isNotEmpty);
        expect(game.run.isDrafting, isFalse);

        // Let wave 2 breathe without killing everything so spawns are visible.
        for (var i = 0; i < 120; i++) {
          game.update(1 / 60);
          if (game.run.draft != null) _drainDraft(game);
        }
        expect(game.enemies, isNotEmpty, reason: 'wave 2 should be spawning');
      },
    );

    flameTester.testGameWidget(
      'victory banks rewards once and Stage 2 restarts the wave loop',
      verify: (game, tester) async {
        game.startGame();
        for (var i = 0; i < 30; i++) {
          game.update(1 / 60);
        }
        final spawned = List<Enemy>.of(game.enemies);
        expect(spawned, isNotEmpty);
        for (final enemy in spawned) {
          enemy.takeDamage(1e9);
        }
        final killsBefore = game.run.kills;
        expect(killsBefore, greaterThan(0));

        game.triggerVictory();
        expect(game.run.gameWon, isTrue);
        expect(game.run.stats.totalWins, 1);
        expect(game.run.stats.totalKills, killsBefore);
        expect(game.run.unlockedStage, 2);
        final payout = game.run.lastCoinsAwarded;
        expect(payout, greaterThanOrEqualTo(25));

        game.startStage2();
        expect(game.run.gameWon, isFalse);
        expect(game.run.stage, 2);
        expect(game.run.wave, 1);
        expect(game.run.level, 1);
        expect(game.run.taken, isEmpty);
        expect(game.enemies, isEmpty);
        expect(game.run.lastCoinsAwarded, 0);

        game.update(1 / 60);
        expect(game.run.wave, 1);
      },
    );

    flameTester.testGameWidget(
      'daily challenge modifiers reach live wave spawns',
      verify: (game, tester) async {
        final run = game.run;
        expect(run.setDailyChallengeEnabled(true), isTrue);
        final challenge = run.activeChallenge!;
        game.restartRun();
        expect(run.activeChallenge?.id, challenge.id);

        for (var i = 0; i < 30 && game.enemies.isEmpty; i++) {
          game.update(1 / 60);
        }
        expect(game.enemies, isNotEmpty);
        final enemy = game.enemies.first;
        final basePlan = WavePlan.forWave(1);
        expect(enemy.hpMul, closeTo(basePlan.hpMul * challenge.enemyHpMul, 1e-9));
        expect(
          enemy.damageMul,
          closeTo(basePlan.damageMul * challenge.enemyDamageMul, 1e-9),
        );
        expect(
          enemy.speedMul,
          closeTo(basePlan.speedMul * challenge.enemySpeedMul, 1e-9),
        );
        expect(run.maxHp, closeTo(100 * challenge.playerMaxHpMul, 1e-9));
        expect(
          run.attackDamage,
          closeTo(14 * run.weaponAffinityMul * challenge.playerDamageMul, 1e-9),
        );
      },
    );

    flameTester.testGameWidget(
      'talents, pets, equipment and relics all shape the live run',
      verify: (game, tester) async {
        final run = game.run;
        run.talents = TalentProgress(coins: 5000);
        for (final talent in talentsForHero('steve').where(
          (t) => t.branch == TalentBranch.blade,
        )) {
          expect(run.talents.unlock(talent), isTrue);
        }
        run.pets.levels[PetType.wolf] = 7;
        final weapon = EquipmentCatalog.forSlot(EquipmentSlot.weapon)
            .firstWhere((item) => item.id != EquipmentCatalog.starterWeaponId);
        run.loadout.grant(weapon.id);
        expect(run.equipItem(weapon.id), isTrue);

        game.restartRun();

        expect(run.weaponClass, weapon.weaponClass);
        expect(run.attackDamage, greaterThan(14));
        expect(run.pets.evolutionStage(PetType.wolf), 2);
        expect(run.pets.damageScale(PetType.wolf), greaterThan(2.0));

        final glass = allRelics.firstWhere((r) => r.id == 'time_glass');
        run.applyRelic(glass);
        expect(
          run.effectiveUltimateCooldown,
          closeTo(
            RunState.maxUltimateCooldown *
                run.talents.ultimateCooldownMulFor('steve') *
                0.80,
            1e-9,
          ),
        );
        expect(game.player, isNotNull);
      },
    );

    flameTester.testGameWidget(
      'performance smoke: 40 enemies stay responsive without errors',
      verify: (game, tester) async {
        game.startGame();
        game.run.beginWave(8);
        final random = math.Random(7);
        const kinds = EnemyKind.values;
        for (var i = 0; i < 40; i++) {
          game.spawnEnemy(
            kind: kinds[random.nextInt(kinds.length - 1)],
            hpMul: 50,
            damageMul: 0,
            speedMul: 1,
          );
        }
        expect(game.enemies.length, 40);

        final watch = Stopwatch()..start();
        for (var i = 0; i < 120; i++) {
          game.update(1 / 60);
        }
        watch.stop();

        expect(game.run.gameOver, isFalse);
        expect(
          game.enemies.length,
          greaterThanOrEqualTo(40),
          reason: 'the 40-enemy swarm should survive the smoke frames',
        );
        expect(
          watch.elapsedMilliseconds,
          lessThan(5000),
          reason: '120 frames with 40 enemies should simulate well under 5s',
        );
      },
    );
  });

  group('integration: persistence across sessions', () {
    test('RunState reloads meta progression written by SaveManager', () async {
      final run = RunState(loadSaved: false);
      run.ensureDailyQuests();
      final quest = QuestLog.dailyQuestsFor(DateTime.now()).first;
      final baseline = run.quests.dailyBaseline[quest.metric.name] ?? 0;
      switch (quest.metric) {
        case ProgressMetric.kills:
          run.stats.totalKills = baseline + quest.clampedTarget;
        case ProgressMetric.bossKills:
          run.stats.totalBossKills = baseline + quest.clampedTarget;
        case ProgressMetric.ultimatesUsed:
          run.stats.totalUltimates = baseline + quest.clampedTarget;
        case ProgressMetric.chestsOpened:
          run.stats.totalChests = baseline + quest.clampedTarget;
        case ProgressMetric.runsCompleted:
          run.stats.totalRuns = baseline + quest.clampedTarget;
        case ProgressMetric.wins:
          run.stats.totalWins = baseline + quest.clampedTarget;
        case ProgressMetric.stage2Wins:
          run.stats.totalStage2Wins = baseline + quest.clampedTarget;
        case ProgressMetric.coinsEarned:
          run.stats.totalCoinsEarned = baseline + quest.clampedTarget;
        case ProgressMetric.essenceCollected:
          run.stats.totalEssence = baseline + quest.clampedTarget;
        case ProgressMetric.waveReached:
          run.stats.bestWave = baseline + quest.clampedTarget;
        case ProgressMetric.bestCombo:
          run.stats.bestCombo = baseline + quest.clampedTarget;
        case ProgressMetric.equipmentFound:
          run.stats.totalEquipmentFound = baseline + quest.clampedTarget;
        case ProgressMetric.equipmentOwned:
        case ProgressMetric.arenasUnlocked:
        case ProgressMetric.petsUnlocked:
        case ProgressMetric.talentsUnlocked:
          break;
      }
      run.stats.totalXp = 200;
      run.stats.bestWave = 9;
      final reward = run.claimDailyQuest(quest.id);
      expect(reward, quest.rewardCoins);
      run.setDailyChallengeEnabled(true);

      final reloaded = RunState();
      await pumpEventQueue();

      expect(reloaded.stats.totalXp, 200);
      expect(reloaded.stats.accountLevel, 2);
      expect(reloaded.stats.bestWave, 9);
      expect(reloaded.quests.isDailyClaimed(quest.id), isTrue);
      expect(reloaded.dailyChallenge.enabled, isTrue);
      expect(reloaded.talents.coins, reward);
      expect(reloaded.activeChallenge, isNotNull);
    });

    test('SaveManager keeps talent, pet, stage and equipment saves', () async {
      final run = RunState(loadSaved: false);
      run.talents.coins = 300;
      run.talents.unlock(
        allTalents.firstWhere((t) => t.id == 'alex_swift_1'),
      );
      run.buyPet(PetType.cat);
      run.upgradePet(PetType.cat);
      run.talents.coins = 200;
      run.unlockStage(4);
      run.selectStage(4);
      final weapon = EquipmentCatalog.forSlot(EquipmentSlot.weapon)
          .firstWhere((item) => item.id != EquipmentCatalog.starterWeaponId);
      run.loadout.grant(weapon.id);
      run.equipItem(weapon.id);
      await SaveManager.saveMetaData(
        stats: run.stats,
        quests: run.quests,
        dailyChallenge: run.dailyChallenge,
      );

      final reloaded = RunState();
      await pumpEventQueue();

      expect(reloaded.talents.isUnlocked(
        allTalents.firstWhere((t) => t.id == 'alex_swift_1'),
      ), isTrue);
      expect(reloaded.pets.isUnlocked(PetType.cat), isTrue);
      expect(reloaded.pets.levelOf(PetType.cat), 2);
      expect(reloaded.unlockedStage, 4);
      expect(reloaded.selectedStage, 4);
      expect(reloaded.selectedArena.id, 'ruins');
      expect(reloaded.loadout.owns(weapon.id), isTrue);
      expect(reloaded.loadout.equippedIds()['weapon'], weapon.id);
    });
  });

  group('integration: progression UI in overlays', () {
    testWidgets('HUD shows the active daily challenge', (tester) async {
      final run = RunState(loadSaved: false);
      run.setDailyChallengeEnabled(true);
      run.beginWave(2);
      final challenge = DailyChallenge.forDate(DateTime.now());

      await _pump(
        tester,
        HudOverlay(
          run: run,
          dodgeCharge: ValueNotifier<double>(0),
          onUltimate: () {},
          onPause: () {},
          onDodge: () {},
        ),
        const Size(740, 360),
      );

      expect(
        find.byKey(const ValueKey<String>('hud_daily_challenge')),
        findsOneWidget,
      );
      expect(find.textContaining(challenge.name), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('game over overlay shows account level, XP and challenge', (
      tester,
    ) async {
      final run = RunState(loadSaved: false);
      run.setDailyChallengeEnabled(true);
      run.beginWave(6);
      run.stats.totalXp = 120;
      run.damagePlayer(10_000);
      final challenge = DailyChallenge.forDate(DateTime.now());

      await _pump(
        tester,
        GameOverOverlay(run: run, onRestart: () {}, onMainMenu: () {}),
        const Size(960, 540),
      );

      expect(find.text('انتهت الجولة'), findsOneWidget);
      expect(find.textContaining('مستوى الحساب 2'), findsOneWidget);
      expect(find.textContaining(challenge.name), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('victory overlay shows account level and fits a phone', (
      tester,
    ) async {
      final run = RunState(loadSaved: false);
      run.beginWave(10);
      run.triggerVictory();

      await _pump(
        tester,
        VictoryOverlay(
          run: run,
          onRestart: () {},
          onNextStage: () {},
          onMainMenu: () {},
        ),
        const Size(740, 360),
      );

      expect(find.textContaining('مستوى الحساب'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
