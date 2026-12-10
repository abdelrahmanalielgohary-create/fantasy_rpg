import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter_test/flutter_test.dart';

/// Picks every card the current draft asks for.
void _drainDraft(RpgGame game) {
  var guard = 0;
  while (game.run.draft != null && guard++ < 10) {
    game.pickUpgrade(game.run.draft!.choices.first);
  }
}

void main() {
  final flameTester = FlameTester(RpgGame.new);

  flameTester.testGameWidget(
    'a level up opens a six-card draft and two picks close it',
    verify: (game, tester) async {
      // Exactly one level (7 xp for level 2).
      game.run.addEssence(8);
      expect(game.run.level, 2);
      expect(game.run.pendingLevelUps, 1);

      game.update(1 / 60);

      final draft = game.run.draft;
      expect(draft, isNotNull, reason: 'level up must open a card draft');
      expect(draft!.choices.length, 6);
      expect(draft.picksLeft, 2);
      expect(game.run.isDrafting, isTrue);

      game.pickUpgrade(draft.choices.first);
      expect(game.run.draft, isNotNull, reason: 'still one pick left');
      expect(game.run.taken.values.fold<int>(0, (a, b) => a + b), 1);

      game.pickUpgrade(game.run.draft!.choices.first);

      expect(game.run.isDrafting, isFalse);
      expect(game.run.pendingLevelUps, 0);
      expect(game.run.taken.values.fold<int>(0, (a, b) => a + b), 2);
    },
  );

  flameTester.testGameWidget(
    'level 5 opens a three-card legendary draft with a single pick',
    verify: (game, tester) async {
      // 7 + 10 + 13 + 16 = 46 xp lands exactly on level 5.
      game.run.addEssence(46);
      expect(game.run.level, 5);

      game.update(1 / 60);

      final draft = game.run.draft;
      expect(draft, isNotNull);
      expect(draft!.legendary, isTrue);
      expect(draft.choices.length, 3);
      expect(draft.picksLeft, 1);
    },
  );

  flameTester.testGameWidget(
    'every queued level up gets exactly one pick',
    verify: (game, tester) async {
      // 7 + 10 + 13 = 30 xp -> three level ups.
      game.run.addEssence(30);
      final levelUps = game.run.pendingLevelUps;
      expect(levelUps, 3);

      game.update(1 / 60);

      var picks = 0;
      var guard = 0;
      while (game.run.draft != null && guard++ < 30) {
        game.pickUpgrade(game.run.draft!.choices.first);
        picks++;
      }

      // Each level up opens its own two-pick draft.
      expect(picks, levelUps * 2);
      expect(game.run.pendingLevelUps, 0);
      expect(game.run.isDrafting, isFalse);
      expect(
        game.run.taken.values.fold<int>(0, (a, b) => a + b),
        levelUps * 2,
      );
    },
  );

  flameTester.testGameWidget(
    'restarting clears enemies, cards and health',
    verify: (game, tester) async {
      game.run.addEssence(40);
      game.update(1 / 60);
      _drainDraft(game);

      game.run.damagePlayer(10_000);
      expect(game.run.gameOver, isTrue);

      game.restartRun();

      expect(game.run.gameOver, isFalse);
      expect(game.run.hp, greaterThan(0));
      expect(game.run.level, 1);
      expect(game.run.taken, isEmpty);
      expect(game.run.wave, 1);
      expect(game.enemies, isEmpty);
    },
  );
}
