import '../entities/enemy.dart';
import '../equipment/equipment.dart';
import '../progression/upgrade.dart';
import '../world/arena.dart';

/// How a stage builds its waves.
///
/// Every number here is per-stage data, so a new stage is a new
/// [StageDefinition] entry and nothing in the wave loop changes.
class StageSpawnConfig {
  const StageSpawnConfig({
    this.hpGrowth = 1.20,
    this.damageGrowth = 1.10,
    this.speedGrowth = 0.015,
    this.maxSpeedBonus = 0.25,
    this.countMul = 1.0,
    this.baseCount = 10,
    this.countPerWave = 4,
    this.maxAlive = 45,
    this.eliteMul = 1.0,
  });

  /// Per-wave compounding multipliers. These are the only source of enemy
  /// HP/damage scaling; difficulty never touches them.
  final double hpGrowth;
  final double damageGrowth;
  final double speedGrowth;
  final double maxSpeedBonus;

  /// Stage identity multiplier on the number of regular enemies.
  final double countMul;
  final int baseCount;
  final int countPerWave;

  /// Soft cap on simultaneously alive enemies. The full wave still spawns;
  /// this only protects frame time on high enemy-count difficulties.
  final int maxAlive;

  /// Multiplier on the elite spawn chance for this stage.
  final double eliteMul;
}

/// Boss encounter settings for a stage.
class StageBossConfig {
  const StageBossConfig({
    this.every = 5,
    this.baseCount = 1,
    this.finalWaveExtra = 0,
    this.minionBase = 2,
    this.minionCap = 120,
  });

  /// A boss appears every [every] waves.
  final int every;

  /// Bosses per boss wave (never multiplied by difficulty).
  final int baseCount;

  /// Extra bosses on the stage's final wave.
  final int finalWaveExtra;

  /// Minions spawned alongside bosses: `(minionBase + wave ~/ 2) * quantity`.
  final int minionBase;

  /// Absolute safety cap on minions, independent of difficulty.
  final int minionCap;
}

/// Equipment/reward table for one stage.
///
/// The stage owns both the *chances* and the *budget*, so difficulty and wave
/// scaling can never multiply loot. Higher stages expose higher-tier items
/// through [EquipmentItem.minStage] filtering in [EquipmentCatalog.rollDrop].
class StageLootTable {
  const StageLootTable({
    required this.maxDropsPerRun,
    required this.maxBossDropsPerRun,
    this.mobDropChance = 0.02,
    this.eliteDropChance = 0.35,
    this.bossDropChance = 1.0,
    this.normalWeights = EquipmentCatalog.normalRarityWeights,
    this.bossWeights = EquipmentCatalog.bossRarityWeights,
  });

  /// Maximum regular (mob/elite) equipment drops per stage payout period.
  final int maxDropsPerRun;

  /// Maximum boss equipment drops per stage payout period.
  final int maxBossDropsPerRun;

  final double mobDropChance;
  final double eliteDropChance;
  final double bossDropChance;

  final Map<Rarity, int> normalWeights;
  final Map<Rarity, int> bossWeights;

  int maxDropsFor({required bool boss}) =>
      boss ? maxBossDropsPerRun : maxDropsPerRun;

  double chanceFor({required bool boss, required bool elite}) {
    if (boss) return bossDropChance;
    return elite ? eliteDropChance : mobDropChance;
  }
}

/// One playable stage: a fixed map plus every gameplay knob that belongs to
/// it. Adding a stage = adding an entry to [StageCatalog.all].
class StageDefinition {
  const StageDefinition({
    required this.number,
    required this.name,
    required this.description,
    required this.arenaId,
    required this.roster,
    this.spawn = const StageSpawnConfig(),
    this.boss = const StageBossConfig(),
    this.loot = const StageLootTable(
      maxDropsPerRun: 2,
      maxBossDropsPerRun: 1,
    ),
    this.waveCount = 10,
    this.coinMul = 1.0,
    this.xpMul = 1.0,
  });

  final int number;
  final String name;
  final String description;

  /// The map this stage always loads. Players pick stages, never maps.
  final String arenaId;

  /// Enemy types that can appear on this stage.
  final List<EnemyKind> roster;

  final StageSpawnConfig spawn;
  final StageBossConfig boss;
  final StageLootTable loot;
  final int waveCount;

  /// Stage reward tuning applied once when coins/XP are granted.
  final double coinMul;
  final double xpMul;

  ArenaDefinition get arena => ArenaCatalog.byId(arenaId);

  String get label => 'المرحلة $number · $name';
}

