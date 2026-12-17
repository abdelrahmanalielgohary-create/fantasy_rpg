import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';

import '../core/palette.dart';
import '../core/save_manager.dart';
import '../app/shaders/lighting_overlay.dart';
import 'entities/boss.dart';
import 'entities/pet_companion.dart';
import 'entities/arrow.dart';
import 'entities/chest.dart';
import 'entities/enemy.dart';
import 'entities/essence_orb.dart';
import 'entities/fireball.dart';
import 'entities/hero_bolt.dart';
import 'entities/knight_clone.dart';
import 'entities/loot_drop.dart';
import 'entities/orbit_blades.dart';
import 'entities/player.dart';
import 'entities/seeker_bolt.dart';
import 'entities/tornado.dart';
import 'equipment/equipment.dart';
import 'fx/effects.dart';
import 'progression/abilities.dart';
import 'progression/upgrade.dart';
import 'progression/upgrade_pool.dart';
import 'run/run_state.dart';
import 'run/wave_director.dart';
import 'world/arena.dart';
import 'world/pathfinder.dart';
import 'world/room.dart';

/// Root of the game: owns the arena, the run state and the wave loop.
///
/// UI lives in Flutter on top of the canvas; this class only exposes the
/// handful of actions that UI needs (`playerAttack`, `pickUpgrade`,
/// `restartRun`).
class RpgGame extends FlameGame with HasKeyboardHandlerComponents {
  RpgGame({bool autoStart = false}) {
    if (autoStart) {
      run.startGame();
    }
  }

  static const double _visibleWorldHeight = 320;
  static const double _cameraStiffness = 10;

  final RunState run = RunState();
  final UpgradePool _pool = UpgradePool();
  final math.Random _random = math.Random();
  final List<Enemy> enemies = <Enemy>[];

  late Room room;
  late PathFinder pathFinder;
  late Player player;
  late WaveDirector waves;

  JoystickComponent? _joystick;
  JoystickComponent get joystick => _joystick!;

  bool _pausedForDraft = false;

  // Camera shake, driven by impacts rather than physics.
  double _shakeTime = 0;
  double _shakeDuration = 0;
  double _shakeStrength = 0;
  final Vector2 _cameraFocus = Vector2.zero();
  double _seekerCooldown = 0;

  @override
  Color backgroundColor() => Palette.bg;

  @override
  Future<void> onLoad() async {
    ArenaCatalog.validateAll();

    room = Room(arena: run.selectedArena);
    await world.add(room);
    pathFinder = PathFinder(room);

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
    await world.add(OrbitBlades());
    await world.add(PetCompanion(position: player.position.clone()));

    // Screen-space torch light + vignette (dart:ui radial shader).
    initScreenShaders();

    waves = WaveDirector(this);
    waves.start();

    _updateZoom();
    _snapCameraToPlayer();
    pauseEngine();
  }

  /// Adds the screen-space lighting shader once (idempotent).
  ///
  /// Called from `onLoad` and exposed so [GameEngine] can re-attach it after a
  /// hot reload or a screen rebuild without duplicating the overlay.
  void initScreenShaders() {
    if (_lighting?.isMounted ?? false) return;
    final overlay = LightingOverlay();
    _lighting = overlay;
    camera.viewport.add(overlay);
  }

  /// Public wrapper used by [GameEngine] right before a run starts.
  void snapCameraToPlayer() => _snapCameraToPlayer();

  LightingOverlay? _lighting;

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

    if (!run.hasStarted || run.gameOver || run.gameWon) return;
    run.tickRegen(dt);
    run.tickUltimate(dt);
    run.tickCombat(dt);
    waves.update(dt);

    if (run.has(AbilityKind.seeker)) {
      _seekerCooldown -= dt;
      if (_seekerCooldown <= 0) {
        _seekerCooldown = run.seekerInterval;
        spawnSeekerBolt(player.position, run.attackDamage * 0.75);
      }
    }

