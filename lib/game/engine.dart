import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'combat/relic_system.dart';
import 'progression/abilities.dart';
import 'progression/upgrade.dart';
import 'rpg_game.dart';

/// High-level phases of the app. The Flame game owns the *frame* loop; this
/// enum describes which screen/overlay the player is looking at.
enum GameFlow { menu, playing, draft, paused, gameOver, victory }

/// Game state manager.
///
/// `RpgGame` is the Flame `FlameGame` (world, camera, shaders, input). This
/// class sits above it and owns the flow: it watches [RunState], exposes the
/// single command surface the UI needs (start / pause / restart / quit), and
/// pushes rewards into the world so widgets never talk to Flame components.
///
/// Keeping this thin on purpose: no repositories, no layers — just one object
/// the widget tree can depend on.
class GameEngine extends ChangeNotifier {
  GameEngine({RpgGame Function()? gameFactory})
    : game = (gameFactory ?? RpgGame.new)() {
    game.run.addListener(_syncFlow);
    _syncFlow();
  }

  /// The Flame game instance handed to `GameWidget`.
  final RpgGame game;

  final math.Random _random = math.Random();
  GameFlow _flow = GameFlow.menu;

  GameFlow get flow => _flow;

  bool get isPlaying => _flow == GameFlow.playing;

  void _syncFlow() {
    // Keep the menu's background in sync with the arena picked there.
    if (!game.run.hasStarted) game.previewArena();
    final next = _computeFlow();
    if (next == _flow) return;
    _flow = next;
    notifyListeners();
  }

  GameFlow _computeFlow() {
    final run = game.run;
    if (!run.hasStarted) return GameFlow.menu;
    if (run.gameOver) return GameFlow.gameOver;
    if (run.gameWon) return GameFlow.victory;
    if (run.isPaused) return GameFlow.paused;
    if (run.draft != null) return GameFlow.draft;
    return GameFlow.playing;
  }

  // --- Commands ------------------------------------------------------------

  /// Boots the rendering side of a run: screen-space shaders (lighting +
  /// vignette) and the camera snap. Idempotent, so calling it again after a
  /// rebuild never duplicates the overlay.
  void initRenderer() {
    game.initScreenShaders();
    game.snapCameraToPlayer();
  }

  void startRun() {
    initRenderer();
    // A fresh run must re-derive HP/stats from the latest talents & pets. This
    // matters when the player buys a talent in the menu before the first run.
    game.run.reset();
    game.startGame();
    _syncFlow();
  }

  void pause() {
    game.pauseRun();
    _syncFlow();
  }

  void resume() {
    game.resumeRun();
    _syncFlow();
  }

  void restart() {
    initRenderer();
    game.restartRun();
    _syncFlow();
  }

  void nextStage() {
    initRenderer();
    game.startNextStage();
    _syncFlow();
  }

  void quitToMenu() {
    game.returnToMainMenu();
    _syncFlow();
  }

  void attack() => game.playerAttack();

  void ultimate() => game.useUltimate();

  void pickUpgrade(Upgrade upgrade) {
    game.pickUpgrade(upgrade);
    _syncFlow();
  }

  // --- Rewards -------------------------------------------------------------

  /// Called when a boss dies: grants one random relic.
  ///
  /// The relic's stats are folded into the run modifiers, so every system that
  /// already reads `RunState.attackDamage` / `maxHp` picks them up for free.
  Relic? grantBossRelic() {
    final relic = game.run.relics.grantRandom(_random);
    if (relic == null) return null;

    game.run.applyRelic(relic);
    game.spawnShockwave(
      game.player.position,
      radius: 110,
      color: Color(relic.colorValue),
      lifetime: 0.5,
    );
    return relic;
  }

  /// Convenience for the HUD: how many ability cards the build currently has.
  int get abilityCount => game.run.abilities.values
      .where((stacks) => stacks > 0)
      .fold<int>(0, (sum, stacks) => sum + stacks);

  bool hasAbility(AbilityKind kind) => game.run.has(kind);

  @override
  void dispose() {
    game.run.removeListener(_syncFlow);
    super.dispose();
  }
}
