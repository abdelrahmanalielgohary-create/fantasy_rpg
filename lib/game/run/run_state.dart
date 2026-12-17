import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/meta_stats.dart';
import '../../core/pets.dart';
import '../../core/quests.dart';
import '../../core/save_manager.dart';
import '../../core/save_storage.dart';
import '../../core/talents.dart';
import '../../core/hero.dart';
import '../combat/combo_manager.dart';
import '../combat/relic_system.dart';
import '../equipment/equipment.dart';
import '../progression/abilities.dart';
import '../progression/upgrade.dart';
import '../world/arena.dart';
import 'stages.dart';

/// Difficulty controls **enemy quantity only**.
///
/// Easy keeps the spawn pressure of the old "Hell" setting, Medium is 3x Easy
/// and Hell is 9x Easy. HP, damage, speed, boss stats, drop rates and rewards
/// are deliberately untouched by this enum.
enum WaveDensity {
  easy,
  medium,
  hell;

  /// Quantity baseline inherited from the old Hell setting.
  static const double legacyHellBaseline = 1.9;

  String get label => switch (this) {
    WaveDensity.easy => 'سهل',
    WaveDensity.medium => 'متوسط',
    WaveDensity.hell => 'جحيم',
  };

  /// 1 / 3 / 9 relative to Easy.
  int get countScale => switch (this) {
    WaveDensity.easy => 1,
    WaveDensity.medium => 3,
    WaveDensity.hell => 9,
  };

  /// Absolute multiplier applied once to wave quantities.
  double get enemyMultiplier => legacyHellBaseline * countScale;

  /// Coins per kill stay at the Easy baseline; difficulty never multiplies
  /// rewards (more enemies already means more kills and thus more coins).
  double get coinMultiplier => 1.5;

  /// Reads both the new ids and the legacy normal/intense/hell names.
  static WaveDensity fromId(String id) => switch (id) {
    'normal' => WaveDensity.easy,
    'intense' => WaveDensity.medium,
    _ => WaveDensity.values.firstWhere(
      (d) => d.name == id,
      orElse: () => WaveDensity.easy,
    ),
  };
}

/// Everything that belongs to *one run*: health, level, xp, wave, coins,
/// cards already taken and the draft currently waiting for the player.
class RunState extends ChangeNotifier {
  RunState({bool loadSaved = true}) {
    if (loadSaved) loadSavedProgress();
  }

  static const double baseMaxHp = 100;
  static const int baseDamage = 14;
  static const int milestoneEvery = 5;

  HeroBlueprint _selectedHero = availableHeroes.first;
  int _stage = 1;
  int _unlockedStage = 1;
  int _selectedStage = 1;
  WaveDensity _waveDensity = WaveDensity.easy;

  double _hp = 100;
  int _level = 1;
  int _xp = 0;
  int _wave = 0;
  int _kills = 0;
  int _runCoins = 0;
  double _coinRemainder = 0;
  int _totalEssence = 0;
  int _pendingLevelUps = 0;
  int _waveTotalEnemies = 1;
  int _waveKilledEnemies = 0;
  bool _gameOver = false;
  bool _gameWon = false;
  bool _hasStarted = false;
  bool _isPaused = false;
  double _ultimateCooldown = 0;
  DraftOffer? _draft;
  StatMods _mods = StatMods.zero;
  final Map<String, int> _taken = <String, int>{};
  final Map<AbilityKind, int> _abilities = <AbilityKind, int>{};

  // Temporary buff granted by the Wolf companion skill ("عواء الصياد").
  double _petAttackSpeedBuff = 0;
  double _petBuffTimer = 0;

  /// Kill streak + multiplier.
  final ComboManager combo = ComboManager();

  /// Boss-drop passives collected this run.
  final RelicSystem relics = RelicSystem();

  /// Permanent per-hero talent tree + shared coin wallet.
  TalentProgress talents = TalentProgress();

  /// Permanent pet unlocks, levels, and active companion.
  PetProgress pets = PetProgress();

  /// Permanent equipment collection and loadout (weapons / armor / charms).
  EquipmentLoadout loadout = EquipmentLoadout.starter();

  /// Lifetime counters, daily quests and the optional daily challenge.
  MetaStats stats = MetaStats();
  QuestLog quests = QuestLog();
  DailyChallengeState dailyChallenge = DailyChallengeState();

