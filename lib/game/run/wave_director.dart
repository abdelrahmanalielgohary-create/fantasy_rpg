import 'dart:math' as math;

import '../entities/enemy.dart';
import '../rpg_game.dart';

/// How one wave is built. Numbers are deliberately simple and easy to tune.
class WavePlan {
  const WavePlan({
    required this.number,
    required this.count,
    required this.hpMul,
    required this.damageMul,
    required this.bossWave,
  });

  final int number;
  final int count;
  final double hpMul;
  final double damageMul;
  final bool bossWave;

  static const int bossEvery = 5;

  factory WavePlan.forWave(int n) {
    final bossWave = n % bossEvery == 0;
    return WavePlan(
      number: n,
      count: bossWave ? 1 : 3 + n,
      hpMul: math.pow(1.16, n - 1).toDouble(),
      damageMul: math.pow(1.07, n - 1).toDouble(),
      bossWave: bossWave,
    );
  }

  /// Enemy mix widens as the run goes on.
  EnemyKind pickKind(math.Random random, {bool boss = false}) {
    if (boss) return EnemyKind.boss;
    final roll = random.nextDouble();
    if (number <= 2) return EnemyKind.slime;
    if (number <= 4) {
      return roll < 0.7 ? EnemyKind.slime : EnemyKind.wisp;
    }
    if (number <= 9) {
      if (roll < 0.45) return EnemyKind.slime;
      if (roll < 0.75) return EnemyKind.wisp;
      return EnemyKind.brute;
    }
    if (roll < 0.3) return EnemyKind.slime;
    if (roll < 0.6) return EnemyKind.wisp;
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
    _plan = WavePlan.forWave(number);
    _queued = _plan!.count;
    // Boss waves also drop a few minions from wave 10 onwards.
    _queuedMinions = _plan!.bossWave && number >= 10 ? math.min(6, number ~/ 2) : 0;
    _spawnTimer = 0.4;
    game.run.beginWave(number);
  }

  void update(double dt) {
    if (game.run.gameOver) return;

    if (inBreak) {
      _breakTimer -= dt;
      if (_breakTimer <= 0) _begin(wave + 1);
      return;
    }

    final plan = _plan;
    if (plan == null) return;

    _spawnTimer -= dt;
    if (_spawnTimer <= 0 && (_queued > 0 || _queuedMinions > 0)) {
      _spawnTimer = plan.bossWave ? 1.2 : 0.45;
      if (_queued > 0) {
        _queued--;
        game.spawnEnemy(
          kind: plan.pickKind(_random, boss: plan.bossWave),
          hpMul: plan.hpMul,
          damageMul: plan.damageMul,
        );
      } else {
        _queuedMinions--;
        game.spawnEnemy(
          kind: plan.pickKind(_random),
          hpMul: plan.hpMul,
          damageMul: plan.damageMul,
        );
      }
      return;
    }

    if (_queued == 0 && _queuedMinions == 0 && game.enemies.isEmpty) {
      inBreak = true;
      _breakTimer = breakDuration;
    }
  }

  /// Seconds until the next wave starts, or null while fighting.
  double? get breakRemaining => inBreak ? _breakTimer : null;
}
