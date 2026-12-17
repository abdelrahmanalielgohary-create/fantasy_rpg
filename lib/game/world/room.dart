import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../rpg_game.dart';
import 'arena.dart';

/// The walkable arena: a tile grid built from an [ArenaDefinition].
///
/// The room owns collision queries ([collides], [isSolidCell], [bounds],
/// [playerSpawn], [hasLineOfSight]) and paints the biome's tiles. The game
/// engine never hardcodes a layout — it swaps in a new [Room] whenever the
/// player picks a different arena.
class Room extends PositionComponent with HasGameReference<RpgGame> {
  Room({ArenaDefinition? arena})
    : arena = arena ?? ArenaCatalog.defaultArena,
      super(priority: -1000);

  final ArenaDefinition arena;

  static const double tileSize = 32;

  List<String> get _layout => arena.layout;
  int get cols => arena.cols;
  int get rows => arena.rows;

  Vector2 get mapSize => Vector2(cols * tileSize, rows * tileSize);

  Rect get bounds => Rect.fromLTWH(0, 0, mapSize.x, mapSize.y);

  /// Center of the `p` cells, used as the initial player position.
  Vector2 get playerSpawn {
    var minCol = cols, maxCol = 0, minRow = rows, maxRow = 0;
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (_layout[row][col] == 'p') {
          if (col < minCol) minCol = col;
          if (col > maxCol) maxCol = col;
          if (row < minRow) minRow = row;
          if (row > maxRow) maxRow = row;
        }
      }
    }
    assert(maxCol >= minCol, 'Layout must contain at least one "p" spawn cell');
    final cx = (minCol + maxCol + 1) / 2 * tileSize;
    final cy = (minRow + maxRow + 1) / 2 * tileSize;
    return Vector2(cx, cy);
  }

  /// The raw tile character at [col],[row]. Out of bounds reads as a wall.
  String tileAt(int col, int row) {
    if (col < 0 || row < 0 || col >= cols || row >= rows) return '#';
    return _layout[row][col];
  }

  bool isSolidCell(int col, int row) {
    final cell = tileAt(col, row);
    return cell == '#' || cell == '~' || cell == 'o';
  }

  bool isLiquidCell(int col, int row) => tileAt(col, row) == '~';
  bool isObstacleCell(int col, int row) => tileAt(col, row) == 'o';

  /// True when [rect] (in world coordinates) overlaps any solid cell.
  bool collides(Rect rect) {
    final x0 = (rect.left / tileSize).floor();
    final x1 = ((rect.right - 0.0001) / tileSize).floor();
    final y0 = (rect.top / tileSize).floor();
    final y1 = ((rect.bottom - 0.0001) / tileSize).floor();
    for (var row = y0; row <= y1; row++) {
      for (var col = x0; col <= x1; col++) {
        if (isSolidCell(col, row)) return true;
      }
    }
    return false;
  }

  int colAt(double x) => (x / tileSize).floor().clamp(0, cols - 1);
  int rowAt(double y) => (y / tileSize).floor().clamp(0, rows - 1);

  Vector2 tileCenter(int col, int row) =>
      Vector2((col + 0.5) * tileSize, (row + 0.5) * tileSize);

  /// Walks the segment [a]..[b] in small steps and reports whether a body of
  /// [halfWidth]x[halfHeight] could travel it without touching a solid cell.
  ///
  /// Used by enemies to decide between "run straight at the player" and
  /// "give up and follow a real path around the wall".
  bool hasLineOfSight(
    Vector2 a,
    Vector2 b, {
    double halfWidth = 9,
    double halfHeight = 9,
  }) {
    final dx = b.x - a.x;
    final dy = b.y - a.y;
    final distance = math.sqrt(dx * dx + dy * dy);
    if (distance < 0.001) return true;

    final steps = (distance / 8).ceil();
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final box = Rect.fromCenter(
        center: Offset(a.x + dx * t, a.y + dy * t),
        width: halfWidth * 2,
        height: halfHeight * 2,
      );
      if (collides(box)) return false;
    }
    return true;
  }

  /// Throws if any arena layout is malformed.
  static void validateLayout() => ArenaCatalog.validateAll();

  // --- Rendering -----------------------------------------------------------

  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final size = mapSize;
    final base = BiomePalette.of(arena.biome);
    final palette = game.run.stage == 2 ? base.corrupted() : base;

    final floorAPaint = Paint()..color = palette.floorA;
    final floorBPaint = Paint()..color = palette.floorB;
    final wallPaint = Paint()..color = palette.wall;
    final wallTopPaint = Paint()..color = palette.wallTop;
    final wallShadowPaint = Paint()..color = palette.wallShadow;
    final liquidPaint = Paint()..color = palette.liquid;
    final liquidShinePaint = Paint()
      ..color = palette.liquidShine.withValues(alpha: 0.55)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.x, size.y),
      Paint()..color = palette.floorEdge,
    );

    // Floor checkerboard + liquid tiles.
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final tile = tileAt(col, row);
        if (tile == '#') continue;
        final rect = Rect.fromLTWH(
          col * tileSize,
          row * tileSize,
          tileSize,
          tileSize,
        );
        if (tile == '~') {
          canvas.drawRect(rect, liquidPaint);
          // A drifting shine line so water/lava reads as alive.
          final wave = math.sin(_time * 2.2 + col * 0.9 + row * 0.6);
          final y = rect.top + tileSize * 0.5 + wave * 3.5;
          canvas.drawLine(
            Offset(rect.left + 6, y),
            Offset(rect.right - 6, y),
            liquidShinePaint,
          );
          continue;
        }
        canvas.drawRect(
          rect,
          (row + col).isEven ? floorAPaint : floorBPaint,
        );
      }
    }

    // Walls, with a lit top edge and a soft shadow underneath.
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (tileAt(col, row) != '#') continue;
        final x = col * tileSize;
        final y = row * tileSize;
        canvas.drawRect(Rect.fromLTWH(x, y, tileSize, tileSize), wallPaint);
        if (tileAt(col, row - 1) != '#') {
          canvas.drawRect(Rect.fromLTWH(x, y, tileSize, 6), wallTopPaint);
        }
        if (tileAt(col, row + 1) != '#') {
          canvas.drawRect(
            Rect.fromLTWH(x, y + tileSize - 5, tileSize, 5),
            wallShadowPaint,
          );
        }
      }
    }

    // Obstacles are painted after the walls so they can overlap the wall base.
    final obstaclePaint = Paint()..color = palette.obstacle;
    final accentPaint = Paint()..color = palette.obstacleAccent;
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (tileAt(col, row) != 'o') continue;
        final center = Offset(
          (col + 0.5) * tileSize,
          (row + 0.5) * tileSize,
        );
        _drawObstacle(canvas, center, obstaclePaint, accentPaint);
      }
    }
  }

  void _drawObstacle(
    Canvas canvas,
    Offset center,
    Paint base,
    Paint accent,
  ) {
    switch (arena.biome) {
      case Biome.forest:
        // Tree: short trunk + layered canopy.
        canvas.drawRect(
          Rect.fromCenter(
            center: center.translate(0, 7),
            width: 7,
            height: 14,
          ),
          Paint()..color = const Color(0xFF5A3A1E),
        );
        canvas.drawCircle(center.translate(0, -2), 13, base);
        canvas.drawCircle(center.translate(-5, -7), 8, accent);
        canvas.drawCircle(center.translate(6, -4), 7, accent);
      case Biome.desert:
        // Cactus / rock cluster: a rounded boulder with a sunlit cap.
        canvas.drawOval(
          Rect.fromCenter(center: center, width: 26, height: 22),
          base,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: center.translate(-4, -4),
            width: 12,
            height: 8,
          ),
          accent,
        );
      case Biome.ruins:
        // Broken stone pillar.
        canvas.drawRect(
          Rect.fromCenter(center: center, width: 16, height: 26),
          base,
        );
        canvas.drawRect(
          Rect.fromCenter(
            center: center.translate(0, -11),
            width: 22,
            height: 6,
          ),
          accent,
        );
        canvas.drawRect(
          Rect.fromCenter(
            center: center.translate(0, 10),
            width: 22,
            height: 6,
          ),
          accent,
        );
      case Biome.dungeon:
        // Crate / barrel.
        canvas.drawRect(
          Rect.fromCenter(center: center, width: 24, height: 24),
          base,
        );
        canvas.drawRect(
          Rect.fromCenter(center: center, width: 24, height: 5),
          accent,
        );
        canvas.drawRect(
          Rect.fromCenter(center: center, width: 5, height: 24),
          accent,
        );
      case Biome.castle:
        // Stone brazier / statue base.
        canvas.drawCircle(center.translate(0, 4), 12, base);
        canvas.drawRect(
          Rect.fromCenter(center: center.translate(0, 10), width: 20, height: 6),
          accent,
        );
        canvas.drawCircle(center.translate(0, -6), 6, accent);
    }
  }
}