  final math.Random _lootRandom = math.Random();
  String? _lootToast;
  double _lootToastTimer = 0;

  // Per-run counters folded into [stats] at payout. The "at last payout"
  // mirrors keep Stage 1 → Stage 2 payouts from double-counting.
  int _bossKills = 0;
  int _ultimatesUsed = 0;
  int _chestsOpened = 0;
  int _equipmentFound = 0;
  int _bossKillsAtLastPayout = 0;
  int _ultimatesAtLastPayout = 0;
  int _chestsAtLastPayout = 0;
  int _equipmentAtLastPayout = 0;
  int _essenceAtLastPayout = 0;

  // Equipment budget for the current stage payout period. Stage loot tables
  // cap these so one stage can never hand out most of the collection.
  int _lootDrops = 0;
  int _bossLootDrops = 0;

  int bestWave = 0;
  int bestKills = 0;
  int _lastCoinsAwarded = 0;
  int _killsAtLastPayout = 0;
  double _xpGainAccumulator = 0;
  double _tickNotifyAccumulator = 0;
  bool _disposed = false;

  /// Continuous per-frame systems (regen, ultimate cooldown) only wake the UI
  /// tree at ~20 Hz instead of every frame; state transitions still notify
  /// immediately. Keeps the HUD and overlay stack from rebuilding 60x/second.
  static const double _tickNotifyInterval = 0.05;

  void _notifyTick(double dt, {bool force = false}) {
    _tickNotifyAccumulator += dt;
    if (force || _tickNotifyAccumulator >= _tickNotifyInterval) {
      _tickNotifyAccumulator = 0;
      notifyListeners();
    }
  }

  /// Guards end-of-run rewards so they are paid exactly once.
  bool _rewardsPaid = false;

  int get lastCoinsAwarded => _lastCoinsAwarded;
  ComboManager get comboManager => combo;

  HeroBlueprint get selectedHero => _selectedHero;
  String get _heroId => _selectedHero.id;
  int get stage => _stage;
  int get unlockedStage => _unlockedStage;
  int get selectedStage => _selectedStage;
  WaveDensity get waveDensity => _waveDensity;

