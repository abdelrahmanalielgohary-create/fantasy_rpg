import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

/// Tiny 3x5 bitmap digits.
///
/// Damage numbers are drawn with rectangles instead of a text component on
/// purpose: the game ships with no font assets, and Flame text was not
/// rendering reliably on the web build. Rectangles always work.
class PixelFont {
  static const Map<String, List<String>> _glyphs = <String, List<String>>{
    '0': ['111', '101', '101', '101', '111'],
    '1': ['010', '110', '010', '010', '111'],
    '2': ['111', '001', '111', '100', '111'],
    '3': ['111', '001', '111', '001', '111'],
    '4': ['101', '101', '111', '001', '001'],
    '5': ['111', '100', '111', '001', '111'],
    '6': ['111', '100', '111', '101', '111'],
    '7': ['111', '001', '010', '010', '010'],
    '8': ['111', '101', '111', '101', '111'],
    '9': ['111', '101', '111', '001', '111'],
    '+': ['000', '010', '111', '010', '000'],
    '-': ['000', '000', '111', '000', '000'],
    '!': ['010', '010', '010', '000', '010'],
    'x': ['000', '101', '010', '101', '000'],
  };

  /// Draws [text] centred on [center]; returns the drawn width.
  static double draw(
    Canvas canvas,
    String text,
    Offset center,
    double pixel, {
    required Color color,
    double shadowAlpha = 0.6,
    double spread = 1,
  }) {
    final chars = text.split('');
    const glyphWidth = 3;
    final advance = (glyphWidth + 1) * pixel * spread;
    final width = chars.length * advance - pixel * spread;
    var x = center.dx - width / 2;
    final y = center.dy - 2.5 * pixel * spread;

    final shadow = Paint()
      ..color = const Color(0xFF000000).withValues(alpha: shadowAlpha);
    final fill = Paint()..color = color;

    for (final ch in chars) {
      final glyph = _glyphs[ch];
      if (glyph != null) {
        for (var row = 0; row < 5; row++) {
          for (var col = 0; col < 3; col++) {
            if (glyph[row][col] != '1') continue;
            final left = x + col * pixel * spread;
            final top = y + row * pixel * spread;
            final size = pixel * spread;
            canvas.drawRect(
              Rect.fromLTWH(left + 1, top + 1, size, size),
              shadow,
            );
            canvas.drawRect(Rect.fromLTWH(left, top, size, size), fill);
          }
        }
      }
      x += advance;
    }
    return width;
  }
}

/// Floating damage number that drifts up and fades out.
class DamageText extends PositionComponent {
  DamageText({
    required Vector2 at,
    required this.text,
    required this.color,
    this.pixel = 1.9,
    this.rise = 34,
    this.lifetime = 0.7,
  }) : super(position: at, priority: 500, anchor: Anchor.center);

  final String text;
  final Color color;
  final double pixel;
  final double rise;
  final double lifetime;

  double _age = 0;
  double _drift = 0;

  @override
  void update(double dt) {
    _age += dt;
    _drift += dt * 26;
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / lifetime).clamp(0.0, 1.0);
    final alpha = (1 - t * t).clamp(0.0, 1.0);
    PixelFont.draw(
      canvas,
      text,
      Offset(0, -_drift),
      pixel * (1 + t * 0.25),
      color: color.withValues(alpha: alpha),
      shadowAlpha: 0.5 * alpha,
    );
  }
}

/// Small burst of lines where a hit landed.
class HitSpark extends PositionComponent {
  HitSpark({
    required Vector2 at,
    required this.color,
    this.count = 6,
    this.spread = 16,
    this.lifetime = 0.22,
  }) : _rng = math.Random(),
       super(position: at, priority: 480, anchor: Anchor.center);

  final Color color;
  final int count;
  final double spread;
  final double lifetime;
  final math.Random _rng;

  double _age = 0;
  late final List<Offset> _dirs = List<Offset>.generate(count, (_) {
    final angle = _rng.nextDouble() * math.pi * 2;
    return Offset(math.cos(angle), math.sin(angle));
  });

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / lifetime).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = color.withValues(alpha: 1 - t)
      ..strokeWidth = 2.2 * (1 - t) + 0.6
      ..strokeCap = StrokeCap.round;
    for (final dir in _dirs) {
      final inner = dir * (spread * t);
      final outer = dir * (spread * (0.45 + t));
      canvas.drawLine(inner, outer, paint);
    }
  }
}

/// A lightning arc between two points that fades out quickly.
class LightningArc extends PositionComponent {
  LightningArc({
    required Vector2 from,
    required Vector2 to,
    this.color = const Color(0xFF9BD8FF),
    this.lifetime = 0.18,
  }) : _to = to - from,
       super(position: from, priority: 470, anchor: Anchor.topLeft);

  final Vector2 _to;
  final Color color;
  final double lifetime;

  double _age = 0;
  late final List<Offset> _jitter = _buildJitter();

  List<Offset> _buildJitter() {
    final rng = math.Random();
    final steps = 6;
    return List<Offset>.generate(steps + 1, (i) {
      if (i == 0 || i == steps) return Offset.zero;
      final t = i / steps;
      return Offset(
        _to.x * t + (rng.nextDouble() - 0.5) * 12,
        _to.y * t + (rng.nextDouble() - 0.5) * 12,
      );
    });
  }

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / lifetime).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = color.withValues(alpha: 1 - t)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * (1 - t) + 0.5
      ..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(0, 0);
    for (final point in _jitter.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, paint);
  }
}

/// Expanding ring, used for novas and for the player's death.
class Shockwave extends PositionComponent {
  Shockwave({
    required Vector2 at,
    required this.radius,
    required this.color,
    this.lifetime = 0.42,
    this.width = 4,
  }) : super(position: at, priority: 460, anchor: Anchor.center);

  final double radius;
  final Color color;
  final double lifetime;
  @override
  final double width;

  double _age = 0;

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / lifetime).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = color.withValues(alpha: (1 - t) * 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * (1 - t) + 0.6;
    canvas.drawCircle(Offset.zero, radius * (0.35 + t * 0.85), paint);
  }
}

/// Puff of smoke where an enemy dies.
class DeathPuff extends PositionComponent {
  DeathPuff({
    required Vector2 at,
    required this.color,
    required this.radius,
    this.lifetime = 0.35,
  }) : _rng = math.Random(),
       super(position: at, priority: 450, anchor: Anchor.center);

  final Color color;
  final double radius;
  final double lifetime;
  final math.Random _rng;

  double _age = 0;
  late final List<(Offset, double)> _blobs = List<(Offset, double)>.generate(
    5,
    (i) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final dist = _rng.nextDouble() * radius * 0.5;
      return (
        Offset(math.cos(angle) * dist, math.sin(angle) * dist),
        radius * (0.25 + _rng.nextDouble() * 0.3),
      );
    },
  );

  @override
  void update(double dt) {
    _age += dt;
    if (_age >= lifetime) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / lifetime).clamp(0.0, 1.0);
    final paint = Paint()..color = color.withValues(alpha: (1 - t) * 0.55);
    for (final (offset, size) in _blobs) {
      canvas.drawCircle(offset * (1 + t * 1.4), size * (1 + t * 0.8), paint);
    }
  }
}
