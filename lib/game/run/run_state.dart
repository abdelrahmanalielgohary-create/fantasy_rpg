import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/pets.dart';
import '../../core/save_manager.dart';
import '../../core/save_storage.dart';
import '../../core/talents.dart';
import '../../domain/entities/hero.dart';
import '../../features/combat/combo_manager.dart';
import '../../features/combat/relic_system.dart';
import '../progression/abilities.dart';
import '../progression/upgrade.dart';

/// Controls how dense enemy waves (and coin payouts) are.
enum WaveDensity {
  normal,
  intense,
  hell;

  String get label => switch (this) {
    WaveDensity.normal => 'عادي',
    WaveDensity.intense => 'مكثف',
    WaveDensity.hell => 'جحيم',
  };

  double get enemyMultiplier => switch (this) {
    WaveDensity.normal => 1.0,
    WaveDensity.intense => 1.45,
    WaveDensity.hell => 1.9,
  };

  double get coinMultiplier => switch (this) {
    WaveDensity.normal => 1.0,
    WaveDensity.intense => 1.25,
    WaveDensity.hell => 1.5,
  };

  int get bossBonusCount => switch (this) {
    WaveDensity.normal => 0,
    WaveDensity.intense => 0,
    WaveDensity.hell => 1,
  };

  static WaveDensity fromId(String id) => WaveDensity.values.firstWhere(
    (d) => d.name == id,
    orElse: () => WaveDensity.normal,
  );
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
  WaveDensity _waveDensity = WaveDensity.normal;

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

  int bestWave = 0;
  int bestKills = 0;
  int _lastCoinsAwarded = 0;
  double _xpGainAccumulator = 0;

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
      _unlockedStage = data.unlockedStage;
      _selectedStage = math.min(data.selectedStage, data.unlockedStage);
      _stage = _selectedStage;
      _waveDensity = WaveDensity.fromId(data.waveDensity);

      final hero = availableHeroes.firstWhere(
        (h) => h.id == data.heroId,
        orElse: () => availableHeroes.first,
      );
      _selectedHero = hero;
      talents = data.talents;
      pets = data.pets;
      _hp = maxHp;
      bestWave = data.bestWave;
      bestKills = data.bestKills;
      notifyListeners();
    });
  }

  void selectStage(int s) {
    if (s >= 1 && s <= _unlockedStage) {
      _selectedStage = s;
      _stage = s;
      SaveStorage.saveSelectedStage(s);
      notifyListeners();
    }
  }

  void selectWaveDensity(WaveDensity density) {
    _waveDensity = density;
    SaveManager.saveWaveDensity(density.name);
    notifyListeners();
  }

  void unlockNextStage() {
    _unlockedStage = math.max(_unlockedStage, 2);
    SaveStorage.saveUnlockedStage(2);
    notifyListeners();
  }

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
      maxUltimateCooldown * talents.ultimateCooldownMulFor(_heroId);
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

  void goToStage2() {
    _stage = 2;
    _selectedStage = 2;
    _unlockedStage = math.max(_unlockedStage, 2);
    SaveStorage.saveUnlockedStage(2);
    SaveStorage.saveSelectedStage(2);
    _gameOver = false;
    _gameWon = false;
    // Stage 1 already paid out; Stage 2 is a fresh reward period so its own
    // victory/death banks a second payout instead of being swallowed by the
    // "rewards paid once" guard.
    _rewardsPaid = false;
    _lastCoinsAwarded = 0;
    _runCoins = 0;
    _coinRemainder = 0;
    combo.reset();
    notifyListeners();
  }

  void startGame() {
    _hasStarted = true;
    notifyListeners();
  }

  void triggerVictory() {
    _gameWon = true;
    if (_stage == 1) {
      _unlockedStage = math.max(_unlockedStage, 2);
      SaveStorage.saveUnlockedStage(2);
    }
    _payRewards(won: true);
    notifyListeners();
  }

  void tickUltimate(double dt) {
    if (_ultimateCooldown > 0) {
      _ultimateCooldown = math.max(0, _ultimateCooldown - dt);
      notifyListeners();
    }
  }

  void triggerUltimate() {
    _ultimateCooldown = effectiveUltimateCooldown;
    notifyListeners();
  }

  DraftOffer? get draft => _draft;
  StatMods get mods => _mods;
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
        _selectedHero.baseHp + talents.hpFlatFor(_heroId) + _mods.maxHpFlat;
    return math.max(1, flat * (1 + talents.hpPctFor(_heroId)));
  }

  double get hpFraction => maxHp <= 0 ? 0 : (_hp / maxHp).clamp(0.0, 1.0);
  int get xpToNext => _waveTotalEnemies;
  double get xpFraction => _waveTotalEnemies <= 0
      ? 0
      : (_waveKilledEnemies / _waveTotalEnemies).clamp(0.0, 1.0);
  bool get isDrafting => _draft != null;

  /// Final damage per hit, after cards, hero talents, relics and combo streak.
  double get attackDamage =>
      (_selectedHero.baseDamage + talents.damageFlatFor(_heroId)) *
      (1 + talents.damagePctFor(_heroId) + _mods.damagePct) *
      combo.multiplier;

  /// Seconds between attacks (attack speed + hero talents + pet howl buff).
  double get attackInterval =>
      0.42 /
      (1 +
          _mods.attackSpeedPct +
          talents.attackSpeedPctFor(_heroId) +
          _petAttackSpeedBuff);

  double get moveSpeed =>
      (_selectedHero.baseSpeed + talents.speedFlatFor(_heroId)) *
      (1 + _mods.moveSpeedPct);

  /// Seconds between dodges, shortened by hero talents and relics.
  double get dodgeCooldown =>
      1.15 * talents.dodgeCooldownMulFor(_heroId) * relics.dodgeCooldownMul;

  double get attackRange => 62 * (1 + _mods.rangePct);

  double get critChance =>
      (_mods.critChance +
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
    combo.registerKill();
    _coinRemainder += 1.0 * combo.multiplier * _waveDensity.coinMultiplier;
    final whole = _coinRemainder.floor();
    if (whole > 0) {
      _coinRemainder -= whole;
      _runCoins += whole;
    }
    if (isBoss) {
      _runCoins += 15;
    }
    notifyListeners();
  }

  void addBonusCoins(int amount) {
    if (_gameOver || amount <= 0) return;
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

  /// Pays end-of-run rewards (coins, records, lifetime kills) exactly once.
  void _payRewards({required bool won}) {
    if (_rewardsPaid) return;
    _rewardsPaid = true;

    final victoryBonus = won ? 25 : 0;
    final totalEarned = _runCoins + victoryBonus;
    _lastCoinsAwarded = totalEarned;
    talents.coins += totalEarned;

    bestWave = math.max(bestWave, _wave);
    bestKills = math.max(bestKills, _kills);
    SaveManager.recordRun(wave: _wave, kills: _kills);
    SaveManager.saveTalents(talents);
    SaveStorage.saveTotalKills(_kills);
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
    final scaled = math.max(1, (amount * (1 + _mods.xpGainPct)).round());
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
    _xpGainAccumulator += _mods.xpGainPct;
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
    if (_gameOver || amount <= 0) return;
    _hp = math.max(0, _hp - amount);
    if (_hp <= 0) {
      _gameOver = true;
      combo.reset();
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
    if (_mods.regenPerSecond <= 0 || _gameOver) return;
    if (_hp >= maxHp) return;
    _hp = math.min(maxHp, _hp + _mods.regenPerSecond * dt);
    notifyListeners();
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
    _xpGainAccumulator = 0;
    _hp = maxHp;
    notifyListeners();
  }
}