    if (run.pendingLevelUps > 0 &&
        !run.isDrafting &&
        !run.gameOver &&
        !run.gameWon) {
      _openDraft();
    }
  }

  // --- Actions used by the UI ----------------------------------------------

  void playerAttack() => player.tryAttack();

  void playerDodge() => player.tryDodge();

  void useUltimate() {
    if (!run.canUseUltimate || run.gameOver || run.gameWon) return;
    run.triggerUltimate();

    final hero = run.selectedHero;
    final power = run.ultimatePower;

    switch (hero.id) {
      case 'alex':
        // Alex: 2 Homing Tornadoes lasting 3 seconds
        addShake(5.0, 0.35);
        for (final offset in [Vector2(-20, -10), Vector2(20, -10)]) {
          world.add(
            Tornado(
              position: player.position + offset,
              damage: run.attackDamage * 1.6 * power,
              lifetime: 3.0,
            ),
          );
        }
        break;

      case 'arthur':
        // Arthur: Summon 3 Knight Clones lasting 3 seconds
        addShake(5.0, 0.35);
        world.add(
          Shockwave(
            at: player.position.clone(),
            radius: 140 * power,
            color: const Color(0xFFD4A017),
            width: 5,
          ),
        );
        for (var i = 0; i < 3; i++) {
          world.add(
            KnightClone(
              position: player.position.clone(),
              damage: run.attackDamage * power,
              index: i,
              lifetime: 3.0,
            ),
          );
        }
        break;

      case 'steve':
      default:
        // Steve: Blade Tempest - Gold Shockwave + Massive Blade Strike & Knockback
        world.add(
          Shockwave(
            at: player.position.clone(),
            radius: 160 * power,
            color: Palette.accent,
            width: 6,
          ),
        );
        addShake(6.5, 0.45);
        final damage = run.attackDamage * 3.5 * power;
        final radius = 180 * power;
        for (final enemy in List<Enemy>.of(enemies)) {
          if (!enemy.isAlive) continue;
          final dist = enemy.position.distanceTo(player.position);
          if (dist <= radius) {
            final toEnemy = enemy.position - player.position;
            final knockDir = toEnemy.length2 > 0.001
                ? toEnemy.normalized()
                : Vector2(1, 0);
            enemy.takeDamage(damage, knockback: knockDir * 150);
            spawnHitSpark(enemy.position, Palette.accent);
          }
        }
        break;
    }

    // Every weapon class adds its own burst on top of the hero ultimate.
    _weaponUltimateBurst(power);
  }

  /// Weapon-class signature burst layered onto the ultimate. Combo tier and
  /// weapon rarity scale it through [RunState.ultimatePower].
  void _weaponUltimateBurst(double power) {
    final weapon = run.weaponClass;
    final base = run.attackDamage * power;

    switch (weapon) {
      case WeaponClass.sword:
        spawnShockwave(
          player.position,
          radius: 110 * power,
          color: weapon.color,
          lifetime: 0.4,
        );
        for (final enemy in List<Enemy>.of(enemies)) {
          if (!enemy.isAlive) continue;
          if (enemy.position.distanceTo(player.position) > 110 * power + enemy.radius) {
            continue;
          }
          final away = enemy.position - player.position;
          final dir = away.length2 > 0.001 ? away.normalized() : Vector2(1, 0);
          enemy.takeDamage(base * 1.2, knockback: dir * 170);
        }

      case WeaponClass.spear:
        final aim = player.aimDirection.length2 > 0.001
            ? player.aimDirection.normalized()
            : Vector2(0, 1);
        final reach = 220 * power;
        spawnShockwave(
          player.position,
          radius: reach * 0.6,
          color: weapon.color,
          lifetime: 0.4,
        );
        for (final enemy in List<Enemy>.of(enemies)) {
          if (!enemy.isAlive) continue;
          final toEnemy = enemy.position - player.position;
          final dist = toEnemy.length;
          if (dist > reach + enemy.radius) continue;
          if (dist > 0.001 && toEnemy.normalized().dot(aim) < 0.55) continue;
          enemy.takeDamage(base * 1.8, knockback: aim * 300);
          spawnHitSpark(enemy.position, weapon.color);
        }

      case WeaponClass.daggers:
        const count = 10;
        for (var i = 0; i < count; i++) {
          final angle = (math.pi * 2 / count) * i;
          final dir = Vector2(math.cos(angle), math.sin(angle));
          world.add(
            HeroBolt(
              position: player.position + dir * 14,
              direction: dir,
              damage: base * 0.8,
              speed: 380,
              visual: HeroBoltVisual.bolt,
              color: weapon.color,
              knockback: 60,
            ),
          );
        }

      case WeaponClass.staff:
        const count = 8;
        for (var i = 0; i < count; i++) {
          final angle = (math.pi * 2 / count) * i;
          final dir = Vector2(math.cos(angle), math.sin(angle));
          world.add(
            HeroBolt(
              position: player.position + dir * 14,
              direction: dir,
              damage: base * 1.1,
              speed: 300,
              visual: HeroBoltVisual.bolt,
              color: weapon.color,
              knockback: 90,
            ),
          );
        }

      case WeaponClass.bow:
        final targets = <Enemy>[];
        for (final enemy in enemies) {
          if (enemy.isAlive) targets.add(enemy);
        }
        targets.sort(
          (a, b) => a.position
              .distanceToSquared(player.position)
              .compareTo(b.position.distanceToSquared(player.position)),
        );
        final volley = targets.isEmpty ? 1 : math.min(5, targets.length);
        for (var i = 0; i < volley; i++) {
          final dir = targets.isEmpty
              ? Vector2(0, 1)
              : (targets[i].position - player.position).normalized();
          world.add(
            HeroBolt(
              position: player.position + dir * 14,
              direction: dir,
              damage: base * 1.2,
              speed: 470,
              pierce: 2,
              visual: HeroBoltVisual.arrow,
              color: weapon.color,
              knockback: 90,
            ),
          );
        }
        if (targets.isEmpty) {
          // No enemies in sight: fire a short fan in the aim direction.
          final aim = player.aimDirection.length2 > 0.001
              ? player.aimDirection.normalized()
              : Vector2(0, 1);
          final baseAngle = math.atan2(aim.y, aim.x);
          for (var i = -1; i <= 1; i++) {
            final angle = baseAngle + i * 0.28;
            final dir = Vector2(math.cos(angle), math.sin(angle));
            world.add(
              HeroBolt(
                position: player.position + dir * 14,
                direction: dir,
                damage: base * 1.2,
                speed: 470,
                pierce: 2,
                visual: HeroBoltVisual.arrow,
                color: weapon.color,
                knockback: 90,
              ),
            );
          }
        }
    }
  }

  /// Called by [LootDrop] when it reaches the player.
  void collectLootDrop(LootDrop drop) {
    if (run.gameOver || run.gameWon) return;
    final item = run.grantRandomEquipment(boss: drop.boss);
    spawnShockwave(
      player.position,
      radius: 70,
      color: item?.color ?? const Color(0xFFE3B04B),
      lifetime: 0.35,
    );
    if (item != null) {
      world.add(
        DamageText(
          at: player.position + Vector2(0, -26),
          text: '+${item.rarity.label}',
          color: item.color,
          pixel: 2.0,
        ),
      );
    }
  }

  void spawnChest() {
    for (var i = 0; i < 20; i++) {
      final col = 3 + _random.nextInt(room.cols - 6);
      final row = 3 + _random.nextInt(room.rows - 6);
      if (!room.isSolidCell(col, row)) {
        final pos = room.tileCenter(col, row);
        world.add(Chest(position: pos));
        break;
      }
    }
  }

  void triggerVictory() {
    run.triggerVictory();
    pauseEngine();
  }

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

  void startGame() {
    _syncArena();
    run.startGame();
    waves.start();
    _snapCameraToPlayer();
    resumeEngine();
  }

  /// Swaps the current room when the player picked a different arena in the
  /// menu. The new room is rebuilt from its [ArenaDefinition], so pathing,
  /// collisions and rendering all follow the new layout automatically.
  void _syncArena() {
    final wanted = run.selectedArena;
    if (room.arena.id == wanted.id) return;
    room.removeFromParent();
    room = Room(arena: wanted);
    world.add(room);
    pathFinder = PathFinder(room);
    player.position.setFrom(room.playerSpawn);
  }

  /// Live background preview of the arena selected in the menu.
  void previewArena() {
    if (!isLoaded) return;
    if (room.arena.id == run.selectedArena.id) return;
    _syncArena();
    _resetPlayerAndCompanion();
    _snapCameraToPlayer();
  }

  void pauseRun() {
    if (!run.hasStarted || run.gameOver || run.gameWon) return;
    run.pause();
    pauseEngine();
  }

  void resumeRun() {
    run.resume();
    resumeEngine();
  }

  void _clearRunEntities() {
    for (final enemy in List<Enemy>.of(enemies)) {
      enemy.removeFromParent();
    }
    enemies.clear();

    for (final component in world.children.toList()) {
      if (component is Enemy ||
          component is BossBulletHell ||
          component is BossProjectile ||
          component is EssenceOrb ||
          component is Chest ||
          component is Fireball ||
          component is Arrow ||
          component is HeroBolt ||
          component is LootDrop ||
          component is Tornado ||
          component is KnightClone ||
          component is SeekerBolt ||
          component is PetBolt ||
          component is DamageText ||
          component is HitSpark ||
          component is LightningArc ||
          component is Shockwave ||
          component is DeathPuff) {
        component.removeFromParent();
      }
    }

    _shakeTime = 0;
    _shakeDuration = 0;
    _shakeStrength = 0;
    _seekerCooldown = 0;
  }

  void _resetPlayerAndCompanion() {
    player.position.setFrom(room.playerSpawn);
    player.restoreAfterRun();
    for (final pet in world.children.whereType<PetCompanion>()) {
      pet.position.setFrom(player.position);
    }
  }

  void returnToMainMenu() {
    _clearRunEntities();
    run.abandonRun();
    run.reset();
    _resetPlayerAndCompanion();
    _pausedForDraft = false;
    _snapCameraToPlayer();
    pauseEngine();
  }

  void restartRun() {
    _clearRunEntities();
    run.abandonRun();
    run.reset();
    _syncArena();
    _resetPlayerAndCompanion();
    _pausedForDraft = false;
    run.startGame();
    waves.start();
    _snapCameraToPlayer();
    resumeEngine();
  }

  void startNextStage() {
    if (!run.hasNextStage) return;
    _clearRunEntities();
    run.goToNextStage();
    _syncArena();
    _resetPlayerAndCompanion();
    _pausedForDraft = false;
    waves.start();
    _snapCameraToPlayer();
    resumeEngine();
  }

  /// Kept for older call sites/tests; continues to the next stage.
  void startStage2() => startNextStage();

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

  /// Opens a treasure chest draft: 1 pick from 3 Epic cards (with fallback).
  void openChestDraft() {
    if (run.gameOver || run.gameWon) return;
    run.recordChestOpened();
    final offer = _pool.rollEpicChest(taken: run.taken);
    if (offer.picksLeft <= 0 || offer.choices.isEmpty) {
      run.addBonusCoins(25);
      run.heal(40);
      world.add(
        DamageText(
          at: player.position + Vector2(0, -18),
          text: '+25',
          color: const Color(0xFFE3B04B),
          pixel: 2.2,
        ),
      );
      return;
    }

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
    Vector2? at,
    double speedMul = 1,
    bool isElite = false,
  }) {
    final enemy = Enemy(
      kind: kind,
      position: at ?? _findSpawnPoint(),
      hpMul: hpMul,
      damageMul: damageMul,
      speedMul: speedMul,
      isElite: isElite,
    );
    enemies.add(enemy);
    world.add(enemy);

    // Bosses get a bullet-hell layer on top of their melee chase.
    if (kind == EnemyKind.boss) {
      world.add(BossBulletHell(boss: enemy));
    }
  }

  /// Finds a free spot [distance] away from [origin] in the direction [angle].
  /// Returns null when every attempt lands inside a wall.
  Vector2? freeSpotNear(Vector2 origin, double angle, double distance) {
    for (var i = 0; i < 3; i++) {
      final a = angle + (i == 0 ? 0 : (i == 1 ? 0.6 : -0.6));
      final candidate =
          origin + Vector2(math.cos(a), math.sin(a)) * (distance + i * 10);
      final box = Rect.fromCenter(
        center: Offset(candidate.x, candidate.y),
        width: 22,
        height: 22,
      );
      if (candidate.x < Room.tileSize || candidate.y < Room.tileSize) continue;
      if (candidate.x > room.mapSize.x - Room.tileSize) continue;
      if (candidate.y > room.mapSize.y - Room.tileSize) continue;
      if (room.collides(box)) continue;
      return candidate;
    }
    return null;
  }

  /// Drops an enemy that cannot path to the player somewhere closer, so a
  /// cornered mob can never stall a wave forever.
  void relocateEnemyNear(Enemy enemy) {
    for (var attempt = 0; attempt < 40; attempt++) {
      final angle = _random.nextDouble() * math.pi * 2;
      final distance = 150 + _random.nextDouble() * 90;
      final candidate =
          player.position +
          Vector2(math.cos(angle), math.sin(angle)) * distance;
      if (candidate.x < Room.tileSize || candidate.y < Room.tileSize) continue;
      if (candidate.x > room.mapSize.x - Room.tileSize) continue;
      if (candidate.y > room.mapSize.y - Room.tileSize) continue;
      final box = Rect.fromCenter(
        center: Offset(candidate.x, candidate.y),
        width: enemy.collisionHalfSize.x * 2,
        height: enemy.collisionHalfSize.y * 2,
      );
      if (room.collides(box)) continue;
      enemy.position.setFrom(candidate);
      return;
    }
  }

  void onEnemyKilled(Enemy enemy) {
    enemies.remove(enemy);
    run.addKill(isBoss: enemy.kind == EnemyKind.boss);

    spawnDeathPuff(enemy.position, enemy.blueprint.color, enemy.radius);
    if (enemy.kind == EnemyKind.boss) {
      addShake(7, 0.45);
      spawnShockwave(
        enemy.position,
        radius: 150,
        color: const Color(0xFFFFD84D),
        lifetime: 0.6,
      );
      // Boss reward: a permanent (for this run) relic. If everything has been
      // collected already, fall back to a heal so the kill still pays out.
      final relic = run.relics.grantRandom(_random);
      if (relic != null) {
        run.applyRelic(relic);
        spawnShockwave(
          player.position,
          radius: 120,
          color: Color(relic.colorValue),
          lifetime: 0.55,
        );
      } else {
        run.heal(30);
      }
    } else {
      addShake(1.6, 0.12);
    }

    // Inferno synergy: a burning corpse sets its neighbours alight.
    if (run.has(AbilityKind.inferno) && enemy.isBurning) {
      spawnShockwave(
        enemy.position,
        radius: 96,
        color: const Color(0xFFFF7A33),
        lifetime: 0.4,
      );
      for (final other in enemies) {
        if (!other.isAlive) continue;
        if (other.position.distanceTo(enemy.position) > 110) continue;
        other.applyBurn(dps: run.burnDps, duration: run.burnDuration);
      }
    }

    final value = switch (enemy.kind) {
      EnemyKind.boss => 12,
      EnemyKind.brute => 3,
      EnemyKind.caster => 3,
      EnemyKind.archer => 3,
      EnemyKind.bomber => 3,
      EnemyKind.wisp => 2,
      EnemyKind.slime => 2,
    };
    world.add(EssenceOrb(position: enemy.position.clone(), value: value));

    // Equipment loot: chances and budget come from the stage's loot table.
    // Difficulty is intentionally absent here, so it can never multiply the
    // drop rate; the per-stage budget also caps extra rolls from bigger waves.
    final isBoss = enemy.kind == EnemyKind.boss;
    final loot = run.currentStage.loot;
    final dropChance = loot.chanceFor(boss: isBoss, elite: enemy.isElite);
    if (run.canDropEquipment(boss: isBoss) &&
        _random.nextDouble() < dropChance) {
      world.add(
        LootDrop(position: enemy.position.clone(), boss: isBoss),
      );
    }
  }

  // --- Effects -------------------------------------------------------------

  void spawnDamageText(Vector2 at, double amount, {bool crit = false}) {
    final text = crit ? '${amount.round()}!' : '${amount.round()}';
    world.add(
      DamageText(
        at: at + Vector2(0, -16),
        text: text,
        color: crit ? const Color(0xFFFFD84D) : const Color(0xFFF4F1FF),
        pixel: crit ? 2.5 : 1.9,
      ),
    );
  }

  void spawnHitSpark(Vector2 at, Color color) {
    world.add(HitSpark(at: at.clone(), color: color));
  }

  void spawnLightning(Vector2 from, Vector2 to) {
    world.add(LightningArc(from: from.clone(), to: to.clone()));
  }

  void spawnShockwave(
    Vector2 at, {
    required double radius,
    required Color color,
    double lifetime = 0.42,
  }) {
    world.add(
      Shockwave(
        at: at.clone(),
        radius: radius,
        color: color,
        lifetime: lifetime,
      ),
    );
  }

  void spawnDeathPuff(Vector2 at, Color color, double radius) {
    world.add(DeathPuff(at: at.clone(), color: color, radius: radius));
  }

  void spawnSeekerBolt(Vector2 at, double damage) {
    world.add(SeekerBolt(position: at.clone(), damage: damage));
  }

  void addShake(double strength, [double duration = 0.2]) {
    if (!SaveManager.screenShakeEnabled) return;
    if (strength <= _shakeStrength && _shakeTime > 0) return;
    _shakeStrength = strength;
    _shakeTime = duration;
    _shakeDuration = math.max(duration, 0.001);
  }

  /// Closest living enemy, optionally limited in range or filtered out.
  Enemy? nearestEnemyTo(
    Vector2 point, {
    double maxDistance = double.infinity,
    Set<Enemy>? exclude,
  }) {
    Enemy? best;
    var bestDistance = maxDistance;
    for (final enemy in enemies) {
      if (!enemy.isAlive) continue;
      if (exclude != null && exclude.contains(enemy)) continue;
      final distance = enemy.position.distanceTo(point);
      if (distance < bestDistance) {
        bestDistance = distance;
        best = enemy;
      }
    }
    return best;
  }

  void onPlayerHit(double damage, {required Vector2 from}) {
    if (run.gameOver || player.isInvulnerable) return;
    run.damagePlayer(damage);
    player.onHurt(from);

    if (run.has(AbilityKind.thorns)) {
      Enemy? attacker;
      var bestDist = double.infinity;
      for (final enemy in enemies) {
        if (!enemy.isAlive) continue;
        final d = enemy.position.distanceTo(from);
        if (d < bestDist) {
          bestDist = d;
          attacker = enemy;
        }
      }
      if (attacker != null && bestDist < 80) {
        final toAttacker = attacker.position - player.position;
        final knockDir = toAttacker.length2 > 0.001
            ? toAttacker.normalized()
            : Vector2(1, 0);
        attacker.takeDamage(run.thornsDamage, knockback: knockDir * 120);
        spawnHitSpark(attacker.position, const Color(0xFFFF6B6B));
      }
    }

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
    _cameraFocus.setFrom(_desiredCameraPosition());
    camera.viewfinder.position = _cameraFocus.clone();
  }

  void _followPlayer(double dt) {
    final target = _desiredCameraPosition();
    final t = 1 - math.exp(-_cameraStiffness * dt);
    _cameraFocus.add((target - _cameraFocus) * t);

    if (_shakeTime > 0 && SaveManager.screenShakeEnabled) {
      _shakeTime = math.max(0, _shakeTime - dt);
      final decay = (_shakeTime / math.max(_shakeDuration, 0.001)).clamp(
        0.0,
        1.0,
      );
      final amp = _shakeStrength * decay;
      final ox = (_random.nextDouble() * 2 - 1) * amp;
      final oy = (_random.nextDouble() * 2 - 1) * amp;
      camera.viewfinder.position = Vector2(
        _cameraFocus.x + ox,
        _cameraFocus.y + oy,
      );
      if (_shakeTime <= 0) {
        _shakeStrength = 0;
      }
    } else {
      _shakeTime = 0;
      _shakeStrength = 0;
      camera.viewfinder.position = _cameraFocus.clone();
    }
  }

  Vector2 _findSpawnPoint() {
    const margin = Room.tileSize * 2;
    Vector2? fallback;
    for (var attempt = 0; attempt < 60; attempt++) {
      final x = margin + _random.nextDouble() * (room.mapSize.x - margin * 2);
      final y = margin + _random.nextDouble() * (room.mapSize.y - margin * 2);
      final candidate = Vector2(x, y);
      if (room.collides(
        Rect.fromCenter(center: Offset(x, y), width: 28, height: 28),
      )) {
        continue;
      }
      final distance = candidate.distanceTo(player.position);
      if (distance < 120) continue;
      fallback ??= candidate;
      // Prefer a tile that is off-screen-ish but not across the whole map.
      if (distance < 170 || distance > 520) continue;
      return candidate;
    }
    return fallback ?? Vector2(margin, margin);
  }
}
