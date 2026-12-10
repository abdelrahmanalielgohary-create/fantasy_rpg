import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';

import '../core/palette.dart';
import 'entities/enemy.dart';
import 'entities/essence_orb.dart';
import 'entities/player.dart';
import 'progression/upgrade.dart';
import 'progression/upgrade_pool.dart';
import 'run/run_state.dart';
import 'run/wave_director.dart';
import 'world/room.dart';

/// Root of the game: owns the arena, the run state and the wave loop.
///
/// UI lives in Flutter on top of the canvas; this class only exposes the
/// handful of actions that UI needs (`playerAttack`, `pickUpgrade`,
/// `restartRun`).
class RpgGame extends FlameGame with HasKeyboardHandlerComponents {
  RpgGame();

  static const double _visibleWorldHeight = 320;
  static const double _cameraStiffness = 10;

  final RunState run = RunState();
  final UpgradePool _pool = UpgradePool();
  final math.Random _random = math.Random();
  final List<Enemy> enemies = <Enemy>[];

  late final Room room;
  late final Player player;
  late final WaveDirector waves;

  JoystickComponent? _joystick;
  JoystickComponent get joystick => _joystick!;

  bool _pausedForDraft = false;

  @override
  Color backgroundColor() => Palette.bg;

  @override
  Future<void> onLoad() async {
    Room.validateLayout();

    room = Room();
    await world.add(room);

    _joystick = JoystickComponent(
      knob: CircleComponent(
        radius: 22,
        paint: Paint()..color = Palette.accent.withValues(alpha: 0.55),
      ),
      background: CircleComponent(
        radius: 58,
        paint: Paint()..color = const Color(0x22000000),
      ),
      anchor: Anchor.bottomLeft,
      position: Vector2.zero(),
    );
    // The camera renders with the highest priority, so anything added to the
    // game root would be drawn behind the world. HUD components belong to the
    // viewport.
    camera.viewport.add(_joystick!);
    _layoutTouchControls();

    player = Player(position: room.playerSpawn);
    await world.add(player);

    waves = WaveDirector(this);
    waves.start();

    _updateZoom();
    _snapCameraToPlayer();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _updateZoom();
    _layoutTouchControls();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _followPlayer(dt);

    if (run.gameOver) return;
    run.tickRegen(dt);
    waves.update(dt);

    if (run.pendingLevelUps > 0 && !run.isDrafting) {
      _openDraft();
    }
  }

  // --- Actions used by the UI ----------------------------------------------

  void playerAttack() => player.tryAttack();

  void pickUpgrade(Upgrade upgrade) {
    final draft = run.draft;
    if (draft == null) return;

    run.applyUpgrade(upgrade);
    draft.choices.remove(upgrade);
    draft.picksLeft--;

    if (draft.picksLeft <= 0 || draft.choices.isEmpty) {
      run.setDraft(null);
      if (run.pendingLevelUps > 0) {
        _openDraft();
      } else {
        _resumeFromDraft();
      }
    } else {
      run.setDraft(draft);
    }
  }

  void restartRun() {
    for (final enemy in List<Enemy>.of(enemies)) {
      enemy.removeFromParent();
    }
    enemies.clear();
    for (final orb in world.children.whereType<EssenceOrb>().toList()) {
      orb.removeFromParent();
    }

    run.reset();
    player.position.setFrom(room.playerSpawn);
    player.restoreAfterRun();
    _pausedForDraft = false;
    waves.start();
    _snapCameraToPlayer();
    resumeEngine();
  }

  // --- Draft flow ----------------------------------------------------------

  void _openDraft() {
    run.consumeLevelUp();
    final milestone = run.consumeMilestoneIfDue();
    final offer = _pool.roll(
      level: run.level,
      taken: run.taken,
      milestone: milestone,
    );
    // Everything maxed out: never pause on an empty card screen.
    if (offer.picksLeft <= 0 || offer.choices.isEmpty) return;

    run.setDraft(offer);
    pauseEngine();
    _pausedForDraft = true;
  }

