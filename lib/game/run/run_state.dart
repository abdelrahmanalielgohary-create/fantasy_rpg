import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../progression/upgrade.dart';

/// Everything that belongs to *one run*: health, level, xp, wave, the cards
/// already taken and the draft currently waiting for the player.
///
/// This is a plain [ChangeNotifier] with no Flame or widget dependencies, so
/// it is trivially unit-testable and both the game loop and the Flutter UI can
/// read from it.
class RunState extends ChangeNotifier {
  RunState();

  static const double baseMaxHp = 100;
  static const int baseDamage = 14;
  static const int milestoneEvery = 5;

  double _hp = baseMaxHp;
  int _level = 1;
  int _xp = 0;
  int _wave = 0;
  int _kills = 0;
  int _totalEssence = 0;
  int _pendingLevelUps = 0;
  bool _gameOver = false;
  DraftOffer? _draft;
  StatMods _mods = StatMods.zero;
  final Map<String, int> _taken = <String, int>{};

  double get hp => _hp;
  int get level => _level;
  int get xp => _xp;
  int get wave => _wave;
  int get kills => _kills;
  int get totalEssence => _totalEssence;
  int get pendingLevelUps => _pendingLevelUps;
  bool get gameOver => _gameOver;
  DraftOffer? get draft => _draft;
  StatMods get mods => _mods;
  Map<String, int> get taken => Map.unmodifiable(_taken);

  double get maxHp => baseMaxHp + _mods.maxHpFlat;
  double get hpFraction => maxHp <= 0 ? 0 : (_hp / maxHp).clamp(0.0, 1.0);
  int get xpToNext => 4 + _level * 3;
  double get xpFraction => xpToNext <= 0 ? 0 : (_xp / xpToNext).clamp(0.0, 1.0);
  bool get isDrafting => _draft != null;

  /// Final damage per hit, after every card taken so far.
  double get attackDamage => baseDamage * (1 + _mods.damagePct);

  /// Seconds between attacks (attack speed makes this smaller).
  double get attackInterval => 0.42 / (1 + _mods.attackSpeedPct);

  double get moveSpeed => 155 * (1 + _mods.moveSpeedPct);

  double get attackRange => 62 * (1 + _mods.rangePct);

  double get critChance => _mods.critChance.clamp(0.0, 1.0);

  // --- Wave / level lifecycle ---------------------------------------------

  void beginWave(int wave) {
    _wave = wave;
    notifyListeners();
  }

  void addKill() {
    _kills++;
    notifyListeners();
  }

  /// Called when an essence orb reaches the player.
  void addEssence(int amount) {
    if (_gameOver) return;
    _totalEssence += amount;
    final gained = math.max(1, (amount * (1 + _mods.xpGainPct)).round());
    _xp += gained;
    while (_xp >= xpToNext) {
      _xp -= xpToNext;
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
    final maxBefore = maxHp;
    _mods = _mods + upgrade.mods;
    final hpGained = maxHp - maxBefore;
    if (hpGained > 0) _hp = math.min(maxHp, _hp + hpGained);
    _hp = math.min(_hp, maxHp);
    notifyListeners();
  }

  /// Returns true if the attack landed the killing blow.
  void damagePlayer(double amount) {
    if (_gameOver || amount <= 0) return;
    _hp = math.max(0, _hp - amount);
    if (_hp <= 0) _gameOver = true;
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
    _hp = baseMaxHp;
    _level = 1;
    _xp = 0;
    _wave = 0;
    _kills = 0;
    _totalEssence = 0;
    _pendingLevelUps = 0;
    _gameOver = false;
    _draft = null;
    _mods = StatMods.zero;
    _taken.clear();
    _lastMilestoneLevel = 0;
    notifyListeners();
  }
}
