import 'dart:math' as math;

/// Every measurable progression metric used by quests, achievements and the
/// lifetime stats block.
enum ProgressMetric {
  kills,
  bossKills,
  waveReached,
  bestCombo,
  ultimatesUsed,
  chestsOpened,
  runsCompleted,
  wins,
  stage2Wins,
  coinsEarned,
  essenceCollected,
  equipmentFound,
  equipmentOwned,
  arenasUnlocked,
  petsUnlocked,
  talentsUnlocked;

  String get label => switch (this) {
    ProgressMetric.kills => 'قتلات',
    ProgressMetric.bossKills => 'بوسات',
    ProgressMetric.waveReached => 'أعلى موجة',
    ProgressMetric.bestCombo => 'أفضل كومبو',
    ProgressMetric.ultimatesUsed => 'قدرات خارقة',
    ProgressMetric.chestsOpened => 'صناديق',
    ProgressMetric.runsCompleted => 'جولات',
    ProgressMetric.wins => 'انتصارات',
    ProgressMetric.stage2Wins => 'انتصارات المرحلة 2',
    ProgressMetric.coinsEarned => 'عملات مكتسبة',
    ProgressMetric.essenceCollected => 'جوهر',
    ProgressMetric.equipmentFound => 'عتاد',
    ProgressMetric.equipmentOwned => 'عتاد مملوك',
    ProgressMetric.arenasUnlocked => 'ساحات مفتوحة',
    ProgressMetric.petsUnlocked => 'حيوانات مفتوحة',
    ProgressMetric.talentsUnlocked => 'مهارات مفتوحة',
  };

  /// Metrics that track a high-water mark instead of an additive counter.
  bool get isMaxMetric =>
      this == ProgressMetric.waveReached || this == ProgressMetric.bestCombo;

  /// Metrics that describe a collection rather than an action counter.
  bool get isCollection =>
      this == ProgressMetric.equipmentOwned ||
      this == ProgressMetric.arenasUnlocked ||
      this == ProgressMetric.petsUnlocked ||
      this == ProgressMetric.talentsUnlocked;
}

/// Lifetime counters persisted between sessions. Live run counters are folded
/// in once per run payout (death, victory, abandon, stage transition).
class MetaStats {
  MetaStats({
    this.totalKills = 0,
    this.totalBossKills = 0,
    this.bestWave = 0,
    this.bestCombo = 0,
    this.totalUltimates = 0,
    this.totalChests = 0,
    this.totalRuns = 0,
    this.totalWins = 0,
    this.totalStage2Wins = 0,
    this.totalCoinsEarned = 0,
    this.totalEssence = 0,
    this.totalEquipmentFound = 0,
    this.totalXp = 0,
  });

  int totalKills;
  int totalBossKills;
  int bestWave;
  int bestCombo;
  int totalUltimates;
  int totalChests;
  int totalRuns;
  int totalWins;
  int totalStage2Wins;
  int totalCoinsEarned;
  int totalEssence;
  int totalEquipmentFound;
  int totalXp;

  /// Coins granted every time the account levels up.
  static const int levelUpReward = 20;

  /// XP needed to advance from [level] to the next account level.
  static int xpForLevel(int level) => 100 + (level - 1) * 60;

  /// Account level derived from lifetime XP. Starts at 1.
  static int levelForXp(int xp) {
    var level = 1;
    var remaining = math.max(0, xp);
    while (remaining >= xpForLevel(level)) {
      remaining -= xpForLevel(level);
      level++;
    }
    return level;
  }

  int get accountLevel => levelForXp(totalXp);

  /// XP accumulated inside the current account level.
  int get xpIntoLevel {
    var level = 1;
    var remaining = math.max(0, totalXp);
    while (remaining >= xpForLevel(level)) {
      remaining -= xpForLevel(level);
      level++;
    }
    return remaining;
  }

  int get xpForNextLevel => xpForLevel(accountLevel);

  double get xpFraction =>
      (xpIntoLevel / xpForNextLevel).clamp(0.0, 1.0);