  void _resumeFromDraft() {
    if (!_pausedForDraft) return;
    _pausedForDraft = false;
    resumeEngine();
  }

  // --- Combat callbacks ----------------------------------------------------

  void spawnEnemy({
    required EnemyKind kind,
    required double hpMul,
    required double damageMul,
  }) {
    final enemy = Enemy(
      kind: kind,
      position: _findSpawnPoint(),
      hpMul: hpMul,
      damageMul: damageMul,
    );
    enemies.add(enemy);
    world.add(enemy);
  }

  /// Drops an enemy that cannot path to the player somewhere closer, so a
  /// cornered mob can never stall a wave forever.
  void relocateEnemyNear(Enemy enemy) {
    for (var attempt = 0; attempt < 40; attempt++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final distance = 150 + _random.nextDouble() * 90;
      final candidate = player.position +
          Vector2(math.cos(angle), math.sin(angle)) * distance;
      if (candidate.x < Room.tileSize || candidate.y < Room.tileSize) continue;
      if (candidate.x > room.mapSize.x - Room.tileSize) continue;
      if (candidate.y > room.mapSize.y - Room.tileSize) continue;
      final box = Rect.fromCenter(
        center: Offset(candidate.x, candidate.y),
        width: enemy.radius * 2,
        height: enemy.radius * 2,
      );
      if (room.collides(box)) continue;
      enemy.position.setFrom(candidate);
      return;
    }
  }

  void onEnemyKilled(Enemy enemy) {    enemies.remove(enemy);
    run.addKill();
    final value = switch (enemy.kind) {
      EnemyKind.boss => 12,
      EnemyKind.brute => 3,
      EnemyKind.wisp => 2,
      EnemyKind.slime => 2,
    };
    world.add(EssenceOrb(position: enemy.position.clone(), value: value));
  }

  void onPlayerHit(double damage, {required Vector2 from}) {
    if (run.gameOver || player.isInvulnerable) return;
    run.damagePlayer(damage);
    player.onHurt(from);
    if (run.gameOver) {
      pauseEngine();
    }
  }

  // --- Camera / layout -----------------------------------------------------

  void _updateZoom() {
    if (size.y <= 0) return;
    camera.viewfinder.zoom = (size.y / _visibleWorldHeight).clamp(1.0, 6.0);
  }

  void _layoutTouchControls() {
    final joystick = _joystick;
    if (joystick == null || size.y <= 0) return;
    joystick.position = Vector2(26, camera.viewport.size.y - 26);
  }

  Vector2 _desiredCameraPosition() {
    final zoom = camera.viewfinder.zoom;
    final halfW = size.x / (2 * zoom);
    final halfH = size.y / (2 * zoom);
    final mapSize = room.mapSize;

    double clampAxis(double value, double half, double total) {
      if (total <= half * 2) return total / 2;
      return value.clamp(half, total - half);
    }

    return Vector2(
      clampAxis(player.position.x, halfW, mapSize.x),
      clampAxis(player.position.y, halfH, mapSize.y),
    );
  }

  void _snapCameraToPlayer() {
    camera.viewfinder.position = _desiredCameraPosition();
  }

  void _followPlayer(double dt) {
    final target = _desiredCameraPosition();
    final current = camera.viewfinder.position;
    final t = 1 - math.exp(-_cameraStiffness * dt);
    camera.viewfinder.position = current + (target - current) * t;
  }

  Vector2 _findSpawnPoint() {
    const margin = Room.tileSize * 2;
    for (var attempt = 0; attempt < 40; attempt++) {
      final x = margin + _random.nextDouble() * (room.mapSize.x - margin * 2);
      final y = margin + _random.nextDouble() * (room.mapSize.y - margin * 2);
      final candidate = Vector2(x, y);
      if (room.collides(
        Rect.fromCenter(center: Offset(x, y), width: 28, height: 28),
      )) {
        continue;
      }
      if (candidate.distanceTo(player.position) < 150) continue;
      return candidate;
    }
    return Vector2(margin, margin);
  }
}
