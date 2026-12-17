import 'dart:ui';

import '../../core/palette.dart';

/// Visual theme of an arena. Drives the tile palette and the obstacle art.
enum Biome {
  castle,
  forest,
  desert,
  ruins,
  dungeon;

  String get label => switch (this) {
    Biome.castle => 'قلعة',
    Biome.forest => 'غابة',
    Biome.desert => 'صحراء',
    Biome.ruins => 'أطلال',
    Biome.dungeon => 'أقبية',
  };
}

/// Colours used to paint one biome. Kept separate from [ArenaDefinition] so a
/// future arena can reuse an existing theme without duplicating a palette.
class BiomePalette {
  const BiomePalette({
    required this.floorA,
    required this.floorB,
    required this.floorEdge,
    required this.wall,
    required this.wallTop,
    required this.wallShadow,
    required this.liquid,
    required this.liquidShine,
    required this.obstacle,
    required this.obstacleAccent,
    required this.accent,
  });

  final Color floorA;
  final Color floorB;
  final Color floorEdge;
  final Color wall;
  final Color wallTop;
  final Color wallShadow;
  final Color liquid;
  final Color liquidShine;
  final Color obstacle;
  final Color obstacleAccent;
  final Color accent;

  static const Map<Biome, BiomePalette> _palettes = {
    Biome.castle: BiomePalette(
      floorA: Palette.floorA,
      floorB: Palette.floorB,
      floorEdge: Palette.floorEdge,
      wall: Palette.wall,
      wallTop: Palette.wallTop,
      wallShadow: Palette.wallShadow,
      liquid: Color(0xFF1B4A6B),
      liquidShine: Color(0xFF3E86B5),
      obstacle: Color(0xFF5B4A6E),
      obstacleAccent: Color(0xFF8B6DB0),
      accent: Color(0xFFE3B04B),
    ),
    Biome.forest: BiomePalette(
      floorA: Color(0xFF1E3A20),
      floorB: Color(0xFF162E18),
      floorEdge: Color(0xFF0F2210),
      wall: Color(0xFF4A3525),
      wallTop: Color(0xFF2E6E38),
      wallShadow: Color(0xFF121F14),
      liquid: Color(0xFF1D4E63),
      liquidShine: Color(0xFF4FA3C7),
      obstacle: Color(0xFF2F6B34),
      obstacleAccent: Color(0xFF66BB6A),
      accent: Color(0xFF7CE38B),
    ),
    Biome.desert: BiomePalette(
      floorA: Color(0xFFC9A468),
      floorB: Color(0xFFB8935A),
      floorEdge: Color(0xFF8E6D3E),
      wall: Color(0xFF8B6B45),
      wallTop: Color(0xFFE0BE85),
      wallShadow: Color(0xFF5E4526),
      liquid: Color(0xFF2E8B8B),
      liquidShine: Color(0xFF7FE3E3),
      obstacle: Color(0xFF6E5B45),
      obstacleAccent: Color(0xFFA38A68),
      accent: Color(0xFFFFD27A),
    ),
    Biome.ruins: BiomePalette(
      floorA: Color(0xFF2C3038),
      floorB: Color(0xFF242830),
      floorEdge: Color(0xFF181B20),
      wall: Color(0xFF4E5562),
      wallTop: Color(0xFF8E99AB),
      wallShadow: Color(0xFF1F232B),
      liquid: Color(0xFF1F3D4F),
      liquidShine: Color(0xFF4B87A8),
      obstacle: Color(0xFF6C7484),
      obstacleAccent: Color(0xFFAAB4C6),
      accent: Color(0xFF9BD8FF),
    ),
    Biome.dungeon: BiomePalette(
      floorA: Color(0xFF23202B),
      floorB: Color(0xFF1C1924),
      floorEdge: Color(0xFF100E16),
      wall: Color(0xFF3A3446),
      wallTop: Color(0xFF6A5E85),
      wallShadow: Color(0xFF14111B),
      liquid: Color(0xFF6B1F1F),
      liquidShine: Color(0xFFE3534B),
      obstacle: Color(0xFF4A4030),
      obstacleAccent: Color(0xFF8B6F3F),
      accent: Color(0xFFB388FF),
    ),
  };

