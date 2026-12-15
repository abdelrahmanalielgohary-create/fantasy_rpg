import 'dart:math' as math;

import '../entities/enemy.dart';
import '../rpg_game.dart';
import 'run_state.dart';

/// How one wave is built. Boss counts and normal enemy counts are separated so
/// wave density and boss spawns can be tuned cleanly.
class WavePlan {
  const WavePlan({
    required this.number,
    required this.count,
    required this.bossCount,
    required this.minionCount,
    required this.hpMul,
    required this.damageMul,
    required this.bossWave,
  });

  final int number;
  final int count;
  final int bossCount;
  final int minionCount;
  final double hpMul;
  final double damageMul;
  final bool bossWave;

  static const int bossEvery = 5;

  factory WavePlan.forWave(
    int n, {
    int stage = 1,
    WaveDensity density = WaveDensity.normal,
  }) {
    final bossWave = n % bossEvery == 0;
    final stageMul = stage == 2 ? 1.35 : 1.0;

    final bosses = bossWave
        ? (n >= 10 && stage == 2 ? 2 : 1) + density.bossBonusCount
        : 0;
    final minions = bossWave
        ? math.min(8, ((2 + n ~/ 2) * density.enemyMultiplier).round())
        : 0;
    final regularCount = bossWave
        ? bosses
        : ((10 + n * 4) * stageMul * density.enemyMultiplier).round();

    return WavePlan(
      number: n,
      count: regularCount,
      bossCount: bosses,
      minionCount: minions,
      hpMul: math.pow(1.20 * (stage == 2 ? 1.15 : 1.0), n - 1).toDouble(),
      damageMul: math.pow(1.10 * (stage == 2 ? 1.10 : 1.0), n - 1).toDouble(),
      bossWave: bossWave,
    );
  }

  /// Enemy mix widens as the run goes on.
  EnemyKind pickKind(math.Random random, {bool boss = false, int stage = 1}) {
    if (boss) return EnemyKind.boss;
    final roll = random.nextDouble();
    if (stage == 2) {
      if (roll < 0.35) return EnemyKind.slime;
      if (roll < 0.6) return EnemyKind.caster;
      if (roll < 0.8) return EnemyKind.wisp;
      return EnemyKind.brute;
    }
    if (number <= 2) return EnemyKind.slime;
    if (number <= 4) {
      return roll < 0.5
          ? EnemyKind.slime
          : (roll < 0.8 ? EnemyKind.wisp : EnemyKind.caster);
    }
    if (number <= 9) {
      if (roll < 0.35) return EnemyKind.slime;
      if (roll < 0.6) return EnemyKind.wisp;
      if (roll < 0.8) return EnemyKind.caster;
      return EnemyKind.brute;
    }
    if (roll < 0.25) return EnemyKind.slime;
    if (roll < 0.5) return EnemyKind.wisp;
    if (roll < 0.75) return EnemyKind.caster;
    return EnemyKind.brute;
  }
}

/// Drives the wave loop: spawn queue -> fight -> short break -> next wave.
class WaveDirector {
  WaveDirector(this.game);

  final RpgGame game;
  final math.Random _random = math.Random();

  static const double breakDuration = 3;

  int wave = 0;
  WavePlan? _plan;
  int _queued = 0;
  int _queuedMinions = 0;
  double _spawnTimer = 0;
  double _breakTimer = 0;
  bool inBreak = false;

  void start() {
    _begin(1);
  }

  void _begin(int number) {
    wave = number;
    inBreak = false;
    _plan = WavePlan.forWave(
      number,
      stage: game.run.stage,
      density: game.run.waveDensity,
    );
    _queued = _plan!.bossWave ? _plan!.bossCount : _plan!.count;
    _queuedMinions = _plan!.minionCount;
    _spawnTimer = 0.25;

    final totalMonsters = _queued + _queuedMinions;
    game.run.startWaveProgress(totalMonsters);
    game.run.beginWave(number);

    // Spawn a random treasure chest every 3 waves
    if (number % 3 == 0) {
      game.spawnChest();
    }
  }

  void update(double dt) {
    if (game.run.gameOver || game.run.gameWon) return;

    if (inBreak) {
      _breakTimer -= dt;
      if (_breakTimer <= 0) _begin(wave + 1);
      return;
    }

    final plan = _plan;
    if (plan == null) return;

    _spawnTimer -= dt;
    if (_spawnTimer <= 0 && (_queued > 0 || _queuedMinions > 0)) {
      _spawnTimer = plan.bossWave ? 0.8 : 0.2;
      if (_queued > 0) {
        _queued--;
        game.spawnEnemy(
          kind: plan.pickKind(
            _random,
            boss: plan.bossWave,
            stage: game.run.stage,
          ),
          hpMul: plan.hpMul,
          damageMul: plan.damageMul,
        );
      } else {
        _queuedMinions--;
        game.spawnEnemy(
          kind: plan.pickKind(_random, stage: game.run.stage),
          hpMul: plan.hpMul,
          damageMul: plan.damageMul,
        );
      }
      return;
    }

    if (_queued == 0 && _queuedMinions == 0 && game.enemies.isEmpty) {
      if (wave >= 10) {
        game.triggerVictory();
        return;
      }
      game.run.completeWaveLevelUp();
      inBreak = true;
      _breakTimer = breakDuration;
    }
  }

  /// Seconds until the next wave starts, or null while fighting.
  double? get breakRemaining => inBreak ? _breakTimer : null;
}
