import 'dart:math' as math;

import '../../core/meta_stats.dart';
import '../entities/enemy.dart';
import '../rpg_game.dart';
import 'run_state.dart';
import 'stages.dart';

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
    this.speedMul = 1,
    this.eliteChance = 0,
  });

  final int number;
  final int count;
  final int bossCount;
  final int minionCount;
  final double hpMul;
  final double damageMul;
  final bool bossWave;

  /// Gentle speed scaling with wave number (caps at +25%).
  final double speedMul;

  /// Probability that a spawned enemy is an elite (tougher, gold ring).
  final double eliteChance;

  /// Builds a wave from the stage's own configuration.
  ///
  /// [density] multiplies **quantities only** (regular enemies + boss minions)
  /// exactly once. HP, damage, speed, boss count and elite chance come from the
  /// stage definition and are never touched by difficulty.
  factory WavePlan.forWave(
    int n, {
    int stage = 1,
    WaveDensity density = WaveDensity.easy,
    DailyChallenge? challenge,
  }) {
    final stageDef = StageCatalog.forNumber(stage);
    final spawn = stageDef.spawn;
    final bossCfg = stageDef.boss;
    final bossWave = n % bossCfg.every == 0;

    final quantityMul =
        density.enemyMultiplier * (challenge?.enemyCountMul ?? 1.0);

    final bosses = bossWave
        ? bossCfg.baseCount + (n >= stageDef.waveCount ? bossCfg.finalWaveExtra : 0)
        : 0;
    final minions = bossWave
        ? math.min(
            bossCfg.minionCap,
            ((bossCfg.minionBase + n ~/ 2) * quantityMul).round(),
          )
        : 0;
    final regularCount = bossWave
        ? bosses
        : ((spawn.baseCount + n * spawn.countPerWave) *
                  spawn.countMul *
                  quantityMul)
              .round();

    double hpMul = math.pow(spawn.hpGrowth, n - 1).toDouble();
    double damageMul = math.pow(spawn.damageGrowth, n - 1).toDouble();
    double speedMul =
        1.0 + math.min<double>(spawn.maxSpeedBonus, (n - 1) * spawn.speedGrowth);
    if (challenge != null) {
      hpMul *= challenge.enemyHpMul;
      damageMul *= challenge.enemyDamageMul;
      speedMul *= challenge.enemySpeedMul;
    }

    return WavePlan(
      number: n,
      count: regularCount,
      bossCount: bosses,
      minionCount: minions,
      hpMul: hpMul,
      damageMul: damageMul,
      bossWave: bossWave,
      speedMul: speedMul,
      eliteChance: n >= 4
          ? math.min(0.18, (n - 3) * 0.015) * spawn.eliteMul
          : 0,
    );
  }

  /// Enemy mix: the classic wave-based pick, filtered through the stage
  /// roster so every stage has its own identity.
  EnemyKind pickKind(math.Random random, {bool boss = false, int stage = 1}) {
    if (boss) return EnemyKind.boss;
    final roster = StageCatalog.forNumber(stage).roster;
    final base = _pickBaseKind(random);
    if (roster.contains(base)) return base;
    return roster[random.nextInt(roster.length)];
  }

  EnemyKind _pickBaseKind(math.Random random) {
    final roll = random.nextDouble();
    if (number <= 2) return EnemyKind.slime;
    if (number <= 4) {
      return roll < 0.5
          ? EnemyKind.slime
          : (roll < 0.8 ? EnemyKind.wisp : EnemyKind.caster);
    }
    if (number <= 9) {
      if (roll < 0.30) return EnemyKind.slime;
      if (roll < 0.52) return EnemyKind.wisp;
      if (roll < 0.72) return EnemyKind.caster;
      if (roll < 0.86) return EnemyKind.brute;
      if (roll < 0.94) return EnemyKind.archer;
      return EnemyKind.bomber;
    }
    if (roll < 0.22) return EnemyKind.slime;
    if (roll < 0.42) return EnemyKind.wisp;
    if (roll < 0.60) return EnemyKind.caster;
    if (roll < 0.76) return EnemyKind.brute;
    if (roll < 0.89) return EnemyKind.archer;
    return EnemyKind.bomber;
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
    final stageDef = game.run.currentStage;
    _plan = WavePlan.forWave(
      number,
      stage: stageDef.number,
      density: game.run.waveDensity,
      challenge: game.run.activeChallenge,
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

  /// Spawn cadence scales with difficulty so a 9x wave does not take nine
  /// times as long to empty its queue. Total quantities stay exact.
  double get _spawnInterval {
    final plan = _plan;
    if (plan == null) return 0.2;
    final scale = math.sqrt(game.run.waveDensity.countScale.toDouble());
    return (plan.bossWave ? 0.8 : 0.2) / scale;
  }

  /// Soft concurrency cap: the queue keeps its full count, but only this many
  /// enemies are alive at once. Protects frame time without changing totals.
  int get _maxAlive {
    final base = game.run.currentStage.spawn.maxAlive;
    final scale = game.run.waveDensity.countScale;
    return (base * (1 + 0.35 * (scale - 1))).round();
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
      if (game.enemies.length >= _maxAlive) {
        _spawnTimer = 0;
        return;
      }
      _spawnTimer = _spawnInterval;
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
          speedMul: plan.speedMul,
          isElite: !plan.bossWave && _random.nextDouble() < plan.eliteChance,
        );
      } else {
        _queuedMinions--;
        game.spawnEnemy(
          kind: plan.pickKind(_random, stage: game.run.stage),
          hpMul: plan.hpMul,
          damageMul: plan.damageMul,
          speedMul: plan.speedMul,
        );
      }
      return;
    }

    if (_queued == 0 && _queuedMinions == 0 && game.enemies.isEmpty) {
      if (wave >= game.run.currentStage.waveCount) {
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
