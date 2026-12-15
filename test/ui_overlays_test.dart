import 'package:fantasy_rpg/game/progression/upgrade.dart';
import 'package:fantasy_rpg/game/progression/upgrade_pool.dart';
import 'package:fantasy_rpg/game/run/run_state.dart';
import 'package:fantasy_rpg/ui/card_draft_overlay.dart';
import 'package:fantasy_rpg/ui/game_over_overlay.dart';
import 'package:fantasy_rpg/ui/hud_overlay.dart';
import 'package:fantasy_rpg/ui/pause_overlay.dart';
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
      builder: (context, _) => MaterialApp(home: Scaffold(body: child)),
    ),
  );
}

void main() {
  testWidgets('draft renders every offered card and reports the pick', (
    tester,
  ) async {
    final run = RunState();
    run.beginWave(3);
    final offer = UpgradePool().roll(
      level: 1,
      taken: const {},
      milestone: false,
    );
    run.setDraft(offer);

    Upgrade? picked;
    await _pump(
      tester,
      CardDraftOverlay(run: run, onPick: (u) => picked = u),
      const Size(1280, 720),
    );

    expect(offer.choices.length, 6);
    for (final upgrade in offer.choices) {
      expect(find.text(upgrade.title), findsOneWidget);
    }
    expect(find.textContaining('اختر تطويرين'), findsOneWidget);
    // No RenderFlex overflow or layout exception was thrown.
    expect(tester.takeException(), isNull);

    await tester.tap(find.text(offer.choices.first.title));
    await tester.pump();

    expect(picked, same(offer.choices.first));
  });

  testWidgets('legendary draft shows its own title', (tester) async {
    final run = RunState();
    run.beginWave(10);
    run.setDraft(
      UpgradePool().roll(level: 5, taken: const {}, milestone: true),
    );

    await _pump(
      tester,
      CardDraftOverlay(run: run, onPick: (_) {}),
      const Size(960, 540),
    );

    expect(find.textContaining('أسطوري'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('draft fits a phone in landscape without clipping', (
    tester,
  ) async {
    final run = RunState();
    run.beginWave(4);
    run.setDraft(
      UpgradePool().roll(level: 1, taken: const {}, milestone: false),
    );

    await _pump(
      tester,
      CardDraftOverlay(run: run, onPick: (_) {}),
      const Size(740, 360),
    );

    expect(find.byType(GridView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hud fits a small phone screen', (tester) async {
    final run = RunState();
    run.beginWave(7);
    run.addEssence(40);
    run.damagePlayer(33);

    await _pump(
      tester,
      HudOverlay(
        run: run,
        dodgeCharge: ValueNotifier<double>(0),
        onUltimate: () {},
        onPause: () {},
        onDodge: () {},
      ),
      const Size(740, 360),
    );

    expect(find.text('${run.wave}'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pause overlay shows the coins kept when quitting', (
    tester,
  ) async {
    final run = RunState(loadSaved: false)
      ..reset()
      ..startGame();
    run.addKill();
    run.addKill();
    run.pause();

    await _pump(
      tester,
      PauseOverlay(
        run: run,
        onResume: () {},
        onRestart: () {},
        onMainMenu: () {},
      ),
      const Size(740, 360),
    );

    expect(find.textContaining('عملات بتتحفظ'), findsOneWidget);
    expect(find.textContaining('+'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('game over overlay shows the run summary', (tester) async {
    final run = RunState();
    run.beginWave(9);
    run.damagePlayer(10_000);

    await _pump(
      tester,
      GameOverOverlay(run: run, onRestart: () {}, onMainMenu: () {}),
      const Size(960, 540),
    );

    expect(find.text('انتهت الجولة'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
