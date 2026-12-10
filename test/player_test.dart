import 'package:fantasy_rpg/game/entities/player.dart';
import 'package:fantasy_rpg/game/rpg_game.dart';
import 'package:flame_test/flame_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

KeyDownEvent _keyDown(LogicalKeyboardKey key, PhysicalKeyboardKey physical) =>
    KeyDownEvent(
      physicalKey: physical,
      logicalKey: key,
      timeStamp: Duration.zero,
    );

void main() {
  final flameTester = FlameTester(RpgGame.new);

  flameTester.testGameWidget(
    'player spawns on the walkable spawn tile',
    verify: (game, tester) async {
      expect(game.player.position, game.room.playerSpawn);
      expect(game.room.collides(game.player.hitbox), isFalse);
    },
  );

  flameTester.testGameWidget(
    'holding right moves the player right and the camera follows',
    verify: (game, tester) async {
      final startX = game.player.position.x;
      final startCameraX = game.camera.viewfinder.position.x;

      game.player.onKeyEvent(
        _keyDown(LogicalKeyboardKey.keyD, PhysicalKeyboardKey.keyD),
        {LogicalKeyboardKey.keyD},
      );
      for (var i = 0; i < 10; i++) {
        game.update(1 / 60);
      }

      expect(game.player.position.x, greaterThan(startX));
      expect(game.camera.viewfinder.position.x,
          greaterThanOrEqualTo(startCameraX));
    },
  );

  flameTester.testGameWidget(
    'player cannot walk through a wall',
    verify: (game, tester) async {
      final startY = game.player.position.y;

      // Push up into the inner box; the wall must stop the player.
      game.player.onKeyEvent(
        _keyDown(LogicalKeyboardKey.keyW, PhysicalKeyboardKey.keyW),
        {LogicalKeyboardKey.keyW},
      );
      for (var i = 0; i < 180; i++) {
        game.update(1 / 60);
        expect(game.room.collides(game.player.hitbox), isFalse);
      }

      expect(game.player.position.y, lessThan(startY));
    },
  );

  flameTester.testGameWidget(
    'diagonal movement is not faster than straight movement',
    verify: (game, tester) async {
      final start = game.player.position.clone();
      game.player.onKeyEvent(
        _keyDown(LogicalKeyboardKey.keyD, PhysicalKeyboardKey.keyD),
        {LogicalKeyboardKey.keyD, LogicalKeyboardKey.keyS},
      );
      game.update(0.5);
      final delta = game.player.position - start;
      expect(delta.length,
          lessThanOrEqualTo(Player.walkSpeed * 0.5 + 0.001));
    },
  );
}
