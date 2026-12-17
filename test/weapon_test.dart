import 'dart:math' as math;

import 'package:fantasy_rpg/app/screens/equipment_screen.dart';
import 'package:fantasy_rpg/core/save_manager.dart';
import 'package:fantasy_rpg/data/datasources/local_save_data_source.dart';
import 'package:fantasy_rpg/core/hero.dart';
import 'package:fantasy_rpg/game/entities/enemy.dart';
import 'package:fantasy_rpg/game/entities/hero_bolt.dart';
import 'package:fantasy_rpg/game/entities/loot_drop.dart';
import 'package:fantasy_rpg/game/equipment/equipment.dart';
import 'package:fantasy_rpg/game/progression/upgrade.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Enemy> _spawnAt(
  RpgGame game,
  Vector2 offset, {
  EnemyKind kind = EnemyKind.slime,
}) async {
  final enemy = Enemy(
    kind: kind,
    position: game.player.position + offset,
    hpMul: 1,
    damageMul: 1,
  );
  game.enemies.add(enemy);
  await game.world.add(enemy);
  return enemy;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('equipment catalog', () {
    test('ids are unique and every slot has a starter + full rarity spread', () {
      final ids = EquipmentCatalog.all.map((item) => item.id).toList();
      expect(ids.toSet().length, ids.length);

      for (final slot in EquipmentSlot.values) {
        final items = EquipmentCatalog.forSlot(slot);
        expect(items, isNotEmpty);
        expect(
          items.any((item) => item.rarity == Rarity.common),
          isTrue,
          reason: '$slot needs at least one common drop',
        );
        expect(
          items.any((item) => item.rarity == Rarity.legendary),
          isTrue,
          reason: '$slot needs a legendary chase item',
        );
        final starterId = EquipmentCatalog.defaultEquipped[slot];
        expect(starterId, isNotNull);
        expect(
          items.any((item) => item.id == starterId),
          isTrue,
          reason: 'default item for $slot must exist in the catalog',
        );
      }
    });

    test('every weapon class is represented by at least one weapon', () {
      final classes = EquipmentCatalog.forSlot(EquipmentSlot.weapon)
          .map((item) => item.weaponClass)
          .toSet();
      for (final weaponClass in WeaponClass.values) {
        expect(
          classes.contains(weaponClass),
          isTrue,
          reason: 'no weapon uses $weaponClass',
        );
      }
      expect(
        EquipmentCatalog.forSlot(EquipmentSlot.armor)
            .every((item) => item.weaponClass == null),
        isTrue,
      );
    });

    test('every item has a name and description', () {
      for (final item in EquipmentCatalog.all) {
        expect(item.name.trim(), isNotEmpty, reason: item.id);
        expect(item.description.trim(), isNotEmpty, reason: item.id);
      }
    });

    test('weapon classes define distinct combat styles', () {
      expect(WeaponClass.staff.isRanged, isTrue);
      expect(WeaponClass.bow.isRanged, isTrue);
      expect(WeaponClass.sword.isRanged, isFalse);
      expect(WeaponClass.bow.pierce, greaterThan(0));
      expect(
        WeaponClass.daggers.intervalMul,
        lessThan(WeaponClass.sword.intervalMul),
      );
      expect(
        WeaponClass.staff.reachMul,
        greaterThan(WeaponClass.sword.reachMul),
      );
      expect(
        WeaponClass.spear.knockbackMul,
        greaterThan(WeaponClass.sword.knockbackMul),
      );
    });
  });

  group('equipment loadout', () {
    test('starter loadout owns and equips the three starter items', () {
      final loadout = EquipmentLoadout.starter();
      expect(loadout.owned, EquipmentCatalog.starterIds);
      expect(loadout.weapon.id, EquipmentCatalog.starterWeaponId);
      expect(loadout.armor.id, EquipmentCatalog.starterArmorId);
      expect(loadout.charm.id, EquipmentCatalog.starterCharmId);
      expect(loadout.weaponClass, WeaponClass.sword);
    });

    test('locked items cannot be equipped until granted', () {
      final loadout = EquipmentLoadout.starter();
      expect(loadout.equip('titan_armor'), isFalse);
      expect(loadout.armor.id, EquipmentCatalog.starterArmorId);

      expect(loadout.grant('titan_armor'), isTrue);
      expect(loadout.grant('titan_armor'), isFalse, reason: 'no duplicates');
      expect(loadout.equip('titan_armor'), isTrue);
      expect(loadout.armor.id, 'titan_armor');
      expect(loadout.isEquipped('titan_armor'), isTrue);
    });

    test('mods are the sum of the three equipped items', () {
      final loadout = EquipmentLoadout(
        owned: {'titan_armor', 'flame_staff'},
        equipped: {
          EquipmentSlot.weapon: 'flame_staff',
          EquipmentSlot.armor: 'titan_armor',
        },
      );
      final mods = loadout.mods;
      expect(mods.damagePct, closeTo(0.08, 1e-9));
      expect(mods.maxHpFlat, closeTo(120, 1e-9));
      expect(mods.regenPerSecond, closeTo(1.0, 1e-9));
      expect(mods.critDamage, closeTo(0.10, 1e-9));
    });

    test('constructor ignores equipped items that are not owned', () {
      final loadout = EquipmentLoadout(
        equipped: {EquipmentSlot.weapon: 'dawn_greatsword'},
      );
      expect(loadout.weapon.id, EquipmentCatalog.starterWeaponId);
    });

    test('copy is independent from the original', () {
      final loadout = EquipmentLoadout.starter()..grant('royal_spear');
      final copy = loadout.copy()..equip('royal_spear');
      expect(loadout.weapon.id, EquipmentCatalog.starterWeaponId);
      expect(copy.weapon.id, 'royal_spear');
    });
  });

  group('loot drops', () {
    test('rollDrop only offers items the player does not own yet', () {
      final random = math.Random(7);
      final loadout = EquipmentLoadout.starter();
      final seen = <String>{};
      for (var i = 0; i < 300; i++) {
        final item = EquipmentCatalog.rollDrop(random, loadout);
        expect(item, isNotNull);
        expect(loadout.owns(item!.id), isFalse);
        seen.add(item.id);
      }
      expect(seen.length, greaterThan(3));
    });

    test('rollDrop returns null once the collection is complete', () {
      final loadout = EquipmentLoadout(
        owned: EquipmentCatalog.all.map((item) => item.id).toSet(),
      );
      expect(EquipmentCatalog.rollDrop(math.Random(1), loadout), isNull);
    });

    test('boss drops favour rare and better over normal drops', () {
      final normalHigh = <int>[];
      final bossHigh = <int>[];
      for (var seed = 0; seed < 40; seed++) {
        final normal = EquipmentCatalog.rollDrop(
          math.Random(seed),
          EquipmentLoadout.starter(),
        )!;
        final boss = EquipmentCatalog.rollDrop(
          math.Random(seed),
          EquipmentLoadout.starter(),
          boss: true,
        )!;
        if (normal.rarity.index >= Rarity.epic.index) {
          normalHigh.add(normal.rarity.index);
        }
        if (boss.rarity.index >= Rarity.epic.index) {
          bossHigh.add(boss.rarity.index);
        }
      }
      expect(bossHigh.length, greaterThan(normalHigh.length));
    });
  });

  group('weapons in RunState', () {
    test('heroes have distinct weapon affinities', () {
      final run = RunState(loadSaved: false);
      expect(run.selectedHero.id, 'steve');
      expect(run.preferredWeapon, WeaponClass.sword);
      expect(run.weaponAffinityActive, isTrue);
      expect(run.weaponAffinityMul, closeTo(1.12, 1e-9));

      run.loadout.grant('flame_staff');
      expect(run.equipItem('flame_staff'), isTrue);
      expect(run.weaponClass, WeaponClass.staff);
      expect(run.weaponAffinityActive, isFalse);
      expect(run.weaponAffinityMul, 1.0);
    });

    test('alex and arthur get affinity for staff and spear respectively', () {
      final run = RunState(loadSaved: false);
      final alex = availableHeroes.firstWhere((h) => h.id == 'alex');
      final arthur = availableHeroes.firstWhere((h) => h.id == 'arthur');

      run.selectHero(alex);
      run.loadout.grant('flame_staff');
      run.equipItem('flame_staff');
      expect(run.weaponAffinityActive, isTrue);

      run.selectHero(arthur);
      expect(run.weaponAffinityActive, isFalse);
      run.loadout.grant('royal_spear');
      run.equipItem('royal_spear');
      expect(run.weaponAffinityActive, isTrue);
    });

    test('weapon class changes damage, speed and reach', () {
      final sword = RunState(loadSaved: false);
      final swordDamage = sword.attackDamage;
      final swordInterval = sword.attackInterval;
      final swordRange = sword.attackRange;

      final daggers = RunState(loadSaved: false)
        ..loadout.grant('twin_daggers');
      daggers.equipItem('twin_daggers');
      expect(daggers.attackInterval, lessThan(swordInterval * 0.6));
      expect(daggers.attackDamage, lessThan(swordDamage));
      expect(daggers.attackRange, lessThan(swordRange));

      final staff = RunState(loadSaved: false)..loadout.grant('flame_staff');
      staff.equipItem('flame_staff');
      expect(staff.attackRange, greaterThan(swordRange * 3));

      final arthur = availableHeroes.firstWhere((h) => h.id == 'arthur');
      final arthurSword = RunState(loadSaved: false)..selectHero(arthur);
      final spear = RunState(loadSaved: false)
        ..selectHero(arthur)
        ..loadout.grant('royal_spear');
      spear.equipItem('royal_spear');
      expect(spear.attackDamage, greaterThan(arthurSword.attackDamage));
    });

    test('equipment stats are folded into totalMods', () {
      final run = RunState(loadSaved: false);
      final baseHp = run.maxHp;
      final baseCrit = run.critChance;
      run.loadout.grant('titan_armor');
      run.loadout.grant('hawk_charm');
      run.equipItem('titan_armor');
      run.equipItem('hawk_charm');

      expect(run.totalMods.maxHpFlat, closeTo(120, 1e-9));
      expect(run.maxHp, closeTo(baseHp + 120, 1e-9));
      expect(run.critChance, greaterThan(baseCrit));
      expect(run.totalMods.regenPerSecond, closeTo(1.0, 1e-9));
    });

    test('grantRandomEquipment adds to the collection and shows a toast', () {
      final run = RunState(loadSaved: false);
      final before = run.loadout.owned.length;
      final item = run.grantRandomEquipment();
      expect(item, isNotNull);
      expect(run.loadout.owned.length, before + 1);
      expect(run.loadout.owns(item!.id), isTrue);
      expect(run.lootToast, contains(item.name));
    });

    test('complete collection converts drops into coins', () {
      final run = RunState(loadSaved: false);
      for (final item in EquipmentCatalog.all) {
        run.loadout.grant(item.id);
      }
      final coinsBefore = run.runCoins;
      expect(run.grantRandomEquipment(boss: true), isNull);
      expect(run.runCoins, coinsBefore + 30);
      expect(run.lootToast, isNotNull);
    });

    test('ultimate power scales with combo tier and weapon rarity', () {
      final run = RunState(loadSaved: false);
      final base = run.ultimatePower;
      for (var i = 0; i < 10; i++) {
        run.combo.registerKill();
      }
      expect(run.ultimatePower, greaterThan(base));

      final legendary = RunState(loadSaved: false)
        ..loadout.grant('dawn_greatsword');
      legendary.equipItem('dawn_greatsword');
      expect(legendary.ultimatePower, greaterThan(base));
    });

    test('reset keeps equipment but clears run cards', () {
      final run = RunState(loadSaved: false);
      run.loadout.grant('flame_staff');
      run.equipItem('flame_staff');
      run.applyUpgrade(
        const Upgrade(
          id: 'x',
          title: 'x',
          description: 'x',
          rarity: Rarity.common,
          tag: UpgradeTag.blade,
          mods: StatMods(damagePct: 0.5),
        ),
      );
      run.reset();
      expect(run.weaponClass, WeaponClass.staff);
      expect(run.loadout.owns('flame_staff'), isTrue);
      expect(run.mods, same(StatMods.zero));
    });
  });

  group('equipment persistence', () {
    test('loadout survives save → load through LocalSaveDataSource', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final data = LocalSaveDataSource();
      await data.saveEquipmentData(
        owned: {'flame_staff', 'titan_armor'},
        equipped: {'weapon': 'flame_staff', 'armor': 'titan_armor'},
      );
      final loaded = await data.loadEquipmentData();
      expect(loaded.owned, containsAll(<String>['flame_staff', 'titan_armor']));
      expect(loaded.equipped['weapon'], 'flame_staff');
      expect(loaded.equipped['armor'], 'titan_armor');
    });

    test('SaveManager.saveEquipment persists the loadout', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final loadout = EquipmentLoadout.starter()
        ..grant('hunter_bow')
        ..equip('hunter_bow');
      await SaveManager.saveEquipment(loadout);
      final data = await LocalSaveDataSource().loadEquipmentData();
      expect(data.owned, contains('hunter_bow'));
      expect(data.equipped['weapon'], 'hunter_bow');
    });
  });

  group('weapon combat', () {
    final flameTester = FlameTester(() => RpgGame(autoStart: true));

    flameTester.testGameWidget(
      'staff fires a bolt that damages an enemy beyond melee reach',
      verify: (game, tester) async {
        game.run.loadout.grant('flame_staff');
        game.run.equipItem('flame_staff');
        // Row 10 of the castle is open to the right of the spawn tile.
        final enemy = await _spawnAt(game, Vector2(150, 0));

        game.player.tryAttack();
        expect(game.world.children.whereType<HeroBolt>(), isNotEmpty);

        for (var i = 0; i < 45; i++) {
          game.update(1 / 60);
        }
        expect(enemy.hp, lessThan(enemy.maxHp));
      },
    );

    flameTester.testGameWidget(
      'bow arrow pierces through two lined-up enemies',
      verify: (game, tester) async {
        game.run.loadout.grant('hunter_bow');
        game.run.equipItem('hunter_bow');
        final first = await _spawnAt(game, Vector2(110, 0));
        final second = await _spawnAt(game, Vector2(140, 0));

        game.player.tryAttack();
        for (var i = 0; i < 34; i++) {
          game.update(1 / 60);
        }
        expect(first.hp, lessThan(first.maxHp));
        expect(second.hp, lessThan(second.maxHp));
      },
    );

    flameTester.testGameWidget(
      'sword swing stays short range: far enemies are ignored',
      verify: (game, tester) async {
        final far = await _spawnAt(game, Vector2(150, 0));
        for (var i = 0; i < 20; i++) {
          game.update(1 / 60);
        }
        expect(far.hp, far.maxHp);
      },
    );

    flameTester.testGameWidget(
      'boss kill drops loot and walking over it grants an item',
      verify: (game, tester) async {
        final boss = await _spawnAt(
          game,
          Vector2(12, 0),
          kind: EnemyKind.boss,
        );
        final before = game.run.loadout.owned.length;

        game.onEnemyKilled(boss);
        expect(game.world.children.whereType<LootDrop>(), isNotEmpty);

        for (var i = 0; i < 10; i++) {
          game.update(1 / 60);
        }
        expect(game.run.loadout.owned.length, before + 1);
        expect(game.run.lootToast, isNotNull);
      },
    );

    flameTester.testGameWidget(
      'staff ultimate fires a ring of hero bolts',
      verify: (game, tester) async {
        game.run.loadout.grant('flame_staff');
        game.run.equipItem('flame_staff');
        game.useUltimate();
        final bolts = game.world.children.whereType<HeroBolt>().length;
        expect(bolts, greaterThanOrEqualTo(8));
      },
    );

    flameTester.testGameWidget(
      'bow ultimate fires a volley at nearby enemies',
      verify: (game, tester) async {
        game.run.loadout.grant('hunter_bow');
        game.run.equipItem('hunter_bow');
        await _spawnAt(game, Vector2(0, 90));
        await _spawnAt(game, Vector2(60, 0));
        game.useUltimate();
        final arrows = game.world
            .children
            .whereType<HeroBolt>()
            .where((bolt) => bolt.visual == HeroBoltVisual.arrow)
            .length;
        expect(arrows, greaterThanOrEqualTo(2));
      },
    );
  });

  group('equipment screen', () {
    testWidgets('lists slots, equips owned items and locks unowned ones', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final run = RunState(loadSaved: false)..loadout.grant('flame_staff');
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(1280, 720),
          builder: (context, _) => MaterialApp(home: EquipmentScreen(run: run)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('العتاد'), findsOneWidget);
      expect(find.text('سيف الحديد'), findsWidgets);

      await tester.tap(find.text('عصا اللهب').first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(run.weaponClass, WeaponClass.staff);
    });
  });
}