  static BiomePalette of(Biome biome) => _palettes[biome]!;

  /// Stage 2 is the same arena "corrupted": slightly darker, greener tint.
  BiomePalette corrupted() => BiomePalette(
    floorA: Color.lerp(floorA, const Color(0xFF1E3A20), 0.35)!,
    floorB: Color.lerp(floorB, const Color(0xFF162E18), 0.35)!,
    floorEdge: Color.lerp(floorEdge, const Color(0xFF0F2210), 0.35)!,
    wall: Color.lerp(wall, const Color(0xFF4A3525), 0.25)!,
    wallTop: Color.lerp(wallTop, const Color(0xFF2E6E38), 0.35)!,
    wallShadow: Color.lerp(wallShadow, const Color(0xFF121F14), 0.35)!,
    liquid: liquid,
    liquidShine: liquidShine,
    obstacle: Color.lerp(obstacle, const Color(0xFF2F6B34), 0.3)!,
    obstacleAccent: Color.lerp(obstacleAccent, const Color(0xFF66BB6A), 0.3)!,
    accent: accent,
  );
}

/// A playable arena: ASCII tile grid + biome + unlock cost.
///
/// Legend:
///   `#` solid wall
///   `o` solid obstacle (tree / rock / pillar / crate)
///   `~` non-walkable liquid (water / lava)
///   `.` walkable floor
///   `p` player spawn (walkable)
class ArenaDefinition {
  const ArenaDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.biome,
    required this.layout,
    this.unlockCost = 0,
  });

  final String id;
  final String name;
  final String description;
  final Biome biome;
  final List<String> layout;

  /// Coins required to unlock. `0` means available from the start.
  final int unlockCost;

  bool get isFree => unlockCost == 0;
  int get cols => layout.first.length;
  int get rows => layout.length;

  /// Checks that the grid is rectangular and has a spawn cell.
  void validate() {
    if (layout.isEmpty) {
      throw StateError('Arena "$id" has an empty layout');
    }
    final width = layout.first.length;
    if (width < 10) {
      throw StateError('Arena "$id" is too narrow ($width tiles)');
    }
    for (var i = 0; i < layout.length; i++) {
      if (layout[i].length != width) {
        throw StateError(
          'Arena "$id" row $i has length ${layout[i].length}, expected $width',
        );
      }
      for (final ch in layout[i].split('')) {
        if (!'#.~op'.contains(ch)) {
          throw StateError('Arena "$id" row $i has unknown tile "$ch"');
        }
      }
    }
    if (!layout.any((row) => row.contains('p'))) {
      throw StateError('Arena "$id" has no "p" spawn cell');
    }
  }
}

/// Registry of every arena in the game. Single source of truth for map
/// definitions — [Room] reads a definition, it never hardcodes a layout.
class ArenaCatalog {
  ArenaCatalog._();

  static const ArenaDefinition castle = ArenaDefinition(
    id: 'castle',
    name: 'قلعة الظلام',
    description: 'ساحة القلعة الكلاسيكية — أعمدة حجرية وجدران متوازنة.',
    biome: Biome.castle,
    layout: <String>[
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
    ],
  );

  static const ArenaDefinition forest = ArenaDefinition(
    id: 'forest',
    name: 'غابة الجوبلن',
    description: 'أشجار كثيفة وبحيرة في النص — استخدم الأشجار كغطاء.',
    biome: Biome.forest,
    layout: <String>[
      '################################',
      '#..............................#',
      '#..ooo....~~~~~.......ooo......#',
      '#..ooo...~~~~~~~......ooo......#',
      '#........~~~~~~~...............#',
      '#.........~~~~~......oo........#',
      '#....................oo........#',
      '#.....oo.......................#',
      '#.....oo..........######.......#',
      '#.................#....#.......#',
      '#.................#....#.......#',
      '#...........pp....#....#.......#',
      '#...........pp....##..##.......#',
      '#..............................#',
      '#....oo...............oo.......#',
      '#....oo...............oo.......#',
      '#..............................#',
      '#.......ooo..........ooo.......#',
      '#..............................#',
      '################################',
    ],
  );