  /// Value of an action-based metric (collection metrics live on RunState).
  int valueOf(ProgressMetric metric) => switch (metric) {
    ProgressMetric.kills => totalKills,
    ProgressMetric.bossKills => totalBossKills,
    ProgressMetric.waveReached => bestWave,
    ProgressMetric.bestCombo => bestCombo,
    ProgressMetric.ultimatesUsed => totalUltimates,
    ProgressMetric.chestsOpened => totalChests,
    ProgressMetric.runsCompleted => totalRuns,
    ProgressMetric.wins => totalWins,
    ProgressMetric.stage2Wins => totalStage2Wins,
    ProgressMetric.coinsEarned => totalCoinsEarned,
    ProgressMetric.essenceCollected => totalEssence,
    ProgressMetric.equipmentFound => totalEquipmentFound,
    _ => 0,
  };

  /// Folds one finished run (or stage payout) into the lifetime counters.
  ///
  /// Returns how many account levels were gained so the caller can pay the
  /// level-up coin reward.
  int addRun({
    required int kills,
    required int bossKills,
    required int wave,
    required int bestCombo,
    required int ultimates,
    required int chests,
    required int coinsEarned,
    required int essence,
    required int equipmentFound,
    required bool won,
    required int stage,
    double xpMul = 1,
  }) {
    final levelBefore = accountLevel;
    final safeKills = math.max(0, kills);
    final safeBosses = math.max(0, bossKills);
    totalKills += safeKills;
    totalBossKills += safeBosses;
    bestWave = math.max(bestWave, wave);
    this.bestCombo = math.max(this.bestCombo, bestCombo);
    totalUltimates += math.max(0, ultimates);
    totalChests += math.max(0, chests);
    totalRuns += 1;
    if (won) {
      totalWins += 1;
      if (stage >= 2) totalStage2Wins += 1;
    }
    totalCoinsEarned += math.max(0, coinsEarned);
    totalEssence += math.max(0, essence);
    totalEquipmentFound += math.max(0, equipmentFound);
    totalXp +=
        ((safeKills * 3 +
                    safeBosses * 10 +
                    math.max(0, wave) * 8 +
                    (won ? 80 : 0) +
                    (won && stage > 1 ? (stage - 1) * 40 : 0)) *
                xpMul)
            .round();
    return accountLevel - levelBefore;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'kills': totalKills,
    'bossKills': totalBossKills,
    'bestWave': bestWave,
    'bestCombo': bestCombo,
    'ultimates': totalUltimates,
    'chests': totalChests,
    'runs': totalRuns,
    'wins': totalWins,
    'stage2Wins': totalStage2Wins,
    'coinsEarned': totalCoinsEarned,
    'essence': totalEssence,
    'equipmentFound': totalEquipmentFound,
    'xp': totalXp,
  };

  factory MetaStats.fromJson(Map<String, dynamic> json) {
    int read(String key) {
      final value = json[key];
      return value is int ? value : (value is num ? value.toInt() : 0);
    }

    return MetaStats(
      totalKills: read('kills'),
      totalBossKills: read('bossKills'),
      bestWave: read('bestWave'),
      bestCombo: read('bestCombo'),
      totalUltimates: read('ultimates'),
      totalChests: read('chests'),
      totalRuns: read('runs'),
      totalWins: read('wins'),
      totalStage2Wins: read('stage2Wins'),
      totalCoinsEarned: read('coinsEarned'),
      totalEssence: read('essence'),
      totalEquipmentFound: read('equipmentFound'),
      totalXp: read('xp'),
    );
  }

  MetaStats copy() => MetaStats.fromJson(toJson());
}

/// A date-seeded, offline-only challenge that modifies one run.
///
/// Because the template is picked from the calendar day number, every device
/// (and every reload) gets the exact same challenge without any server.
class DailyChallenge {
  const DailyChallenge({
    required this.id,
    required this.name,
    required this.description,
    required this.bonusCoins,
    this.enemyHpMul = 1,
    this.enemyDamageMul = 1,
    this.enemySpeedMul = 1,
    this.enemyCountMul = 1,
    this.coinMul = 1,
    this.playerDamageMul = 1,
    this.playerMaxHpMul = 1,
  });

