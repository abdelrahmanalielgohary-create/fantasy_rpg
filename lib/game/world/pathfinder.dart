import 'dart:typed_data';

import 'package:flame/components.dart';

import 'room.dart';

/// Breadth-first search over the room's tile grid.
///
/// The arenas are 28x18 .. 34x20 tiles, so a full search is a few hundred
/// nodes — cheap enough to re-run a couple of times per second for every
/// enemy. That is what stops mobs from grinding against a wall when the player
/// stands on the other side of it: they get a real route around the obstacle
/// instead of a straight line.
///
/// The scratch buffers are allocated once per map and reused, so pathing a
/// crowd of enemies does not allocate per call.
class PathFinder {
  PathFinder(this.room);

  final Room room;

  Uint8List? _visited;
  Int32List? _previous;
  Int32List? _queue;

  static const List<(int, int)> _neighbours = <(int, int)>[
    (1, 0),
    (-1, 0),
    (0, 1),
    (0, -1),
  ];

  void _ensureBuffers(int total) {
    if (_visited == null || _visited!.length != total) {
      _visited = Uint8List(total);
      _previous = Int32List(total);
      _queue = Int32List(total);
    }
  }

  /// Tile centres from just after [from] up to the tile containing [to].
  ///
  /// Returns an empty list when the target is unreachable, and `[to]` when the
  /// two points already share a tile.
  List<Vector2> findPath(Vector2 from, Vector2 to) {
    final cols = room.cols;
    final rows = room.rows;
    final startCol = room.colAt(from.x);
    final startRow = room.rowAt(from.y);
    final goalCol = room.colAt(to.x);
    final goalRow = room.rowAt(to.y);

    final start = startRow * cols + startCol;
    final goal = goalRow * cols + goalCol;
    if (start == goal) return <Vector2>[to.clone()];
    if (room.isSolidCell(goalCol, goalRow)) return const <Vector2>[];

    final total = cols * rows;
    _ensureBuffers(total);
    final visited = _visited!..fillRange(0, total, 0);
    final previous = _previous!..fillRange(0, total, -1);
    final queue = _queue!;
    var head = 0;
    var tail = 0;
    queue[tail++] = start;
    visited[start] = 1;
    var found = false;

    while (head < tail) {
      final current = queue[head++];
      if (current == goal) {
        found = true;
        break;
      }
      final col = current % cols;
      final row = current ~/ cols;
      for (final (dc, dr) in _neighbours) {
        final nc = col + dc;
        final nr = row + dr;
        if (room.isSolidCell(nc, nr)) continue;
        final index = nr * cols + nc;
        if (visited[index] != 0) continue;
        visited[index] = 1;
        previous[index] = current;
        queue[tail++] = index;
      }
    }

    if (!found) return const <Vector2>[];

    final reversed = <Vector2>[];
    var cursor = goal;
    while (cursor != start && cursor != -1) {
      reversed.add(room.tileCenter(cursor % cols, cursor ~/ cols));
      cursor = previous[cursor];
    }
    return reversed.reversed.toList(growable: false);
  }
}
