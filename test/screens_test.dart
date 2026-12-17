import 'package:fantasy_rpg/app/screens/pet_sanctuary.dart';
import 'package:fantasy_rpg/app/screens/skill_tree.dart';
import 'package:fantasy_rpg/core/pets.dart';
import 'package:fantasy_rpg/core/talents.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Widget child, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(1280, 720),
      builder: (context, _) => MaterialApp(
        home: Scaffold(backgroundColor: Colors.black, body: child),
      ),
    ),
  );
  // The tree has a repeating glow animation, so `pumpAndSettle` never settles.
  await tester.pump(const Duration(milliseconds: 120));
}

void main() {
  group('skill tree', () {
    testWidgets('every hero shows only their own tree', (tester) async {
      final progress = TalentProgress(coins: 100);

      await _pump(
        tester,
        SkillTreeScreen(progress: progress, heroId: 'alex'),
        const Size(1280, 720),
      );

      expect(
        find.byKey(const ValueKey<String>('talent_alex_blade_1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('talent_steve_blade_1')),
        findsNothing,
      );

      // Switch to Steve from the hero tabs.
      await tester.tap(find.byKey(const ValueKey<String>('hero_tab_steve')));
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.byKey(const ValueKey<String>('talent_steve_blade_1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('talent_alex_blade_1')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('buying a node spends coins and unlocks only that hero', (
      tester,
    ) async {
      final progress = TalentProgress(coins: 100);
      var changed = 0;

      await _pump(
        tester,
        SkillTreeScreen(
          progress: progress,
          heroId: 'alex',
          onChanged: () => changed++,
        ),
        const Size(1280, 720),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('talent_alex_blade_1')),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.byKey(const ValueKey<String>('buy_talent')));
      await tester.pump(const Duration(milliseconds: 120));

      final blade1 = allTalents.firstWhere((t) => t.id == 'alex_blade_1');
      expect(progress.isUnlocked(blade1), isTrue);
      expect(progress.coins, 100 - blade1.cost);
      expect(changed, 1);
      expect(progress.ownedFor('steve'), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a locked tier cannot be bought and keeps the coins', (
      tester,
    ) async {
      final progress = TalentProgress(coins: 100);

      await _pump(
        tester,
        SkillTreeScreen(progress: progress, heroId: 'steve'),
        const Size(1280, 720),
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('talent_steve_blade_2')),
      );
      await tester.pump(const Duration(milliseconds: 120));

      final buy = tester.widget<ElevatedButton>(
        find.byKey(const ValueKey<String>('buy_talent')),
      );
      expect(buy.onPressed, isNull);
      expect(progress.coins, 100);
      expect(find.textContaining('مقفولة'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tree and details fit a phone-sized screen', (tester) async {
      final progress = TalentProgress(coins: 50);
      await _pump(
        tester,
        SkillTreeScreen(progress: progress, heroId: 'steve'),
        const Size(390, 844),
      );

      expect(
        find.byKey(const ValueKey<String>('talent_steve_blade_1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('buy_talent')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tree and details fit a landscape phone', (tester) async {
      final progress = TalentProgress(coins: 50);
      await _pump(
        tester,
        SkillTreeScreen(progress: progress, heroId: 'steve'),
        const Size(844, 390),
      );

      expect(
        find.byKey(const ValueKey<String>('talent_steve_blade_1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('buy_talent')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('summary is calculated for the selected hero', (tester) async {
      final progress = TalentProgress(coins: 500);
      for (final talent in allTalents.where(
        (t) => t.heroId == 'arthur' && t.branch == TalentBranch.guardian,
      )) {
        expect(progress.unlock(talent), isTrue);
      }

      await _pump(
        tester,
        SkillTreeScreen(progress: progress, heroId: 'arthur'),
        const Size(1280, 720),
      );

      expect(find.textContaining('إجمالي مكافآت آرثر'), findsOneWidget);
      expect(progress.hpFlatFor('arthur'), 30 + 60 + 100 + 160);
      expect(progress.hpFlatFor('steve'), 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('pet sanctuary', () {
    testWidgets('buying a pet spends coins, unlocks and equips it', (
      tester,
    ) async {
      final run = RunState(loadSaved: false)
        ..talents = TalentProgress(coins: 200)
        ..pets = PetProgress();

      await _pump(tester, PetSanctuaryScreen(run: run), const Size(1280, 720));

      expect(find.text('الذئب الرمادي'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('pet_buy_cat')), findsOneWidget);

      final cat = petBlueprints[PetType.cat]!;
      await tester.tap(find.byKey(const ValueKey<String>('pet_buy_cat')));
      await tester.pump(const Duration(milliseconds: 120));

      expect(run.pets.isUnlocked(PetType.cat), isTrue);
      expect(run.pets.selected, PetType.cat);
      expect(run.talents.coins, 200 - cat.unlockCost);
      expect(tester.takeException(), isNull);
    });

    testWidgets('upgrading raises the level and scales damage', (tester) async {
      final run = RunState(loadSaved: false)
        ..talents = TalentProgress(coins: 200)
        ..pets = PetProgress();

      await _pump(tester, PetSanctuaryScreen(run: run), const Size(1280, 720));

      await tester.tap(find.byKey(const ValueKey<String>('pet_upgrade_wolf')));
      await tester.pump(const Duration(milliseconds: 120));

      expect(run.pets.levelOf(PetType.wolf), 2);
      expect(run.talents.coins, 200 - 25);
      expect(run.pets.damageScale(PetType.wolf), greaterThan(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('sanctuary cards fit a phone-sized screen', (tester) async {
      final run = RunState(loadSaved: false)
        ..talents = TalentProgress(coins: 200)
        ..pets = PetProgress();

      await _pump(tester, PetSanctuaryScreen(run: run), const Size(390, 844));
      expect(find.text('الذئب الرمادي'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('locked pets cannot be equipped', (tester) async {
      final run = RunState(loadSaved: false)
        ..talents = TalentProgress(coins: 200)
        ..pets = PetProgress();

      await _pump(tester, PetSanctuaryScreen(run: run), const Size(1280, 720));

      expect(
        find.byKey(const ValueKey<String>('pet_equip_spirit')),
        findsNothing,
      );
      expect(run.pets.selected, PetType.wolf);
      expect(tester.takeException(), isNull);
    });
  });
}