/// Single source of truth for stage → map and all stage-specific gameplay
/// data. Order is the progression order.
class StageCatalog {
  StageCatalog._();

  static const List<StageDefinition> all = <StageDefinition>[
    StageDefinition(
      number: 1,
      name: 'قلعة الظلام',
      description: 'أعمدة حجرية وجدران متوازنة — بداية الرحلة.',
      arenaId: 'castle',
      roster: <EnemyKind>[
        EnemyKind.slime,
        EnemyKind.wisp,
        EnemyKind.caster,
        EnemyKind.brute,
        EnemyKind.archer,
        EnemyKind.bomber,
      ],
      loot: StageLootTable(
        maxDropsPerRun: 2,
        maxBossDropsPerRun: 1,
        normalWeights: <Rarity, int>{
          Rarity.common: 70,
          Rarity.rare: 30,
        },
      ),
    ),
    StageDefinition(
      number: 2,
      name: 'غابة الجوبلن',
      description: 'أشجار كثيفة وبحيرة في النص — الجوبلن بيحاصرك.',
      arenaId: 'forest',
      roster: <EnemyKind>[
        EnemyKind.slime,
        EnemyKind.wisp,
        EnemyKind.caster,
        EnemyKind.brute,
        EnemyKind.archer,
        EnemyKind.bomber,
      ],
      spawn: StageSpawnConfig(hpGrowth: 1.21, damageGrowth: 1.105, countMul: 1.12),
      boss: StageBossConfig(finalWaveExtra: 1),
      loot: StageLootTable(
        maxDropsPerRun: 2,
        maxBossDropsPerRun: 1,
      ),
      coinMul: 1.1,
      xpMul: 1.1,
    ),
    StageDefinition(
      number: 3,
      name: 'صحراء الرمال',
      description: 'مساحة مفتوحة واسعة مع صخور واحة — موجات كثيفة.',
      arenaId: 'desert',
      roster: <EnemyKind>[
        EnemyKind.slime,
        EnemyKind.wisp,
        EnemyKind.brute,
        EnemyKind.archer,
        EnemyKind.bomber,
      ],
      spawn: StageSpawnConfig(hpGrowth: 1.22, damageGrowth: 1.11, countMul: 1.25),
      boss: StageBossConfig(finalWaveExtra: 1),
      loot: StageLootTable(
        maxDropsPerRun: 2,
        maxBossDropsPerRun: 1,
      ),
      coinMul: 1.2,
      xpMul: 1.15,
    ),
    StageDefinition(
      number: 4,
      name: 'الأطلال القديمة',
      description: 'حجرات محطمة وممرات ضيقة — قتال بالزوايا.',
      arenaId: 'ruins',
      roster: <EnemyKind>[
        EnemyKind.wisp,
        EnemyKind.caster,
        EnemyKind.brute,
        EnemyKind.archer,
        EnemyKind.bomber,
      ],
      spawn: StageSpawnConfig(
        hpGrowth: 1.23,
        damageGrowth: 1.115,
        countMul: 1.35,
      ),
      boss: StageBossConfig(finalWaveExtra: 1),
      loot: StageLootTable(
        maxDropsPerRun: 2,
        maxBossDropsPerRun: 1,
      ),
      coinMul: 1.3,
      xpMul: 1.2,
    ),
    StageDefinition(
      number: 5,
      name: 'أقبية الظلام',
      description: 'أقبية ضيقة بحجرة مركزية — أقل مساحة للمناورة.',
      arenaId: 'dungeon',
      roster: <EnemyKind>[
        EnemyKind.wisp,
        EnemyKind.caster,
        EnemyKind.brute,
        EnemyKind.archer,
        EnemyKind.bomber,
      ],
      spawn: StageSpawnConfig(
        hpGrowth: 1.25,
        damageGrowth: 1.12,
        countMul: 1.45,
      ),
      boss: StageBossConfig(finalWaveExtra: 1),
      loot: StageLootTable(
        maxDropsPerRun: 1,
        maxBossDropsPerRun: 1,
      ),
      coinMul: 1.4,
      xpMul: 1.25,
    ),
  ];

  static int get count => all.length;

  static StageDefinition forNumber(int number) {
    if (number < 1) return all.first;
    if (number > all.length) return all.last;
    return all[number - 1];
  }

  static StageDefinition forArena(String arenaId) => all.firstWhere(
    (stage) => stage.arenaId == arenaId,
    orElse: () => all.first,
  );

  static StageDefinition? tryForArena(String arenaId) {
    for (final stage in all) {
      if (stage.arenaId == arenaId) return stage;
    }
    return null;
  }
}
