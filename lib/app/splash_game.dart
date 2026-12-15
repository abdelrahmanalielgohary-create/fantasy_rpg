import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';

/// Flame-powered animated splash art: a slowly turning rune circle around a
/// glowing sword, with embers drifting up the screen.
///
/// No image assets and no fragment shaders, so it boots on every platform in
/// the same frame budget. The Flutter layer on top renders the title text.
class SplashGame extends FlameGame {
  SplashGame();

  @override
  Color backgroundColor() => const Color(0xFF0B0A12);

  @override
  Future<void> onLoad() async {
    add(_SplashArt());
  }
}

class _SplashArt extends PositionComponent with HasGameReference<SplashGame> {
  _SplashArt() : super(priority: 0);

  final math.Random _random = math.Random(7);
  double _time = 0;

  late final List<_Ember> _embers = List<_Ember>.generate(48, (i) {
    final ember = _Ember(
      x: _random.nextDouble(),
      y: _random.nextDouble(),
      speed: 0.012 + _random.nextDouble() * 0.05,
      size: 0.8 + _random.nextDouble() * 2.2,
      drift: (_random.nextDouble() - 0.5) * 0.02,
      phase: _random.nextDouble() * math.pi * 2,
      warm: _random.nextBool(),
    );
    return ember;
  });

  final _glowPaint = Paint();
  final _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _tickPaint = Paint()..strokeCap = StrokeCap.round;
  final _bladePaint = Paint();
  final _bladeEdgePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final _hiltPaint = Paint();
  final _emberPaint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    final viewport = game.camera.viewport.size;
    if (size.x != viewport.x || size.y != viewport.y) {
      size.setFrom(viewport);
    }
    for (final ember in _embers) {
      ember.y -= ember.speed * dt;
      if (ember.y < -0.05) {
        ember.y = 1.05;
        ember.x = _random.nextDouble();
      }
    }
  }

  @override
  void render(Canvas canvas) {
    if (size.x <= 0 || size.y <= 0) return;
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);
    final center = Offset(size.x / 2, size.y * 0.5);
    final shortest = math.min(size.x, size.y);

    // Backdrop.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 0),
          Offset(size.x, size.y),
          const [Color(0xFF0B0A12), Color(0xFF171226), Color(0xFF0B0A12)],
          const [0.0, 0.55, 1.0],
        ),
    );

    // Room-filling glow behind the sword.
    _glowPaint.shader = Gradient.radial(
      center,
      shortest * 0.5,
      [
        const Color(0xFFE3B04B).withValues(alpha: 0.16),
        const Color(0xFF8B5CF6).withValues(alpha: 0.05),
        const Color(0x00000000),
      ],
      const [0.0, 0.45, 1.0],
    );
    canvas.drawRect(rect, _glowPaint);

    _drawRuneRing(canvas, center, shortest * 0.34, _time * 0.16, 40, 7);
    _drawRuneRing(canvas, center, shortest * 0.245, -_time * 0.28, 28, 5);

    _drawSword(canvas, center, shortest * 0.155);

    // Embers.
    for (final ember in _embers) {
      final sway = math.sin(_time * 1.6 + ember.phase) * 14;
      final position = Offset(ember.x * size.x + sway, ember.y * size.y);
      final fade = (0.25 + 0.75 * (1 - (ember.y - 0.15).abs())).clamp(0.0, 1.0);
      _emberPaint.color =
          (ember.warm ? const Color(0xFFFFC46B) : const Color(0xFF9BD8FF))
              .withValues(alpha: 0.55 * fade);
      canvas.drawCircle(position, ember.size, _emberPaint);
    }

    // Vignette.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = Gradient.radial(
          center,
          shortest * 0.85,
          const [Color(0x00000000), Color(0x99000000)],
          const [0.45, 1.0],
        ),
    );
  }

  void _drawRuneRing(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
    int count,
    double tickLength,
  ) {
    _ringPaint
      ..color = const Color(0xFFE3B04B).withValues(alpha: 0.22)
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, radius, _ringPaint);

    _tickPaint
      ..color = const Color(0xFFE3B04B).withValues(alpha: 0.55)
      ..strokeWidth = 2;
    for (var i = 0; i < count; i++) {
      final a = angle + i * (math.pi * 2 / count);
      final direction = Offset(math.cos(a), math.sin(a));
      final inner = center + direction * radius;
      final long = i % 5 == 0;
      final outer =
          center +
          direction * (radius + (long ? tickLength * 2.2 : tickLength));
      canvas.drawLine(inner, outer, _tickPaint);
    }
  }

  void _drawSword(Canvas canvas, Offset center, double scale) {
    final pulse = 0.82 + math.sin(_time * 2.3) * 0.08;

    // Blade: slim at the shoulders, tapering to a long point.
    final tip = center + Offset(0, -scale * 2.35);
    final blade = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(center.dx + scale * 0.17, center.dy - scale * 1.15)
      ..lineTo(center.dx + scale * 0.13, center.dy + scale * 0.5)
      ..lineTo(center.dx - scale * 0.13, center.dy + scale * 0.5)
      ..lineTo(center.dx - scale * 0.17, center.dy - scale * 1.15)
      ..close();

    _bladePaint.color = Color.lerp(
      const Color(0xFFBFC8DA),
      const Color(0xFFFFFFFF),
      pulse,
    )!;
    canvas.drawPath(blade, _bladePaint);

    _bladeEdgePaint
      ..color = const Color(0xFFE3B04B).withValues(alpha: 0.8)
      ..strokeWidth = 1.4;
    canvas.drawPath(blade, _bladeEdgePaint);

    // Fuller: a thin dark groove down the middle of the blade.
    canvas.drawLine(
      center + Offset(0, -scale * 2.05),
      center + Offset(0, scale * 0.32),
      Paint()
        ..color = const Color(0x33202A3A)
        ..strokeWidth = scale * 0.06
        ..strokeCap = StrokeCap.round,
    );

    // Glow along the blade.
    canvas.drawLine(
      center + Offset(-scale * 0.09, -scale * 2.0),
      center + Offset(-scale * 0.09, scale * 0.34),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.22 * pulse)
        ..strokeWidth = scale * 0.05
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );

    // Crossguard.
    _hiltPaint.color = const Color(0xFFE3B04B);
    final guard = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center + Offset(0, scale * 0.6),
        width: scale * 1.25,
        height: scale * 0.2,
      ),
      Radius.circular(scale * 0.1),
    );
    canvas.drawRRect(guard, _hiltPaint);

    // Grip + pommel.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center + Offset(0, scale * 1.3),
          width: scale * 0.24,
          height: scale * 0.9,
        ),
        Radius.circular(scale * 0.11),
      ),
      Paint()..color = const Color(0xFF5A3A1E),
    );
    canvas.drawCircle(
      center + Offset(0, scale * 1.85),
      scale * 0.16,
      _hiltPaint,
    );
  }
}

class _Ember {
  _Ember({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.drift,
    required this.phase,
    required this.warm,
  });

  double x;
  double y;
  final double speed;
  final double size;
  final double drift;
  final double phase;
  final bool warm;
}
