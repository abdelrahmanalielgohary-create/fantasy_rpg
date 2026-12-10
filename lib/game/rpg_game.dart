import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/experimental.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart' show EdgeInsets;

import '../core/palette.dart';
import 'entities/player.dart';
import 'ui/hud.dart';
import 'world/room.dart';

/// Root of the game.
///
/// Structure note: everything that lives in the *world* is affected by the
/// camera; HUD and touch controls are added directly to the game root and stay
/// in screen space.
class RpgGame extends FlameGame with HasKeyboardHandlerComponents {
  /// How many world units tall the screen should show. The zoom is derived
  /// from this so the game looks identical on phone, tablet and desktop.
  static const double _visibleWorldHeight = 260;

  late final Room room;
  late final Player player;
  late final JoystickComponent joystick;

  @override
  Color backgroundColor() => Palette.bg;

  @override
  Future<void> onLoad() async {
    Room.validateLayout();

    room = Room();
    await world.add(room);

    player = Player(position: room.playerSpawn);
    await world.add(player);

    camera.follow(player, maxSpeed: 12);
    camera.setBounds(
      Rectangle.fromLTRB(0, 0, room.mapSize.x, room.mapSize.y),
    );
    _updateZoom();

    joystick = JoystickComponent(
      knob: CircleComponent(
        radius: 22,
        paint: Paint()..color = Palette.accent.withValues(alpha: 0.55),
      ),
      background: CircleComponent(
        radius: 58,
        paint: Paint()..color = const Color(0x22000000),
      ),
      margin: const EdgeInsets.only(left: 26, bottom: 26),
      anchor: Anchor.bottomLeft,
    );
    add(joystick);

    add(Hud());
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _updateZoom();
  }

  void _updateZoom() {
    final height = size.y;
    if (height <= 0) return;
    camera.viewfinder.zoom =
        (height / _visibleWorldHeight).clamp(1.0, 6.0);
  }
}
