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
class Room extends PositionComponent {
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

  Vector2 get mapSize =>
      Vector2(cols * tileSize, rows * tileSize);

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

  final _floorA = Paint()..color = Palette.floorA;
  final _floorB = Paint()..color = Palette.floorB;
  final _wallPaint = Paint()..color = Palette.wall;
  final _wallTopPaint = Paint()..color = Palette.wallTop;
  final _wallShadowPaint = Paint()..color = Palette.wallShadow;

  @override
  void render(Canvas canvas) {
    final size = mapSize;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.x, size.y),
      Paint()..color = Palette.floorEdge,
    );

    // Floor checkerboard.
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        if (isSolidCell(col, row)) continue;
        final paint = (row + col).isEven ? _floorA : _floorB;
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
        canvas.drawRect(Rect.fromLTWH(x, y, tileSize, tileSize), _wallPaint);
        if (!isSolidCell(col, row - 1)) {
          canvas.drawRect(Rect.fromLTWH(x, y, tileSize, 6), _wallTopPaint);
        }
        if (!isSolidCell(col, row + 1)) {
          canvas.drawRect(
            Rect.fromLTWH(x, y + tileSize - 5, tileSize, 5),
            _wallShadowPaint,
          );
        }
      }
    }
  }
}
