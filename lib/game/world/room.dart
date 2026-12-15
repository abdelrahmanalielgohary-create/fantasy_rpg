import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../core/palette.dart';

/// A hand-authored room built from a simple ASCII grid.
///
/// This exists so M0 needs zero art assets. It will be replaced by a
/// Tiled map (`flame_tiled`) in M1, but the collision API
/// ([collides], [bounds], [playerSpawn]) is intentionally designed to stay
/// the same, so the rest of the game will not care which one is used.
///
/// Legend:
///   `#` solid wall
///   `.` walkable floor
///   `p` player spawn (walkable)
///   `~` water / non-walkable decoration
import '../rpg_game.dart';

class Room extends PositionComponent with HasGameReference<RpgGame> {
  Room() : super(priority: -1000);

  static const double tileSize = 32;

  /// 30 x 20 tiles => 960 x 640 world units.
  static const List<String> _layout = <String>[
    '##############################',
    '#............................#',
    '#....##................##....#',
    '#....##................##....#',
    '#............................#',
    '#............................#',
    '#.......########.............#',
    '#.......#......#.............#',
    '#.......#......#.............#',
    '#.......###..###.............#',
    '#............pp..............#',
    '#............##..............#',
    '#............##..............#',
    '#............................#',
    '#............................#',
    '#...##...................##..#',
    '#...##...................##..#',
    '#............................#',
    '#............................#',
    '##############################',
  ];

  int get cols => _layout.first.length;
  int get rows => _layout.length;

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

  bool isSolidCell(int col, int row) {
    if (col < 0 || row < 0 || col >= cols || row >= rows) return true;
    final cell = _layout[row][col];
    return cell == '#' || cell == '~';
  }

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

  /// Throws if any row has a different width than the first one.
  static void validateLayout() {
    final width = _layout.first.length;
    for (var i = 0; i < _layout.length; i++) {
      if (_layout[i].length != width) {
        throw StateError(
          'Row $i has length ${_layout[i].length}, expected $width',
        );
      }
    }
  }

  // --- Rendering -----------------------------------------------------------

  @override
  void render(Canvas canvas) {
    final size = mapSize;
    final isForest = game.run.stage == 2;

    final floorEdgeColor = isForest
        ? const Color(0xFF0F2210)
        : Palette.floorEdge;
    final floorAColor = isForest ? const Color(0xFF1E3A20) : Palette.floorA;
    final floorBColor = isForest ? const Color(0xFF162E18) : Palette.floorB;
    final wallColor = isForest ? const Color(0xFF4A3525) : Palette.wall;
    final wallTopColor = isForest ? const Color(0xFF2E6E38) : Palette.wallTop;
    final wallShadowColor = isForest
        ? const Color(0xFF121F14)
        : Palette.wallShadow;

    final floorAPaint = Paint()..color = floorAColor;
    final floorBPaint = Paint()..color = floorBColor;
    final wallPaint = Paint()..color = wallColor;
    final wallTopPaint = Paint()..color = wallTopColor;
    final wallShadowPaint = Paint()..color = wallShadowColor;

    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.x, size.y),
      Paint()..color = floorEdgeColor,
    );

    // Floor checkerboard.
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (isSolidCell(col, row)) continue;
        final paint = (row + col).isEven ? floorAPaint : floorBPaint;
        canvas.drawRect(
          Rect.fromLTWH(col * tileSize, row * tileSize, tileSize, tileSize),
          paint,
        );
      }
    }

    // Walls, with a lit top edge and a soft shadow underneath.
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (!isSolidCell(col, row)) continue;
        final x = col * tileSize;
        final y = row * tileSize;
        canvas.drawRect(Rect.fromLTWH(x, y, tileSize, tileSize), wallPaint);
        if (!isSolidCell(col, row - 1)) {
          canvas.drawRect(Rect.fromLTWH(x, y, tileSize, 6), wallTopPaint);
        }
        if (!isSolidCell(col, row + 1)) {
          canvas.drawRect(
            Rect.fromLTWH(x, y + tileSize - 5, tileSize, 5),
            wallShadowPaint,
          );
        }
      }
    }
  }
}