  final String id;
  final String name;
  final String description;

  /// Extra coins granted once per day for finishing a run with the challenge.
  final int bonusCoins;

  final double enemyHpMul;
  final double enemyDamageMul;
  final double enemySpeedMul;
  final double enemyCountMul;
  final double coinMul;
  final double playerDamageMul;
  final double playerMaxHpMul;

  bool get hasEnemyModifiers =>
      enemyHpMul != 1 ||
      enemyDamageMul != 1 ||
      enemySpeedMul != 1 ||
      enemyCountMul != 1;

  static const List<DailyChallenge> all = <DailyChallenge>[
    DailyChallenge(
      id: 'night_raid',
      name: 'غارة الليل',
      description: 'الأعداء أسرع بـ20% — لكن المكافأة أكبر',
      bonusCoins: 40,
      enemySpeedMul: 1.20,
    ),
    DailyChallenge(
      id: 'golden_blood',
      name: 'دماء ذهبية',
      description: 'العملات ×1.5 لكن صحة الأعداء ×1.25',
      bonusCoins: 35,
      coinMul: 1.5,
      enemyHpMul: 1.25,
    ),
    DailyChallenge(
      id: 'iron_will',
      name: 'إرادة الحديد',
      description: 'صحة الأعداء ×1.3 وضررك +20%',
      bonusCoins: 40,
      enemyHpMul: 1.30,
      playerDamageMul: 1.20,
    ),
    DailyChallenge(
      id: 'chaos_tide',
      name: 'طوفان الفوضى',
      description: 'عدد الأعداء ×1.25 — المكافأة الأكبر',
      bonusCoins: 50,
      enemyCountMul: 1.25,
    ),
    DailyChallenge(
      id: 'ferocity',
      name: 'ضراوة',
      description: 'ضرر الأعداء ×1.3 — خليك سريع',
      bonusCoins: 45,
      enemyDamageMul: 1.30,
    ),
    DailyChallenge(
      id: 'glass_cannon',
      name: 'مدفع زجاجي',
      description: 'صحتك القصوى ×0.8 لكن ضررك ×1.35',
      bonusCoins: 45,
      playerMaxHpMul: 0.80,
      playerDamageMul: 1.35,
    ),
    DailyChallenge(
      id: 'storm_race',
      name: 'سباق العاصفة',
      description: 'أعداء أسرع 15% وأقوى 15%',
      bonusCoins: 55,
      enemySpeedMul: 1.15,
      enemyHpMul: 1.15,
      enemyDamageMul: 1.15,
    ),
  ];

  static String dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Whole days since the Unix epoch in UTC, used as a deterministic seed.
  static int dayNumber(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  static DailyChallenge forDate(DateTime date) =>
      all[dayNumber(date) % all.length];
}

/// Persisted toggle + once-per-day claim date for the daily challenge.
class DailyChallengeState {
  DailyChallengeState({this.enabled = false, this.lastClaimedDate});

  bool enabled;
  String? lastClaimedDate;

  bool claimedOn(DateTime date) =>
      lastClaimedDate == DailyChallenge.dateKey(date);

  void markClaimed(DateTime date) {
    lastClaimedDate = DailyChallenge.dateKey(date);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'enabled': enabled,
    'lastClaimed': lastClaimedDate,
  };

  factory DailyChallengeState.fromJson(Map<String, dynamic> json) =>
      DailyChallengeState(
        enabled: json['enabled'] == true,
        lastClaimedDate: json['lastClaimed'] is String
            ? json['lastClaimed'] as String
            : null,
      );

  DailyChallengeState copy() => DailyChallengeState(
    enabled: enabled,
    lastClaimedDate: lastClaimedDate,
  );
}