  static const ArenaDefinition desert = ArenaDefinition(
    id: 'desert',
    name: 'صحراء الرمال',
    description: 'مساحة مفتوحة واسعة مع صخور واحة — مثالية للموجات الكثيفة.',
    biome: Biome.desert,
    unlockCost: 40,
    layout: <String>[
      '##################################',
      '#................................#',
      '#...oo......o...........oo.......#',
      '#...oo.....ooo..........oo.......#',
      '#..........ooo...................#',
      '#.....................~~~~~~.....#',
      '#....................~~~~~~~~....#',
      '#....................~~~~~~~~....#',
      '#.....................~~~~~~.....#',
      '#................................#',
      '#......oooo..............oo......#',
      '#......oooo..............oo......#',
      '#............pp..................#',
      '#......oooo..............oo......#',
      '#......oooo..............oo......#',
      '#................................#',
      '#.....oo................oo.......#',
      '#................................#',
      '#................................#',
      '##################################',
    ],
  );

  static const ArenaDefinition ruins = ArenaDefinition(
    id: 'ruins',
    name: 'الأطلال القديمة',
    description: 'أربع حجرات محطمة وأعمدة متبقية — قتال بالزوايا والممرات.',
    biome: Biome.ruins,
    unlockCost: 60,
    layout: <String>[
      '##############################',
      '#............................#',
      '#...o....o....o....o....o....#',
      '#............................#',
      '#.....####........####.......#',
      '#.....#..#........#..#.......#',
      '#.....#..#........#..#.......#',
      '#.....####........####.......#',
      '#............................#',
      '#..........o....o............#',
      '#...........pp...............#',
      '#..........o....o............#',
      '#............................#',
      '#.....####........####.......#',
      '#.....#..#........#..#.......#',
      '#.....#..#........#..#.......#',
      '#.....####........####.......#',
      '#............................#',
      '#...o....o....o....o....o....#',
      '##############################',
    ],
  );

  static const ArenaDefinition dungeon = ArenaDefinition(
    id: 'dungeon',
    name: 'أقبية الظلام',
    description: 'أقبية ضيقة بحجرة مركزية — أقل مساحة للمناورة وأعلى خطورة.',
    biome: Biome.dungeon,
    unlockCost: 80,
    layout: <String>[
      '############################',
      '#..........#...............#',
      '#..........#...............#',
      '#....#######...............#',
      '#....#.....................#',
      '#....#....########.........#',
      '#....#....#......#.........#',
      '#.........#......#.........#',
      '#.........#..pp..#.........#',
      '#.........#......#.........#',
      '#....#....###..###.........#',
      '#....#.....................#',
      '#....#######...............#',
      '#..........#...............#',
      '#..........#...............#',
      '#....oo....#....oo.........#',
      '#..........#...............#',
      '############################',
    ],
  );

  static const List<ArenaDefinition> all = <ArenaDefinition>[
    castle,
    forest,
    desert,
    ruins,
    dungeon,
  ];

  static ArenaDefinition get defaultArena => castle;

  /// Arenas every player owns from the start.
  static Set<String> get freeIds => {
    for (final a in all)
      if (a.isFree) a.id,
  };

  static ArenaDefinition byId(String id) {
    for (final arena in all) {
      if (arena.id == id) return arena;
    }
    return castle;
  }

  /// Validates every layout. Called on game load and by tests.
  static void validateAll() {
    for (final arena in all) {
      arena.validate();
    }
  }
}
