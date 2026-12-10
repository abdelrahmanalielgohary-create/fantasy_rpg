import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';

import '../core/palette.dart';
import 'entities/player.dart';
import 'world/room.dart';

/// Root of the game.
///
/// Structure note: everything that lives in the *world* is affected by the
/// camera; HUD and touch controls are added directly to the game root and stay
/// in screen space.
class RpgGame extends FlameGame with HasKeyboardHandlerComponents {
  /// How many world units tall the screen should show. The zoom is derived
  /// from this so the game looks identical on phone, tablet and desktop.
  static const double _visibleWorldHeight = 320;

  /// Higher = snappier camera. Frame-rate independent smoothing.
  static const double _cameraStiffness = 10;

  late final Room room;
  late final Player player;

  /// Created in [onLoad]; exposed so the player can read its input.
  JoystickComponent? _joystick;
  JoystickComponent get joystick => _joystick!;

  @override
  Color backgroundColor() => Palette.bg;

  @override
  Future<void> onLoad() async {
    Room.validateLayout();

    room = Room();
    await world.add(room);

    // Created before the player so the player can always read its input.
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
    // The camera has the highest priority, so anything added to the game root
    // is drawn *behind* the world. HUD-style components belong to the viewport.
    camera.viewport.add(_joystick!);
    _layoutTouchControls();

    player = Player(position: room.playerSpawn);
    await world.add(player);

    _updateZoom();
    _snapCameraToPlayer();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _updateZoom();
    _layoutTouchControls();
  }

  void _layoutTouchControls() {
    final joystick = _joystick;
    if (joystick == null || size.y <= 0) return;
    final viewportSize = camera.viewport.size;
    joystick.position = Vector2(26, viewportSize.y - 26);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _followPlayer(dt);
  }

  void _updateZoom() {
    if (size.y <= 0) return;
    camera.viewfinder.zoom = (size.y / _visibleWorldHeight).clamp(1.0, 6.0);
  }

  /// Desired camera center: the player, kept inside the room so the void is
  /// never visible.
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
    camera.viewfinder.position = _desiredCameraPosition();
  }

  void _followPlayer(double dt) {
    final target = _desiredCameraPosition();
    final current = camera.viewfinder.position;
    // Exponential smoothing: the same feel at 30, 60 or 120 fps.
    final t = 1 - math.exp(-_cameraStiffness * dt);
    camera.viewfinder.position = current + (target - current) * t;
  }
}