  void loadSavedProgress() {
    SaveManager.loadAll().then((data) {
      // The save loads asynchronously; if the player already jumped into a run
      // before it resolved we must not clobber the live run (HP, hero, stage).
      if (_disposed || _hasStarted) return;
      _unlockedStage = data.unlockedStage.clamp(1, StageCatalog.count).toInt();
      // Legacy saves unlocked arenas with coins; those purchases now map to
      // the stages that use the same maps so nobody loses content. The arena
      // that was selected counts as unlocked by definition.
      for (final arenaId in <String>{...data.unlockedArenas, data.arenaId}) {
        final stage = StageCatalog.tryForArena(arenaId);
        if (stage != null && stage.number > _unlockedStage) {
          _unlockedStage = stage.number;
        }
      }
      var selected = data.selectedStage.clamp(1, _unlockedStage).toInt();
      if (selected <= 1) {
        final arenaStage = StageCatalog.tryForArena(data.arenaId);
        if (arenaStage != null && arenaStage.number <= _unlockedStage) {
          selected = arenaStage.number;
        }
      }
      _selectedStage = selected;
      _stage = selected;
      _waveDensity = WaveDensity.fromId(data.waveDensity);

      final hero = availableHeroes.firstWhere(
        (h) => h.id == data.heroId,
        orElse: () => availableHeroes.first,
      );
      _selectedHero = hero;
      talents = data.talents;
      pets = data.pets;
      loadout = data.equipment;
      stats = data.stats;
      quests = data.quests;
      dailyChallenge = data.dailyChallenge;
      quests.ensureDay(DateTime.now(), stats);
      _hp = maxHp;
      bestWave = data.bestWave;
      bestKills = data.bestKills;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void selectStage(int s) {
    if (s < 1 || s > _unlockedStage || s > StageCatalog.count) return;
    if (_selectedStage == s && _stage == s) return;
    _selectedStage = s;
    _stage = s;
    SaveStorage.saveSelectedStage(s);
    notifyListeners();
  }

  void selectWaveDensity(WaveDensity density) {
    _waveDensity = density;
    SaveManager.saveWaveDensity(density.name);
    notifyListeners();
  }

  // --- Stages --------------------------------------------------------------

  /// Stage of the live run (drives map, waves and loot).
  StageDefinition get currentStage => StageCatalog.forNumber(_stage);

  /// Stage highlighted in the menu.
  StageDefinition get selectedStageDefinition =>
      StageCatalog.forNumber(_selectedStage);

  /// The map is a property of the stage: there is no independent map picker.
  ArenaDefinition get selectedArena => selectedStageDefinition.arena;

  bool get hasNextStage => _stage < StageCatalog.count;

  Set<String> get unlockedArenas => <String>{
    for (final stage in StageCatalog.all)
      if (stage.number <= _unlockedStage) stage.arenaId,
  };

  bool isArenaUnlocked(String id) =>
      StageCatalog.forArena(id).number <= _unlockedStage;

  /// Unlocks stages up to [stage] (clamped to the catalog).
  void unlockStage(int stage) {
    final capped = stage.clamp(1, StageCatalog.count).toInt();
    if (capped <= _unlockedStage) return;
    _unlockedStage = capped;
    SaveStorage.saveUnlockedStage(capped);
    notifyListeners();
  }

  void unlockNextStage() => unlockStage(_stage + 1);

  double get hp => _hp;
  int get level => _level;
  int get xp => _xp;
  int get wave => _wave;
  int get kills => _kills;
  int get runCoins => _runCoins;
  int get walletCoins => talents.coins;
  int get totalEssence => _totalEssence;
  int get pendingLevelUps => _pendingLevelUps;
  bool get gameOver => _gameOver;
  bool get gameWon => _gameWon;
  bool get hasStarted => _hasStarted;
  bool get isPaused => _isPaused;

  void pause() {
    _isPaused = true;
    notifyListeners();
  }

  void resume() {
    _isPaused = false;
    notifyListeners();
  }

  double get ultimateCooldown => _ultimateCooldown;
  static const double maxUltimateCooldown = 4.5;
  double get effectiveUltimateCooldown =>
      maxUltimateCooldown *
      talents.ultimateCooldownMulFor(_heroId) *
      relics.ultimateCooldownMul;
  bool get canUseUltimate => _ultimateCooldown <= 0;

  void selectHero(HeroBlueprint hero) {
    _selectedHero = hero;
    _hp = maxHp;
    SaveStorage.saveSelectedHero(hero.id);
    notifyListeners();
  }

  /// Called by the skill tree after a purchase or hero switch.
  void talentsChanged() {
    _hp = math.min(_hp, maxHp);
    notifyListeners();
  }

  // --- Meta progression: stats, quests, achievements, daily challenge -----

  /// Today's active modifier, or null when the challenge is switched off.
  DailyChallenge? get activeChallenge =>
      dailyChallenge.enabled ? DailyChallenge.forDate(DateTime.now()) : null;

  ProgressSnapshot get progressSnapshot => ProgressSnapshot(
    stats: stats,
    equipmentOwned: loadout.owned.length,
    arenasUnlocked: _unlockedStage,
    petsUnlocked: pets.unlocked.length,
    talentsUnlocked: talents.unlockedByHero.values.fold<int>(
      0,
      (sum, ids) => sum + ids.length,
    ),
  );

  int get accountLevel => stats.accountLevel;

  /// Makes sure the daily quest board matches today's date.
  void ensureDailyQuests() => quests.ensureDay(DateTime.now(), stats);

  /// Number of daily quests + achievements ready to be claimed (menu badge).
  int get claimableCount {
    ensureDailyQuests();
    return quests.claimableDailyCount(stats, DateTime.now()) +
        quests.claimableAchievementCount(progressSnapshot);
  }

  /// Turns the offline daily challenge on/off and persists the choice.
  bool setDailyChallengeEnabled(bool enabled) {
    if (dailyChallenge.enabled == enabled) return false;
    dailyChallenge.enabled = enabled;
    if (!_hasStarted) _hp = maxHp;
    SaveManager.saveMetaData(
      stats: stats,
      quests: quests,
      dailyChallenge: dailyChallenge,
    );
    notifyListeners();
    return true;
  }

  /// Claims a completed daily quest. Returns the coin reward (0 if not ready).
  int claimDailyQuest(String id) {
    final now = DateTime.now();
    quests.ensureDay(now, stats);
    QuestDefinition? quest;
    for (final q in QuestLog.dailyQuestsFor(now)) {
      if (q.id == id) {
        quest = q;
        break;
      }
    }
    if (quest == null) return 0;
    final reward = quests.claimDaily(quest, stats);
    if (reward <= 0) return 0;
    talents.coins += reward;
    SaveManager.saveTalents(talents);
    SaveManager.saveMetaData(
      stats: stats,
      quests: quests,
      dailyChallenge: dailyChallenge,
    );
    notifyListeners();
    return reward;
  }

  /// Claims a completed achievement. Returns the coin reward (0 if not ready).
  int claimAchievement(String id) {
    QuestDefinition? achievement;
    for (final a in allAchievements) {
      if (a.id == id) {
        achievement = a;
        break;
      }
    }
    if (achievement == null) return 0;
    final reward = quests.claimAchievement(achievement, progressSnapshot);
    if (reward <= 0) return 0;
    talents.coins += reward;
    SaveManager.saveTalents(talents);
    SaveManager.saveMetaData(
      stats: stats,
      quests: quests,
      dailyChallenge: dailyChallenge,
    );
    notifyListeners();
    return reward;
  }

  void recordChestOpened() {
    _chestsOpened++;
    notifyListeners();
  }

  // --- Pet sanctuary -------------------------------------------------------

  /// Unlocks [type] for the shared coin wallet and equips it right away.
  /// Returns false when it is already owned or the wallet is short.
  bool buyPet(PetType type) {
    final blueprint = petBlueprints[type]!;
    if (pets.isUnlocked(type)) return false;
    if (talents.coins < blueprint.unlockCost) return false;

    talents.coins -= blueprint.unlockCost;
    pets.unlocked.add(type);
    pets.levels.putIfAbsent(type, () => 1);
    pets.selected = type;
    _persistPets();
    notifyListeners();
    return true;
  }

  /// Spends coins on the next companion level.
  bool upgradePet(PetType type) {
    if (!pets.isUnlocked(type) || pets.isMaxLevel(type)) return false;
    final cost = pets.upgradeCost(type);
    if (talents.coins < cost) return false;

    talents.coins -= cost;
    pets.levels[type] = pets.levelOf(type) + 1;
    _persistPets();
    notifyListeners();
    return true;
  }

  /// Equips an already unlocked companion.
  bool selectPet(PetType type) {
    if (!pets.select(type)) return false;
    SaveManager.savePets(pets);
    notifyListeners();
    return true;
  }

  void _persistPets() {
    SaveManager.saveTalents(talents);
    SaveManager.savePets(pets);
  }

  /// Continues the same run on stage [n] (used by the victory screen).
  ///
  /// Stage 1 already paid out, so the new stage is a fresh reward period: its
  /// victory/death banks a second payout instead of being swallowed by the
  /// "rewards paid once" guard.
  void goToStage(int n) {
    final target = n.clamp(1, StageCatalog.count).toInt();
    _stage = target;
    _selectedStage = target;
    _unlockedStage = math.max(_unlockedStage, target);
    SaveStorage.saveUnlockedStage(_unlockedStage);
    SaveStorage.saveSelectedStage(target);
    _gameOver = false;
    _gameWon = false;
    _rewardsPaid = false;
    _lastCoinsAwarded = 0;
    _runCoins = 0;
    _coinRemainder = 0;
    _lootDrops = 0;
    _bossLootDrops = 0;
    combo.reset();
    notifyListeners();
  }

  void goToStage2() => goToStage(2);

  void goToNextStage() => goToStage(_stage + 1);

  void startGame() {
    _hasStarted = true;
    notifyListeners();
  }

  void triggerVictory() {
    _gameWon = true;
    if (_stage < StageCatalog.count) {
      _unlockedStage = math.max(_unlockedStage, _stage + 1);
      SaveStorage.saveUnlockedStage(_unlockedStage);
    }
    _payRewards(won: true);
    notifyListeners();
  }

  void tickUltimate(double dt) {
    if (_ultimateCooldown > 0) {
      _ultimateCooldown = math.max(0, _ultimateCooldown - dt);
      _notifyTick(dt, force: _ultimateCooldown <= 0);
    }
  }

  void triggerUltimate() {
    _ultimateCooldown = effectiveUltimateCooldown;
    _ultimatesUsed++;
    notifyListeners();
  }

  DraftOffer? get draft => _draft;
  StatMods get mods => _mods;

  /// Stat modifiers contributed by the currently equipped items.
  StatMods get equipmentMods => loadout.mods;

  /// Cards + relics + equipment. Every derived stat reads this so gear is
  /// never forgotten by one formula while working in another.
  StatMods get totalMods => _mods + equipmentMods;

  Map<String, int> get taken => Map.unmodifiable(_taken);
  Map<AbilityKind, int> get abilities => Map.unmodifiable(_abilities);

  bool has(AbilityKind ability) => (_abilities[ability] ?? 0) > 0;

  int stacks(AbilityKind ability) => _abilities[ability] ?? 0;

  // --- Derived ability tuning ---------------------------------------------

  /// Extra enemies a lightning chain can jump to.
  int get chainJumps => has(AbilityKind.storm) ? 3 : 1;

  double get chainDamageFactor => 0.6;

  double get burnDps => attackDamage * (has(AbilityKind.inferno) ? 0.8 : 0.4);

  double get burnDuration => 2.5;

  double get slowFactor => 0.55;

  double get slowDuration => 1.6;

  /// Slowed enemies take extra damage once `shatter` is unlocked.
  double get shatterBonus => has(AbilityKind.shatter) ? 1.3 : 1.0;

  double get thornsDamage => attackDamage * 1.2;

  /// Seconds between star shard shots.
  double get seekerInterval => has(AbilityKind.storm) ? 0.7 : 1.3;

  int get orbitBlades => (stacks(AbilityKind.orbit)).clamp(0, 3);

  int get novaEvery => 5;

  double get maxHp {
    final flat =
        _selectedHero.baseHp + talents.hpFlatFor(_heroId) + totalMods.maxHpFlat;
    final challengeMul = activeChallenge?.playerMaxHpMul ?? 1.0;
    return math.max(
      1,
      flat * (1 + talents.hpPctFor(_heroId)) * challengeMul,
    );
  }

  double get hpFraction => maxHp <= 0 ? 0 : (_hp / maxHp).clamp(0.0, 1.0);
  int get xpToNext => _waveTotalEnemies;
  double get xpFraction => _waveTotalEnemies <= 0
      ? 0
      : (_waveKilledEnemies / _waveTotalEnemies).clamp(0.0, 1.0);
  bool get isDrafting => _draft != null;

  // --- Weapons & equipment -------------------------------------------------

  /// Hero identity: the weapon class each hero is trained with.
  static const Map<String, WeaponClass> heroWeaponAffinity = {
    'steve': WeaponClass.sword,
    'alex': WeaponClass.staff,
    'arthur': WeaponClass.spear,
  };

  WeaponClass get weaponClass => loadout.weaponClass;

  WeaponClass? get preferredWeapon => heroWeaponAffinity[_heroId];

  /// True when the equipped weapon matches the hero's fighting style.
  bool get weaponAffinityActive => weaponClass == preferredWeapon;

  double get weaponAffinityMul => weaponAffinityActive ? 1.12 : 1.0;

  /// Ultimate damage/radius multiplier: combo tier + weapon rarity.
  double get ultimatePower =>
      1 + combo.tier * 0.12 + loadout.weapon.rarity.index * 0.08;

  String? get lootToast => _lootToast;
  double get lootToastRemaining => _lootToastTimer;

  void showLootToast(String message) {
    _lootToast = message;
    _lootToastTimer = 2.6;
    notifyListeners();
  }

  /// Equips an owned item and persists the loadout. Returns false if locked.
  bool equipItem(String id) {
    if (!loadout.equip(id)) return false;
    SaveManager.saveEquipment(loadout);
    if (!_hasStarted) _hp = maxHp;
    notifyListeners();
    return true;
  }

  /// True while the current stage's loot budget still allows a drop.
  bool canDropEquipment({required bool boss}) {
    final loot = currentStage.loot;
    final used = boss ? _bossLootDrops : _lootDrops;
    return used < loot.maxDropsFor(boss: boss);
  }

  /// Rolls an equipment drop for the collection, respecting the stage's loot
  /// table and per-stage budget. When the budget or the stage pool is
  /// exhausted the drop converts into coins instead of being wasted.
  EquipmentItem? grantRandomEquipment({bool boss = false}) {
    final stage = currentStage;
    final loot = stage.loot;
    final coins = boss ? 30 : 8;

    if (!canDropEquipment(boss: boss)) {
      addBonusCoins(coins);
      showLootToast('وصلت لحد عتاد المرحلة · +$coins عملة');
      return null;
    }

    final item = EquipmentCatalog.rollDrop(
      _lootRandom,
      loadout,
      boss: boss,
      stage: stage.number,
      weights: boss ? loot.bossWeights : loot.normalWeights,
    );
    if (item == null) {
      addBonusCoins(coins);
      showLootToast('كل عتاد المرحلة مكتمل · +$coins عملة');
      return null;
    }
    if (boss) {
      _bossLootDrops++;
    } else {
      _lootDrops++;
    }
    loadout.grant(item.id);
    _equipmentFound++;
    SaveManager.saveEquipment(loadout);
    showLootToast('حصلت على: ${item.name}');
    return item;
  }

  /// Final damage per hit, after cards, hero talents, relics, combo, weapon
  /// class, hero weapon affinity and the daily challenge modifier.
  double get attackDamage =>
      (_selectedHero.baseDamage + talents.damageFlatFor(_heroId)) *
      (1 + talents.damagePctFor(_heroId) + totalMods.damagePct) *
      combo.multiplier *
      weaponClass.damageMul *
      weaponAffinityMul *
      (activeChallenge?.playerDamageMul ?? 1.0);

  /// Seconds between attacks (attack speed + hero talents + pet howl buff +
  /// weapon class + a small combo-tier speed bonus).
  double get attackInterval =>
      0.42 *
      weaponClass.intervalMul /
      (1 +
          totalMods.attackSpeedPct +
          talents.attackSpeedPctFor(_heroId) +
          _petAttackSpeedBuff +
          combo.tier * 0.05);

  double get moveSpeed =>
      (_selectedHero.baseSpeed + talents.speedFlatFor(_heroId)) *
      (1 + totalMods.moveSpeedPct);

  /// Seconds between dodges, shortened by hero talents and relics.
  double get dodgeCooldown =>
      1.15 * talents.dodgeCooldownMulFor(_heroId) * relics.dodgeCooldownMul;

  double get attackRange =>
      62 * weaponClass.reachMul * (1 + totalMods.rangePct);

  double get critChance =>
      (totalMods.critChance +
              talents.critChanceFor(_heroId) +
              pets.passiveCritBonus)
          .clamp(0.0, 1.0);

  // --- Pet buffs -----------------------------------------------------------

  void applyPetAttackSpeedBuff(double bonus, double duration) {
    _petAttackSpeedBuff = math.max(_petAttackSpeedBuff, bonus);
    _petBuffTimer = math.max(_petBuffTimer, duration);
  }

  // --- Wave / level lifecycle ---------------------------------------------

  void beginWave(int wave) {
    _wave = wave;
    notifyListeners();
  }

  /// Grants 1 coin multiplied by the active combo multiplier (accumulated
  /// fractionally so even early combo streaks pay out), plus a boss bonus.
  void addKill({bool isBoss = false}) {
    _kills++;
    if (isBoss) _bossKills++;
    combo.registerKill();
    final challengeCoinMul = activeChallenge?.coinMul ?? 1.0;
    final stageCoinMul = currentStage.coinMul;
    _coinRemainder +=
        1.0 *
        combo.multiplier *
        _waveDensity.coinMultiplier *
        stageCoinMul *
        challengeCoinMul;
    final whole = _coinRemainder.floor();
    if (whole > 0) {
      _coinRemainder -= whole;
      _runCoins += whole;
    }
    if (isBoss) {
      _runCoins += (15 * stageCoinMul * challengeCoinMul).round();
    }
    notifyListeners();
  }

  void addBonusCoins(int amount) {
    if (_gameOver || _gameWon || amount <= 0) return;
    _runCoins += amount;
    notifyListeners();
  }

  /// Advances the combo window and pet buff timers.
  void tickCombat(double dt) {
    var dirty = false;
    if (combo.isActive) {
      combo.tick(dt);
      if (!combo.isActive) dirty = true;
    }
    if (_petBuffTimer > 0) {
      _petBuffTimer -= dt;
      if (_petBuffTimer <= 0) {
        _petBuffTimer = 0;
        _petAttackSpeedBuff = 0;
        dirty = true;
      }
    }
    if (_lootToastTimer > 0) {
      _lootToastTimer -= dt;
      if (_lootToastTimer <= 0) {
        _lootToastTimer = 0;
        _lootToast = null;
        dirty = true;
      }
    }
    if (dirty) notifyListeners();
  }

  /// Folds a boss relic into the run's modifiers.
  void applyRelic(Relic relic) {
    if (relics.has(relic.id)) return;
    final maxBefore = maxHp;
    relics.add(relic);
    _mods = _mods + relic.mods;
    final gained = maxHp - maxBefore;
    if (gained > 0) _hp = math.min(maxHp, _hp + gained);
    _hp = math.min(_hp, maxHp);
    notifyListeners();
  }

  /// Banks whatever the current run earned before the player quits/restarts
  /// from the pause menu. Death and victory already paid, so the guard inside
  /// [_payRewards] keeps this from double-paying.
  void abandonRun() {
    if (!_hasStarted || _gameOver || _gameWon) return;
    _payRewards(won: false);
  }

  /// Pays end-of-run rewards (coins, records, lifetime stats, daily bonus and
  /// account level-up rewards) exactly once per reward period.
  void _payRewards({required bool won}) {
    if (_rewardsPaid) return;
    _rewardsPaid = true;

    final now = DateTime.now();
    quests.ensureDay(now, stats);
    final challenge = activeChallenge;
    var dailyBonus = 0;
    if (challenge != null && !dailyChallenge.claimedOn(now)) {
      dailyBonus = challenge.bonusCoins;
      dailyChallenge.markClaimed(now);
    }

    // Lifetime counters are stored additively, so only fold in what was
    // earned since the previous payout (Stage 1 → Stage 2 keeps counters).
    final killDelta = math.max(0, _kills - _killsAtLastPayout);
    final bossDelta = math.max(0, _bossKills - _bossKillsAtLastPayout);
    final ultDelta = math.max(0, _ultimatesUsed - _ultimatesAtLastPayout);
    final chestDelta = math.max(0, _chestsOpened - _chestsAtLastPayout);
    final essenceDelta = math.max(0, _totalEssence - _essenceAtLastPayout);
    final equipDelta = math.max(0, _equipmentFound - _equipmentAtLastPayout);
    final levelsGained = stats.addRun(
      kills: killDelta,
      bossKills: bossDelta,
      wave: _wave,
      bestCombo: combo.bestCount,
      ultimates: ultDelta,
      chests: chestDelta,
      coinsEarned: _runCoins,
      essence: essenceDelta,
      equipmentFound: equipDelta,
      won: won,
      stage: _stage,
      xpMul: currentStage.xpMul,
    );
    _killsAtLastPayout = _kills;
    _bossKillsAtLastPayout = _bossKills;
    _ultimatesAtLastPayout = _ultimatesUsed;
    _chestsAtLastPayout = _chestsOpened;
    _essenceAtLastPayout = _totalEssence;
    _equipmentAtLastPayout = _equipmentFound;

    final victoryBonus = won ? 25 : 0;
    final levelBonus = levelsGained * MetaStats.levelUpReward;
    final totalEarned = _runCoins + victoryBonus + dailyBonus + levelBonus;
    _lastCoinsAwarded = totalEarned;
    talents.coins += totalEarned;

    bestWave = math.max(bestWave, _wave);
    bestKills = math.max(bestKills, _kills);
    SaveManager.recordRun(wave: _wave, kills: _kills);
    SaveManager.saveTalents(talents);
    SaveManager.saveMetaData(
      stats: stats,
      quests: quests,
      dailyChallenge: dailyChallenge,
    );
    if (killDelta > 0) {
      SaveStorage.saveTotalKills(killDelta);
    }
  }

  void startWaveProgress(int total) {
    _waveTotalEnemies = math.max(1, total);
    _waveKilledEnemies = 0;
    _xp = 0;
    notifyListeners();
  }

  void recordWaveKill() {
    if (_waveKilledEnemies < _waveTotalEnemies) {
      _waveKilledEnemies++;
      _xp = _waveKilledEnemies;
      notifyListeners();
    }
  }

  /// Called when an essence orb reaches the player.
  void addEssence(int amount, {bool fromKill = true}) {
    if (_gameOver) return;
    final scaled = math.max(1, (amount * (1 + totalMods.xpGainPct)).round());
    _totalEssence += scaled;
    if (fromKill) {
      recordWaveKill();
    } else {
      notifyListeners();
    }
  }

  /// Adds progress toward a bonus level-up.
  void addBonusXpProgress(double fraction) {
    if (_gameOver || _gameWon || fraction <= 0) return;
    _xpGainAccumulator += fraction;
    notifyListeners();
  }

  void completeWaveLevelUp() {
    if (_gameOver || _gameWon) return;
    _waveKilledEnemies = _waveTotalEnemies;
    _level++;
    _pendingLevelUps++;
    _xp = 0;
    _xpGainAccumulator += totalMods.xpGainPct;
    while (_xpGainAccumulator >= 1.0) {
      _xpGainAccumulator -= 1.0;
      _level++;
      _pendingLevelUps++;
    }
    notifyListeners();
  }

  bool get isMilestoneLevel =>
      _level % milestoneEvery == 0 && _lastMilestoneLevel != _level;

  int _lastMilestoneLevel = 0;

  /// Grants at most one legendary draft per milestone level (5, 10, 15...).
  bool consumeMilestoneIfDue() {
    if (_level % milestoneEvery != 0) return false;
    if (_lastMilestoneLevel == _level) return false;
    _lastMilestoneLevel = _level;
    return true;
  }

  void setDraft(DraftOffer? offer) {
    _draft = offer;
    notifyListeners();
  }

  /// Consumes one pending level-up and opens a draft for it.
  void consumeLevelUp() {
    if (_pendingLevelUps > 0) _pendingLevelUps--;
  }

  void applyUpgrade(Upgrade upgrade) {
    _taken[upgrade.id] = (_taken[upgrade.id] ?? 0) + 1;
    final ability = upgrade.ability;
    if (ability != null) {
      _abilities[ability] = (_abilities[ability] ?? 0) + 1;
    }
    final maxBefore = maxHp;
    _mods = _mods + upgrade.mods;
    final hpGained = maxHp - maxBefore;
    if (hpGained > 0) _hp = math.min(maxHp, _hp + hpGained);
    _hp = math.min(_hp, maxHp);
    notifyListeners();
  }

  /// Damages the player and triggers end-of-run payouts on death.
  void damagePlayer(double amount) {
    if (_gameOver || _gameWon || amount <= 0) return;
    _hp = math.max(0, _hp - amount);
    if (_hp <= 0) {
      _gameOver = true;
      combo.breakStreak();
      _payRewards(won: false);
    }
    notifyListeners();
  }

  void heal(double amount) {
    if (amount <= 0 || _gameOver) return;
    _hp = math.min(maxHp, _hp + amount);
    notifyListeners();
  }

  void tickRegen(double dt) {
    if (totalMods.regenPerSecond <= 0 || _gameOver) return;
    if (_hp >= maxHp) return;
    _hp = math.min(maxHp, _hp + totalMods.regenPerSecond * dt);
    _notifyTick(dt, force: _hp >= maxHp);
  }

  void reset() {
    _stage = _selectedStage;
    _level = 1;
    _xp = 0;
    _wave = 0;
    _kills = 0;
    _runCoins = 0;
    _coinRemainder = 0;
    _totalEssence = 0;
    _pendingLevelUps = 0;
    _waveTotalEnemies = 1;
    _waveKilledEnemies = 0;
    _gameOver = false;
    _gameWon = false;
    _hasStarted = false;
    _isPaused = false;
    _ultimateCooldown = 0;
    _draft = null;
    _mods = StatMods.zero;
    _taken.clear();
    _abilities.clear();
    _lastMilestoneLevel = 0;
    _petAttackSpeedBuff = 0;
    _petBuffTimer = 0;
    combo.reset();
    relics.clear();
    _rewardsPaid = false;
    _lastCoinsAwarded = 0;
    _killsAtLastPayout = 0;
    _bossKills = 0;
    _ultimatesUsed = 0;
    _chestsOpened = 0;
    _equipmentFound = 0;
    _bossKillsAtLastPayout = 0;
    _ultimatesAtLastPayout = 0;
    _chestsAtLastPayout = 0;
    _equipmentAtLastPayout = 0;
    _essenceAtLastPayout = 0;
    _lootDrops = 0;
    _bossLootDrops = 0;
    _xpGainAccumulator = 0;
    _tickNotifyAccumulator = 0;
    _lootToast = null;
    _lootToastTimer = 0;
    _hp = maxHp;
    notifyListeners();
  }
}
