import 'dart:math' as math;

import 'package:fantasy_rpg/core/pets.dart';
import 'package:fantasy_rpg/core/talents.dart';
import 'package:fantasy_rpg/game/combat/combo_manager.dart';
import 'package:fantasy_rpg/game/combat/dodge_effect.dart';
import 'package:fantasy_rpg/game/combat/relic_system.dart';
import 'package:fantasy_rpg/game/progression/abilities.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:fantasy_rpg/game/run/wave_director.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('combo manager', () {
    test('each kill raises the multiplier and refreshes the window', () {
      final combo = ComboManager();
      expect(combo.multiplier, 1);

      for (var i = 0; i < 10; i++) {
        combo.registerKill();
      }

      expect(combo.count, 10);
      expect(combo.multiplier, closeTo(1.15, 1e-9));
      expect(combo.remaining, 1);
      expect(combo.tier, 1);
    });

    test('the streak expires after the window and the multiplier resets', () {
      final combo = ComboManager(window: 1);
      combo.registerKill();
      combo.registerKill();
      expect(combo.isActive, isTrue);

      combo.tick(0.5);
      expect(combo.count, 2);

      combo.tick(0.6);
      expect(combo.count, 0);
      expect(combo.multiplier, 1);
      expect(combo.isActive, isFalse);
    });

    test('the streak is capped so damage cannot run away', () {
      final combo = ComboManager(maxCount: 5, perKillBonus: 0.1);
      for (var i = 0; i < 20; i++) {
        combo.registerKill();
      }
      expect(combo.count, 5);
      expect(combo.multiplier, closeTo(1.5, 1e-9));
    });
  });

  group('dodge effect', () {
    test('grants i-frames and then goes on cooldown', () {
      final dodge = DodgeEffect();
      expect(dodge.isReady, isTrue);

      expect(dodge.tryDodge(Vector2(1, 0)), isTrue);
      expect(dodge.isDashing, isTrue);
      expect(dodge.isInvulnerable, isTrue);
      expect(dodge.isReady, isFalse);
      expect(dodge.direction.x, closeTo(1, 1e-6));

      // A second tap during the dash is rejected.
      expect(dodge.tryDodge(Vector2(0, 1)), isFalse);
    });

    test('cooldown tick restores the dodge', () {
      final dodge = DodgeEffect(
        cooldown: 0.5,
        duration: 0.1,
        invulnerability: 0.2,
      );
      dodge.tryDodge(Vector2(0, -1));

      dodge.update(0.2);
      expect(dodge.isDashing, isFalse);
      expect(dodge.isInvulnerable, isFalse);
      expect(dodge.isReady, isFalse);

      dodge.update(0.4);
      expect(dodge.isReady, isTrue);
      expect(dodge.cooldownFraction, 0);
    });

    test('a zero direction keeps the last dash direction', () {
      final dodge = DodgeEffect();
      dodge.tryDodge(Vector2(-1, 0));
      dodge.update(2);
      dodge.tryDodge(Vector2.zero());
      expect(dodge.direction.x, closeTo(-1, 1e-6));
    });
  });

  group('relic system', () {
    test('never grants the same relic twice', () {
      final system = RelicSystem();
      final random = math.Random(11);

      for (var i = 0; i < allRelics.length; i++) {
        expect(system.grantRandom(random), isNotNull);
      }

      expect(system.count, allRelics.length);
      expect(system.grantRandom(random), isNull);
      expect(system.available, isEmpty);
    });

    test('mods are summed and the dodge multiplier is clamped', () {
      final system = RelicSystem();
      system
        ..add(allRelics.firstWhere((r) => r.id == 'ember_heart'))
        ..add(allRelics.firstWhere((r) => r.id == 'sun_coin'));

      final mods = system.mods;
      expect(mods.damagePct, closeTo(0.22, 1e-9));
      expect(mods.maxHpFlat, 50);
      expect(system.dodgeCooldownMul, 1);
      expect(system.has('ember_heart'), isTrue);
    });
  });

  group('talent tree', () {
    test('tier 2 is locked until a tier 1 node is bought', () {
      final progress = TalentProgress(coins: 100);
      final tier2 = allTalents.firstWhere((t) => t.id == 'steve_blade_2');

      expect(progress.isAvailable(tier2), isFalse);
      expect(progress.unlock(tier2), isFalse);

      final tier1 = allTalents.firstWhere((t) => t.id == 'steve_blade_1');
      expect(progress.unlock(tier1), isTrue);
      expect(progress.coins, 100 - tier1.cost);
      expect(progress.isAvailable(tier2), isTrue);
      expect(progress.unlock(tier2), isTrue);
      expect(progress.coins, 100 - tier1.cost - tier2.cost);
    });

    test('unlocking is refused without enough coins', () {
      final progress = TalentProgress();
      final tier1 = allTalents.firstWhere((t) => t.id == 'steve_blade_1');
      expect(progress.unlock(tier1), isFalse);
      expect(progress.ownedFor('steve'), isEmpty);
    });

    test('aggregated bonuses feed the run stats', () {
      final progress = TalentProgress(coins: 200);
      progress.unlock(allTalents.firstWhere((t) => t.id == 'steve_guardian_1'));
      progress.unlock(allTalents.firstWhere((t) => t.id == 'steve_blade_1'));

      expect(progress.hpFlatFor('steve'), 20);
      expect(progress.damageFlatFor('steve'), 3);

      final run = RunState()..talents = progress;
      final before = run.attackDamage;
      expect(before, greaterThan(0));

      run.reset();
      expect(run.maxHp, closeTo(run.selectedHero.baseHp + 20, 1e-9));
      expect(run.hpFraction, 1);
    });
  });

  group('run systems', () {
    test('kills raise the combo which raises the attack damage', () {
      final run = RunState();
      final base = run.attackDamage;
      for (var i = 0; i < 10; i++) {
        run.addKill();
      }
      expect(run.combo.count, 10);
      expect(run.attackDamage, greaterThan(base));
    });

    test('equipping a relic raises max hp and heals into the new room', () {
      final run = RunState();
      run.reset();
      final hpBefore = run.maxHp * run.hpFraction;

      run.applyRelic(allRelics.firstWhere((r) => r.id == 'stone_skin'));

      expect(run.relics.count, 1);
      expect(run.maxHp, closeTo(hpBefore + 40, 1e-9));
      expect(run.hpFraction, 1);
    });

    test('a reset clears relics and the combo but keeps talents', () {
      final run = RunState();
      run.talents = TalentProgress(coins: 100);
      run.talents.unlock(allTalents.firstWhere((t) => t.id == 'steve_blade_1'));

      run.reset();
      run.applyRelic(allRelics.first);
      run.addKill();
      expect(run.relics.isEmpty, isFalse);
      expect(run.combo.isActive, isTrue);

      run.reset();
      expect(run.relics.isEmpty, isTrue);
      expect(run.combo.isActive, isFalse);
      expect(
        run.talents.isUnlocked(
          allTalents.firstWhere((t) => t.id == 'steve_blade_1'),
        ),
        isTrue,
      );
      expect(run.attackDamage, greaterThan(run.selectedHero.baseDamage));
    });

    test('taking lethal damage ends the run and clears the combo', () {
      final run = RunState();
      run.reset();
      run.addKill();
      run.damagePlayer(run.maxHp + 1);
      expect(run.gameOver, isTrue);
      expect(run.combo.isActive, isFalse);
      expect(run.abilities, isEmpty);
      expect(run.has(AbilityKind.nova), isFalse);
      expect(run.mods.damagePct, 0);
      expect(run.mods.maxHpFlat, 0);
    });
  });

  group('meta progression', () {
    test('pet purchase and upgrade spend the shared coin wallet', () {
      final run = RunState(loadSaved: false)
        ..talents = TalentProgress(coins: 200)
        ..pets = PetProgress();

      expect(run.buyPet(PetType.cat), isTrue);
      expect(run.pets.isUnlocked(PetType.cat), isTrue);
      expect(run.pets.selected, PetType.cat);
      expect(run.talents.coins, 200 - petBlueprints[PetType.cat]!.unlockCost);

      expect(run.upgradePet(PetType.cat), isTrue);
      expect(run.pets.levelOf(PetType.cat), 2);
      expect(run.talents.coins, 200 - 45 - 25);

      // Buying twice is refused and never charges again.
      expect(run.buyPet(PetType.cat), isFalse);
      expect(run.talents.coins, 200 - 45 - 25);
    });

    test('stage 2 victory banks a second reward', () {
      final run = RunState(loadSaved: false);
      run.reset();
      run.startGame();
      run.addKill();
      run.triggerVictory();
      final stage1Coins = run.talents.coins;
      expect(stage1Coins, greaterThan(0));

      run.goToStage2();
      expect(run.lastCoinsAwarded, 0, reason: 'stage 1 payout was reset');
      expect(run.stage, 2);

      run.addKill(isBoss: true);
      run.triggerVictory();

      expect(run.talents.coins, greaterThan(stage1Coins));
      expect(run.lastCoinsAwarded, greaterThan(0));
    });

    test('quitting a run early banks the coins it earned', () {
      final run = RunState(loadSaved: false);
      run.reset();
      run.startGame();
      run.addKill();

      run.abandonRun();
      final banked = run.talents.coins;
      expect(banked, greaterThan(0));

      // Calling it again must not double-pay.
      run.abandonRun();
      expect(run.talents.coins, banked);
    });

    test('difficulty scales enemy quantity only (1x / 3x / 9x)', () {
      expect(WaveDensity.easy.countScale, 1);
      expect(WaveDensity.medium.countScale, 3);
      expect(WaveDensity.hell.countScale, 9);
      expect(
        WaveDensity.medium.enemyMultiplier,
        closeTo(WaveDensity.easy.enemyMultiplier * 3, 1e-9),
      );
      expect(
        WaveDensity.hell.enemyMultiplier,
        closeTo(WaveDensity.easy.enemyMultiplier * 9, 1e-9),
      );

      final easy = WavePlan.forWave(7);
      final medium = WavePlan.forWave(7, density: WaveDensity.medium);
      final hell = WavePlan.forWave(7, density: WaveDensity.hell);

      expect(medium.count, closeTo(easy.count * 3, 3));
      expect(hell.count, closeTo(easy.count * 9, 9));
      // Difficulty never touches HP, damage, speed or boss counts.
      expect(medium.hpMul, easy.hpMul);
      expect(hell.hpMul, easy.hpMul);
      expect(medium.damageMul, easy.damageMul);
      expect(hell.damageMul, easy.damageMul);
      expect(hell.speedMul, easy.speedMul);
      expect(hell.bossCount, easy.bossCount);

      final easyBoss = WavePlan.forWave(10);
      final hellBoss = WavePlan.forWave(10, density: WaveDensity.hell);
      expect(hellBoss.minionCount, closeTo(easyBoss.minionCount * 9, 9));
      expect(hellBoss.bossCount, easyBoss.bossCount);

      // Per-kill rewards are identical across difficulties.
      expect(
        WaveDensity.hell.coinMultiplier,
        WaveDensity.easy.coinMultiplier,
      );
      final a = RunState(loadSaved: false)..reset();
      final b = RunState(loadSaved: false)
        ..reset()
        ..selectWaveDensity(WaveDensity.hell);
      for (var i = 0; i < 20; i++) {
        a.addKill();
        b.addKill();
      }
      expect(b.runCoins, a.runCoins);
    });
  });
}
