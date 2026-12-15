import 'package:fantasy_rpg/game/entities/fireball.dart';
import 'package:fantasy_rpg/game/entities/tornado.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:flame/components.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Picks every card the current draft asks for.
void _drainDraft(RpgGame game) {
  var guard = 0;
  while (game.run.draft != null && guard++ < 10) {
    game.pickUpgrade(game.run.draft!.choices.first);
  }
}

void main() {
  final flameTester = FlameTester(() => RpgGame(autoStart: true));

  flameTester.testGameWidget(
    'a level up opens a six-card draft and two picks close it',
    verify: (game, tester) async {
      game.run.completeWaveLevelUp();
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
      for (var i = 0; i < 4; i++) {
        game.run.completeWaveLevelUp();
      }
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
      for (var i = 0; i < 3; i++) {
        game.run.completeWaveLevelUp();
      }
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
      expect(game.run.taken.values.fold<int>(0, (a, b) => a + b), levelUps * 2);
    },
  );

  flameTester.testGameWidget(
    'restarting clears enemies, cards and health',
    verify: (game, tester) async {
      game.run.completeWaveLevelUp();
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

  flameTester.testGameWidget(
    'camera shake offsets the camera and decays back to focus',
    verify: (game, tester) async {
      game.snapCameraToPlayer();
      final base = game.camera.viewfinder.position.clone();

      game.addShake(8, 0.25);
      game.update(1 / 60);
      final shaken = game.camera.viewfinder.position.clone();
      expect(shaken.distanceTo(base), greaterThan(0));

      for (var i = 0; i < 30; i++) {
        game.update(1 / 60);
      }
      expect(game.camera.viewfinder.position.distanceTo(base), lessThan(0.01));
    },
  );

  flameTester.testGameWidget(
    'pressing space triggers the ultimate ability',
    verify: (game, tester) async {
      expect(game.run.canUseUltimate, isTrue);

      game.player.onKeyEvent(
        KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.space,
          logicalKey: LogicalKeyboardKey.space,
          timeStamp: Duration.zero,
        ),
        {LogicalKeyboardKey.space},
      );

      expect(game.run.canUseUltimate, isFalse);
    },
  );

  flameTester.testGameWidget(
    'restartRun clears lingering projectiles and tornadoes',
    verify: (game, tester) async {
      await game.world.add(
        Fireball(
          position: game.player.position.clone(),
          direction: Vector2(1, 0),
          damage: 5,
        ),
      );
      await game.world.add(
        Tornado(position: game.player.position.clone(), damage: 10),
      );

      game.restartRun();
      game.update(1 / 60);

      expect(game.world.children.whereType<Fireball>(), isEmpty);
      expect(game.world.children.whereType<Tornado>(), isEmpty);
    },
  );
}
