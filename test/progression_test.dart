import 'package:fantasy_rpg/app/screens/main_menu.dart';
import 'package:fantasy_rpg/app/screens/progress_screen.dart';
import 'package:fantasy_rpg/core/hero.dart';
import 'package:fantasy_rpg/core/meta_stats.dart';
import 'package:fantasy_rpg/core/pets.dart';
import 'package:fantasy_rpg/core/quests.dart';
import 'package:fantasy_rpg/core/save_manager.dart';
import 'package:fantasy_rpg/core/talents.dart';
import 'package:fantasy_rpg/data/datasources/local_save_data_source.dart';
import 'package:fantasy_rpg/game/combat/relic_system.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:fantasy_rpg/game/run/wave_director.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Adds [delta] to the lifetime field behind an action metric. Collection
/// metrics are derived from RunState and are not bumped here.
void _bump(MetaStats stats, ProgressMetric metric, int delta) {
  switch (metric) {
    case ProgressMetric.kills:
      stats.totalKills += delta;
    case ProgressMetric.bossKills:
      stats.totalBossKills += delta;
    case ProgressMetric.waveReached:
      stats.bestWave += delta;
    case ProgressMetric.bestCombo:
      stats.bestCombo += delta;
    case ProgressMetric.ultimatesUsed:
      stats.totalUltimates += delta;
    case ProgressMetric.chestsOpened:
      stats.totalChests += delta;
    case ProgressMetric.runsCompleted:
      stats.totalRuns += delta;
    case ProgressMetric.wins:
      stats.totalWins += delta;
    case ProgressMetric.stage2Wins:
      stats.totalStage2Wins += delta;
    case ProgressMetric.coinsEarned:
      stats.totalCoinsEarned += delta;
    case ProgressMetric.essenceCollected:
      stats.totalEssence += delta;
    case ProgressMetric.equipmentFound:
      stats.totalEquipmentFound += delta;
    case ProgressMetric.equipmentOwned:
    case ProgressMetric.arenasUnlocked:
    case ProgressMetric.petsUnlocked:
    case ProgressMetric.talentsUnlocked:
      break;
  }
}

