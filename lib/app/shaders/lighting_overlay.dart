import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';

import '../../game/rpg_game.dart';

/// Dynamic lighting + vignette, drawn in screen space on top of the world.
///
/// This is a `dart:ui` gradient shader (`ui.Gradient.radial`), not a fragment
/// shader asset: it compiles on every platform (including web) with zero build
/// steps, while still giving the run a torch-lit, "you are here" feel that a
/// flat Canvas2D room cannot.
///
/// The component lives in the camera viewport, so it renders after the world
/// but before the joystick, and it projects the player's world position into
/// screen pixels every frame to keep the light glued to them.
class LightingOverlay extends PositionComponent with HasGameReference<RpgGame> {
  LightingOverlay() : super(priority: -10, anchor: Anchor.topLeft);

  /// Multiplier applied to the zoom so the torch scales with the camera.
  static const double torchWorldRadius = 168;

  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;

    final viewportSize = game.camera.viewport.size;
    if (size.x != viewportSize.x || size.y != viewportSize.y) {
      size.setFrom(viewportSize);
    }
  }

  @override
  void render(ui.Canvas canvas) {
    if (size.x <= 0 || size.y <= 0) return;

    final zoom = game.camera.viewfinder.zoom;
    final camera = game.camera.viewfinder.position;
    final lightWorld = game.player.position;

    final center = ui.Offset(
      (lightWorld.x - camera.x) * zoom + size.x / 2,
      (lightWorld.y - camera.y) * zoom + size.y / 2,
    );

    // Gentle torch flicker: two incommensurate sines so it never looks like a
    // loop, plus a soft pulse on boss waves.
    final flicker =
        1 + math.sin(_time * 3.1) * 0.015 + math.sin(_time * 7.7) * 0.008;
    final radius = math.max(80.0, torchWorldRadius * zoom * flicker);

    final rect = ui.Rect.fromLTWH(0, 0, size.x, size.y);
    final shader = ui.Gradient.radial(
      center,
      radius,
      const <ui.Color>[
        ui.Color(0x00000000),
        ui.Color(0x08000000),
        ui.Color(0x73000812),
      ],
      const <double>[0.0, 0.42, 1.0],
    );

    canvas.drawRect(rect, ui.Paint()..shader = shader);

    // Warm inner light so the player reads against dark floor tiles.
    final warm = ui.Gradient.radial(
      center,
      radius * 0.55,
      <ui.Color>[
        const ui.Color(0xFFFFD84D).withValues(alpha: 0.055),
        const ui.Color(0x00FFD84D),
      ],
      const <double>[0.0, 1.0],
    );
    canvas.drawRect(rect, ui.Paint()..shader = warm);
  }
}
