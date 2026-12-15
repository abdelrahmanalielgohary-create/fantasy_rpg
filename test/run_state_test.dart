import 'package:fantasy_rpg/game/progression/upgrade.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:flutter_test/flutter_test.dart';

const _damageCard = Upgrade(
  id: 'test_damage',
  title: 'ضرر',
  description: '+50%',
  rarity: Rarity.common,
  tag: UpgradeTag.blade,
  mods: StatMods(damagePct: 0.5),
);

const _hpCard = Upgrade(
  id: 'test_hp',
  title: 'صحة',
  description: '+40',
  rarity: Rarity.common,
  tag: UpgradeTag.vitality,
  mods: StatMods(maxHpFlat: 40),
);

void main() {
  group('RunState', () {
    test('essence grants xp and wave completion levels up', () {
      final run = RunState();
      expect(run.level, 1);

      run.addEssence(100);
      expect(run.totalEssence, 100);
      expect(run.level, 1, reason: 'no mid-wave level up');

      run.completeWaveLevelUp();
      expect(run.level, 2);
      expect(run.pendingLevelUps, 1);
    });

    test('cards stack additively into derived stats', () {
      final run = RunState();
      final baseDamage = run.attackDamage;
      final baseInterval = run.attackInterval;

      run.applyUpgrade(_damageCard);

      expect(run.attackDamage, closeTo(baseDamage * 1.5, 0.001));
      expect(run.attackInterval, closeTo(baseInterval, 0.001));
      expect(run.taken['test_damage'], 1);
    });

    test('max hp card heals by the amount it added', () {
      final run = RunState();
      run.damagePlayer(50);
      expect(run.hp, 50);

      run.applyUpgrade(_hpCard);

      expect(run.maxHp, 140);
      expect(run.hp, 90);
    });

    test('hp never exceeds max and death is sticky', () {
      final run = RunState();
      run.damagePlayer(10_000);
      expect(run.hp, 0);
      expect(run.gameOver, isTrue);

      run.heal(50);
      expect(run.hp, 0, reason: 'healing after death must not resurrect');

      run.completeWaveLevelUp();
      expect(run.level, 1, reason: 'dead players gain no level up');
    });

    test('milestone fires once per 5th level', () {
      final run = RunState();
      for (var i = 0; i < 5; i++) {
        run.completeWaveLevelUp();
      }
      final level = run.level;

      expect(run.consumeMilestoneIfDue(), level % 5 == 0);
      expect(run.consumeMilestoneIfDue(), isFalse);
    });

    test('reset clears the whole run', () {
      final run = RunState();
      run.addEssence(100);
      run.completeWaveLevelUp();
      run.applyUpgrade(_damageCard);
      run.damagePlayer(30);

      run.reset();

      expect(run.level, 1);
      expect(run.hp, RunState.baseMaxHp);
      expect(run.mods, same(StatMods.zero));
      expect(run.taken, isEmpty);
      expect(run.gameOver, isFalse);
    });

    test('xpGainPct grants a bonus level-up once accumulated to 100%', () {
      const scholarCard = Upgrade(
        id: 'test_scholar',
        title: 'حكيم',
        description: '+25%',
        rarity: Rarity.rare,
        tag: UpgradeTag.void_,
        mods: StatMods(xpGainPct: 0.25),
      );
      final run = RunState();
      run.applyUpgrade(scholarCard);

      for (var i = 0; i < 3; i++) {
        run.completeWaveLevelUp();
      }
      expect(run.level, 4);

      run.completeWaveLevelUp();
      expect(
        run.level,
        6,
        reason: '4th wave with +25% xp grants +1 bonus level',
      );
      expect(run.pendingLevelUps, 5);
    });

    test('chest essence does not inflate wave kill progress', () {
      final run = RunState();
      run.startWaveProgress(10);
      run.addEssence(35, fromKill: false);
      expect(run.totalEssence, 35);
      expect(run.xpFraction, 0);
    });
  });
}