/// Advances today's first daily quest to its target using the captured
/// baseline, then returns that quest.
QuestDefinition _completeFirstDailyQuest(RunState run) {
  run.ensureDailyQuests();
  final quest = QuestLog.dailyQuestsFor(DateTime.now()).first;
  final baseline = run.quests.dailyBaseline[quest.metric.name] ?? 0;
  final current = run.stats.valueOf(quest.metric);
  final needed = baseline + quest.clampedTarget - current;
  if (needed > 0) _bump(run.stats, quest.metric, needed);
  return quest;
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

  group('account XP & levels', () {
    test('XP curve starts at 100 and grows by 60 per level', () {
      expect(MetaStats.xpForLevel(1), 100);
      expect(MetaStats.xpForLevel(2), 160);
      expect(MetaStats.xpForLevel(3), 220);
      expect(MetaStats.levelForXp(0), 1);
      expect(MetaStats.levelForXp(99), 1);
      expect(MetaStats.levelForXp(100), 2);
      expect(MetaStats.levelForXp(259), 2);
      expect(MetaStats.levelForXp(260), 3);
    });

    test('addRun folds counters, grants XP and reports levels gained', () {
      final stats = MetaStats();
      final gained = stats.addRun(
        kills: 10,
        bossKills: 1,
        wave: 5,
        bestCombo: 8,
        ultimates: 2,
        chests: 1,
        coinsEarned: 50,
        essence: 20,
        equipmentFound: 1,
        won: true,
        stage: 1,
      );

      // 10*3 + 1*10 + 5*8 + 80 = 160 XP → level 2 with 60 XP into it.
      expect(stats.totalXp, 160);
      expect(stats.accountLevel, 2);
      expect(stats.xpIntoLevel, 60);
      expect(stats.xpForNextLevel, 160);
      expect(stats.xpFraction, closeTo(60 / 160, 1e-9));
      expect(gained, 1);

      expect(stats.totalKills, 10);
      expect(stats.totalBossKills, 1);
      expect(stats.bestWave, 5);
      expect(stats.bestCombo, 8);
      expect(stats.totalUltimates, 2);
      expect(stats.totalChests, 1);
      expect(stats.totalRuns, 1);
      expect(stats.totalWins, 1);
      expect(stats.totalStage2Wins, 0);
      expect(stats.totalCoinsEarned, 50);
      expect(stats.totalEssence, 20);
      expect(stats.totalEquipmentFound, 1);
    });

    test('stage 2 wins are counted separately and grant extra XP', () {
      final stats = MetaStats();
      stats.addRun(
        kills: 0,
        bossKills: 0,
        wave: 1,
        bestCombo: 0,
        ultimates: 0,
        chests: 0,
        coinsEarned: 0,
        essence: 0,
        equipmentFound: 0,
        won: true,
        stage: 2,
      );
      // 8 wave XP + 80 win + 40 stage-2 bonus.
      expect(stats.totalXp, 128);
      expect(stats.totalWins, 1);
      expect(stats.totalStage2Wins, 1);
    });

    test('JSON round trip preserves every counter including XP', () {
      final stats = MetaStats(
        totalKills: 7,
        totalBossKills: 2,
        bestWave: 9,
        bestCombo: 14,
        totalUltimates: 3,
        totalChests: 4,
        totalRuns: 5,
        totalWins: 2,
        totalStage2Wins: 1,
        totalCoinsEarned: 321,
        totalEssence: 77,
        totalEquipmentFound: 6,
        totalXp: 480,
      );
      final copy = MetaStats.fromJson(stats.toJson());
      expect(copy.toJson(), stats.toJson());
      expect(copy.accountLevel, stats.accountLevel);
      expect(copy.xpIntoLevel, stats.xpIntoLevel);
    });
  });

  group('daily quests & achievements', () {
    test('daily board is deterministic per day and picks three quests', () {
      final date = DateTime(2026, 12, 17);
      final a = QuestLog.dailyQuestsFor(date);
      final b = QuestLog.dailyQuestsFor(date);
      expect(a.length, 3);
      expect(a.map((q) => q.id).toList(), b.map((q) => q.id).toList());
      expect(a.every((q) => q.category == QuestCategory.daily), isTrue);
      expect(a.map((q) => q.id).toSet().length, 3);

      final signatures = <String>{};
      for (var i = 0; i < 10; i++) {
        final day = DateTime(2026, 12, 1 + i);
        signatures.add(
          QuestLog.dailyQuestsFor(day).map((q) => q.id).join(','),
        );
      }
      expect(signatures.length, greaterThan(1));
    });

    test('daily progress is the delta from the day baseline', () {
      final log = QuestLog();
      final stats = MetaStats(totalKills: 40);
      final date = DateTime(2026, 12, 17);
      log.ensureDay(date, stats);

      final killQuest = dailyQuestPool.firstWhere(
        (q) => q.id == 'daily_kills_30',
      );
      // The quest may not be on today's board; progress stays 0 then.
      final onBoard = QuestLog.dailyQuestsFor(
        date,
      ).any((q) => q.id == 'daily_kills_30');
      if (onBoard) {
        expect(log.dailyProgress(killQuest, stats), 0);
        expect(log.canClaimDaily(killQuest, stats), isFalse);
        stats.totalKills += 20;
        expect(log.dailyProgress(killQuest, stats), 20);
        expect(log.claimDaily(killQuest, stats), 0);
        stats.totalKills += 15;
        expect(log.dailyProgress(killQuest, stats), 30);
        expect(log.canClaimDaily(killQuest, stats), isTrue);
        expect(log.claimDaily(killQuest, stats), killQuest.rewardCoins);
        expect(log.claimDaily(killQuest, stats), 0);
        expect(log.claimableDailyCount(stats, date), 0);
      } else {
        expect(log.dailyProgress(killQuest, stats), 0);
        expect(log.claimDaily(killQuest, stats), 0);
      }
    });

    test('a new day clears the baseline and claimed flags', () {
      final log = QuestLog();
      final stats = MetaStats();
      final day1 = DateTime(2026, 12, 17);
      log.ensureDay(day1, stats);
      final quest = QuestLog.dailyQuestsFor(day1).first;
      _bump(stats, quest.metric, quest.clampedTarget);
      expect(log.claimDaily(quest, stats), quest.rewardCoins);
      expect(log.isDailyClaimed(quest.id), isTrue);

      final day2 = DateTime(2026, 12, 18);
      log.ensureDay(day2, stats);
      expect(log.dailyDateKey, DailyChallenge.dateKey(day2));
      expect(log.claimedDaily, isEmpty);
      final quest2 = QuestLog.dailyQuestsFor(day2).first;
      expect(log.dailyProgress(quest2, stats), 0);
    });

    test('achievements derive progress from lifetime counters and snapshots', () {
      final log = QuestLog();
      final stats = MetaStats(totalKills: 10);
      final snap = ProgressSnapshot(
        stats: stats,
        equipmentOwned: 5,
        arenasUnlocked: 3,
        petsUnlocked: 2,
        talentsUnlocked: 6,
      );

      final firstBlood = allAchievements.firstWhere(
        (a) => a.id == 'ach_first_blood',
      );
      expect(log.achievementProgress(firstBlood, snap), 10);
      expect(log.canClaimAchievement(firstBlood, snap), isTrue);
      expect(log.claimAchievement(firstBlood, snap), firstBlood.rewardCoins);
      expect(log.claimAchievement(firstBlood, snap), 0);

      final collector = allAchievements.firstWhere(
        (a) => a.id == 'ach_equip_5',
      );
      expect(log.canClaimAchievement(collector, snap), isTrue);

      final arenaMaster = allAchievements.firstWhere(
        (a) => a.id == 'ach_arena_all',
      );
      expect(log.canClaimAchievement(arenaMaster, snap), isFalse);
      expect(log.achievementProgress(arenaMaster, snap), 3);

      final locked = allAchievements.firstWhere(
        (a) => a.id == 'ach_slayer_1000',
      );
      expect(log.achievementProgress(locked, snap), 10);
      expect(log.canClaimAchievement(locked, snap), isFalse);
      expect(log.claimAchievement(locked, snap), 0);

      expect(
        log.claimableAchievementCount(snap),
        allAchievements.where((a) => a.id != 'ach_first_blood').where(
          (a) => log.achievementProgress(a, snap) >= a.clampedTarget,
        ).length,
      );
    });

    test('QuestLog JSON round trip keeps baseline and claims', () {
      final log = QuestLog();
      final stats = MetaStats(totalKills: 5);
      log.ensureDay(DateTime(2026, 12, 17), stats);
      log.claimedAchievements.add('ach_first_blood');
      final copy = QuestLog.fromJson(log.toJson());
      expect(copy.dailyDateKey, log.dailyDateKey);
      expect(copy.dailyBaseline, log.dailyBaseline);
      expect(copy.claimedAchievements, log.claimedAchievements);
      expect(copy.claimedDaily, log.claimedDaily);
    });
  });

  group('daily challenge', () {
    test('forDate is deterministic and covers the template pool', () {
      final date = DateTime(2026, 12, 17);
      final a = DailyChallenge.forDate(date);
      final b = DailyChallenge.forDate(date);
      expect(a.id, b.id);
      expect(DailyChallenge.all.length, 7);
      final ids = <String>{};
      for (var i = 0; i < 7; i++) {
        ids.add(DailyChallenge.forDate(DateTime(2026, 12, 1 + i)).id);
      }
      expect(ids.length, 7);
      expect(DailyChallenge.dateKey(date), '2026-12-17');
      expect(
        DailyChallenge.dayNumber(DateTime(2026, 12, 18)),
        DailyChallenge.dayNumber(date) + 1,
      );
    });

    test('WavePlan applies challenge multipliers only when supplied', () {
      final base = WavePlan.forWave(3);
      final chaos = DailyChallenge.all.firstWhere((c) => c.id == 'chaos_tide');
      final boosted = WavePlan.forWave(3, challenge: chaos);
      expect(boosted.count, closeTo(base.count * 1.25, 1));
      expect(boosted.hpMul, base.hpMul);
      expect(boosted.speedMul, base.speedMul);

      final iron = DailyChallenge.all.firstWhere((c) => c.id == 'iron_will');
      final wave4 = WavePlan.forWave(4);
      final hardened = WavePlan.forWave(4, challenge: iron);
      expect(hardened.hpMul, closeTo(wave4.hpMul * 1.30, 1e-9));
      expect(hardened.damageMul, closeTo(wave4.damageMul, 1e-9));

      final night = DailyChallenge.all.firstWhere((c) => c.id == 'night_raid');
      final fast = WavePlan.forWave(4, challenge: night);
      expect(fast.speedMul, closeTo(WavePlan.forWave(4).speedMul * 1.20, 1e-9));
    });

    test('RunState toggle applies and removes challenge modifiers', () {
      final run = RunState(loadSaved: false);
      expect(run.activeChallenge, isNull);
      final baseDamage = run.attackDamage;
      final baseHp = run.maxHp;

      expect(run.setDailyChallengeEnabled(true), isTrue);
      final challenge = run.activeChallenge!;
      expect(run.setDailyChallengeEnabled(true), isFalse);
      expect(
        run.attackDamage,
        closeTo(baseDamage * challenge.playerDamageMul, 1e-9),
      );
      expect(run.maxHp, closeTo(baseHp * challenge.playerMaxHpMul, 1e-9));
      expect(run.hp, closeTo(run.maxHp, 1e-9));

      expect(run.setDailyChallengeEnabled(false), isTrue);
      expect(run.activeChallenge, isNull);
      expect(run.attackDamage, closeTo(baseDamage, 1e-9));
      expect(run.maxHp, closeTo(baseHp, 1e-9));
    });
  });

  group('run progression integration', () {
    test('death folds run counters, records and XP into lifetime stats', () {
      final run = RunState(loadSaved: false);
      run.startGame();
      run.beginWave(3);
      run.completeWaveLevelUp();
      run.addKill();
      run.addKill();
      run.addKill();
      run.addKill(isBoss: true);
      run.triggerUltimate();
      run.recordChestOpened();
      run.addEssence(20);
      final runCoins = run.runCoins;
      run.damagePlayer(9999);

      expect(run.gameOver, isTrue);
      expect(run.stats.totalKills, 4);
      expect(run.stats.totalBossKills, 1);
      expect(run.stats.totalUltimates, 1);
      expect(run.stats.totalChests, 1);
      expect(run.stats.totalRuns, 1);
      expect(run.stats.totalWins, 0);
      expect(run.stats.bestWave, 3);
      expect(run.stats.bestCombo, 4);
      expect(run.stats.totalEssence, 20);
      // 4*3 + 1*10 + 3*8 = 46 XP.
      expect(run.stats.totalXp, 46);
      expect(run.stats.accountLevel, 1);
      expect(run.lastCoinsAwarded, runCoins);
      expect(run.talents.coins, runCoins);
    });

    test('victory pays once and the daily challenge bonus only once a day', () {
      final run = RunState(loadSaved: false);
      run.setDailyChallengeEnabled(true);
      final challenge = run.activeChallenge!;
      run.startGame();
      run.beginWave(1);
      run.addKill();
      run.triggerVictory();

      final firstPayout = run.lastCoinsAwarded;
      expect(run.stats.totalRuns, 1);
      expect(run.stats.totalWins, 1);
      expect(run.dailyChallenge.claimedOn(DateTime.now()), isTrue);
      expect(
        firstPayout,
        run.runCoins + 25 + challenge.bonusCoins,
        reason: 'no account level yet (91 XP), so no level-up bonus',
      );
      expect(run.stats.totalXp, 91);

      // Calling victory again must not double-pay.
      run.triggerVictory();
      expect(run.lastCoinsAwarded, firstPayout);

      // Stage 2 is a fresh reward period: victory pays again, the daily bonus
      // does not, and the account levels up (91 + round(128 x stage-2 XP
      // multiplier 1.1) = 232 XP → level 2) for +20 coins.
      run.goToStage2();
      run.triggerVictory();
      expect(run.stats.totalRuns, 2);
      expect(run.stats.totalWins, 2);
      expect(run.stats.totalStage2Wins, 1);
      expect(run.stats.totalXp, 232);
      expect(run.stats.accountLevel, 2);
      expect(run.lastCoinsAwarded, 25 + MetaStats.levelUpReward);
    });

    test('claiming daily quests and achievements credits the coin wallet', () {
      final run = RunState(loadSaved: false);
      final quest = _completeFirstDailyQuest(run);
      expect(run.claimableCount, greaterThanOrEqualTo(1));

      final coinsBefore = run.talents.coins;
      final reward = run.claimDailyQuest(quest.id);
      expect(reward, quest.rewardCoins);
      expect(run.talents.coins, coinsBefore + reward);
      expect(run.claimDailyQuest(quest.id), 0);
      expect(run.claimDailyQuest('not_a_quest'), 0);

      run.stats.totalKills = 10;
      final beforeAch = run.talents.coins;
      final achReward = run.claimAchievement('ach_first_blood');
      expect(achReward, 20);
      expect(run.talents.coins, beforeAch + achReward);
      expect(run.claimAchievement('ach_first_blood'), 0);
      expect(run.claimAchievement('missing'), 0);
    });

    test('time glass relic shortens the ultimate cooldown', () {
      final run = RunState(loadSaved: false);
      final baseCooldown = run.effectiveUltimateCooldown;
      expect(baseCooldown, RunState.maxUltimateCooldown);

      final glass = allRelics.firstWhere((r) => r.id == 'time_glass');
      run.applyRelic(glass);
      expect(run.relics.ultimateCooldownMul, closeTo(0.80, 1e-9));
      expect(run.effectiveUltimateCooldown, closeTo(baseCooldown * 0.80, 1e-9));

      run.triggerUltimate();
      expect(run.ultimateCooldown, closeTo(baseCooldown * 0.80, 1e-9));
    });

    test('pet levels extend to 8 with evolution stages at 4 and 7', () {
      final pets = PetProgress();
      expect(petBlueprints[PetType.wolf]!.maxLevel, 8);
      expect(pets.evolutionStage(PetType.wolf), 0);
      expect(pets.evolutionLabel(PetType.wolf), 'أساسي');
      expect(pets.nextEvolutionLevel(PetType.wolf), 4);

      pets.levels[PetType.wolf] = 4;
      expect(pets.evolutionStage(PetType.wolf), 1);
      expect(pets.evolutionLabel(PetType.wolf), 'متطوّر');
      expect(pets.nextEvolutionLevel(PetType.wolf), 7);
      expect(
        pets.damageScale(PetType.wolf),
        closeTo(1.0 + 3 * 0.25 + 0.10, 1e-9),
      );

      pets.levels[PetType.wolf] = 7;
      expect(pets.evolutionStage(PetType.wolf), 2);
      expect(pets.evolutionLabel(PetType.wolf), 'أسطوري');
      expect(pets.nextEvolutionLevel(PetType.wolf), isNull);
      expect(pets.isMaxLevel(PetType.wolf), isFalse);

      pets.levels[PetType.wolf] = 8;
      expect(pets.isMaxLevel(PetType.wolf), isTrue);
      expect(pets.intervalScale(PetType.wolf), closeTo(0.55, 1e-9));
    });

    test('upgrading a pet can climb past the old level-5 cap', () {
      final run = RunState(loadSaved: false);
      run.talents.coins = 5000;
      run.pets.levels[PetType.wolf] = 5;
      expect(run.upgradePet(PetType.wolf), isTrue);
      expect(run.pets.levelOf(PetType.wolf), 6);
      expect(run.upgradePet(PetType.wolf), isTrue);
      expect(run.pets.levelOf(PetType.wolf), 7);
      expect(run.pets.evolutionStage(PetType.wolf), 2);
    });

    test('every hero owns 15 talents across five tiers', () {
      for (final hero in <String>['steve', 'alex', 'arthur']) {
        final talents = talentsForHero(hero);
        expect(talents.length, 15);
        expect(talents.map((t) => t.tier).toSet(), <int>{1, 2, 3, 4, 5});
        for (final branch in TalentBranch.values) {
          expect(
            talents.where((t) => t.branch == branch).length,
            5,
            reason: '$hero ${branch.name} should have 5 tiers',
          );
        }
      }
    });

    test('tier 5 requires four nodes in the branch and applies its bonus', () {
      final progress = TalentProgress(coins: 5000);
      final tier5 = allTalents.firstWhere((t) => t.id == 'steve_blade_5');
      expect(progress.isAvailable(tier5), isFalse);
      expect(progress.unlock(tier5), isFalse);

      for (var tier = 1; tier <= 4; tier++) {
        final node = allTalents.firstWhere(
          (t) => t.id == 'steve_blade_$tier',
        );
        expect(progress.unlock(node), isTrue);
      }
      expect(progress.isAvailable(tier5), isTrue);
      final damageBefore = progress.damageFlatFor('steve');
      expect(progress.unlock(tier5), isTrue);
      expect(progress.damageFlatFor('steve'), damageBefore + 14);
      expect(progress.damagePctFor('steve'), greaterThan(0));
    });

    test('tier 5 ultimate cooldown talent feeds RunState', () {
      final progress = TalentProgress(coins: 5000);
      for (final talent in talentsForHero('alex').where(
        (t) => t.branch == TalentBranch.guardian,
      )) {
        expect(progress.unlock(talent), isTrue);
      }
      final run = RunState(loadSaved: false)
        ..talents = progress
        ..selectHero(
          availableHeroes.firstWhere((h) => h.id == 'alex'),
        );
      final mul = progress.ultimateCooldownMulFor('alex');
      expect(mul, lessThan(1));
      expect(
        run.effectiveUltimateCooldown,
        closeTo(RunState.maxUltimateCooldown * mul, 1e-9),
      );
    });
  });

  group('meta persistence (schema v5)', () {
    test('LocalSaveDataSource round-trips stats, quests and challenge', () async {
      final data = LocalSaveDataSource();
      final stats = MetaStats(totalKills: 12, totalXp: 150, bestWave: 6);
      final quests = QuestLog();
      quests.ensureDay(DateTime(2026, 12, 17), stats);
      quests.claimedAchievements.add('ach_first_blood');
      final daily = DailyChallengeState(enabled: true, lastClaimedDate: '2026-12-17');

      await data.saveMetaData(stats: stats, quests: quests, dailyChallenge: daily);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('save_version'), 5);
      expect(prefs.getString('meta_stats'), isNotNull);
      expect(prefs.getString('quest_log'), isNotNull);
      expect(prefs.getString('daily_challenge'), isNotNull);

      final loaded = await data.loadMetaData();
      expect(loaded.stats.totalKills, 12);
      expect(loaded.stats.totalXp, 150);
      expect(loaded.stats.bestWave, 6);
      expect(loaded.quests.dailyDateKey, '2026-12-17');
      expect(loaded.quests.claimedAchievements, contains('ach_first_blood'));
      expect(loaded.dailyChallenge.enabled, isTrue);
      expect(loaded.dailyChallenge.lastClaimedDate, '2026-12-17');
    });

    test('SaveManager.loadAll surfaces meta progression', () async {
      final stats = MetaStats(totalKills: 3, totalXp: 40);
      final quests = QuestLog();
      final daily = DailyChallengeState(enabled: true);
      await SaveManager.saveMetaData(
        stats: stats,
        quests: quests,
        dailyChallenge: daily,
      );

      final loaded = await SaveManager.loadAll();
      expect(loaded.stats.totalKills, 3);
      expect(loaded.stats.totalXp, 40);
      expect(loaded.quests, isA<QuestLog>());
      expect(loaded.dailyChallenge.enabled, isTrue);
    });

    test('missing v5 keys fall back to safe defaults', () async {
      final data = LocalSaveDataSource();
      final loaded = await data.loadMetaData();
      expect(loaded.stats.totalKills, 0);
      expect(loaded.stats.accountLevel, 1);
      expect(loaded.quests.dailyDateKey, isNull);
      expect(loaded.dailyChallenge.enabled, isFalse);
    });
  });

  group('progress screen', () {
    testWidgets('renders daily quests, stats and toggles the challenge', (
      tester,
    ) async {
      final run = RunState(loadSaved: false)..stats.totalKills = 42;
      final today = DateTime.now();
      final challenge = DailyChallenge.forDate(today);
      final quest = QuestLog.dailyQuestsFor(today).first;

      await _pump(tester, ProgressScreen(run: run), const Size(1280, 720));

      expect(find.text('التقدم والمهام'), findsOneWidget);
      expect(find.text('تحدي اليوم: ${challenge.name}'), findsOneWidget);
      expect(
        find.byKey(ValueKey<String>('daily_quest_${quest.id}')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('daily_challenge_toggle')),
      );
      await tester.pump();
      expect(run.dailyChallenge.enabled, isTrue);

      await tester.tap(find.byKey(const ValueKey<String>('progress_tab_stats')));
      await tester.pump();
      expect(find.text('إجمالي القتلات'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('claiming a completed daily quest credits coins', (
      tester,
    ) async {
      final run = RunState(loadSaved: false);
      final quest = _completeFirstDailyQuest(run);
      final coinsBefore = run.talents.coins;

      await _pump(tester, ProgressScreen(run: run), const Size(1280, 720));
      await tester.tap(
        find.byKey(ValueKey<String>('claim_daily_${quest.id}')),
      );
      await tester.pump();

      expect(run.talents.coins, coinsBefore + quest.rewardCoins);
      expect(find.text('تم الاستلام'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('achievements tab shows and claims completed achievements', (
      tester,
    ) async {
      final run = RunState(loadSaved: false);
      run.stats.totalKills = 10;

      await _pump(tester, ProgressScreen(run: run), const Size(1280, 720));
      await tester.tap(
        find.byKey(const ValueKey<String>('progress_tab_achievements')),
      );
      await tester.pump();

      expect(
        find.byKey(const ValueKey<String>('achievement_ach_first_blood')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('claim_achievement_ach_first_blood')),
      );
      await tester.pump();

      expect(run.talents.coins, 20);
      expect(
        run.quests.isAchievementClaimed('ach_first_blood'),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('progress screen fits a phone-sized layout', (tester) async {
      final run = RunState(loadSaved: false);
      await _pump(tester, ProgressScreen(run: run), const Size(390, 844));
      expect(find.text('التقدم والمهام'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('progress_tab_achievements')),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('main menu progression entry points', () {
    testWidgets('menu shows the progress button and challenge chip', (
      tester,
    ) async {
      final run = RunState(loadSaved: false);
      var opened = 0;
      await _pump(
        tester,
        MainMenuScreen(run: run, onStart: () {}, onProgress: () => opened++),
        const Size(1280, 720),
      );

      expect(find.textContaining('التقدم والمهام'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('daily_challenge_chip')),
        findsOneWidget,
      );
      expect(run.dailyChallenge.enabled, isFalse);

      await tester.tap(
        find.byKey(const ValueKey<String>('daily_challenge_chip')),
      );
      await tester.pump();
      expect(run.dailyChallenge.enabled, isTrue);

      await tester.tap(find.textContaining('التقدم والمهام'));
      await tester.pump();
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
