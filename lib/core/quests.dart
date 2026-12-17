import 'dart:math' as math;

import 'meta_stats.dart';

/// Everything quests and achievements can measure: lifetime counters plus the
/// collection sizes that live on the run/meta state.
class ProgressSnapshot {
  const ProgressSnapshot({
    required this.stats,
    this.equipmentOwned = 0,
    this.arenasUnlocked = 0,
    this.petsUnlocked = 0,
    this.talentsUnlocked = 0,
  });

  final MetaStats stats;
  final int equipmentOwned;
  final int arenasUnlocked;
  final int petsUnlocked;
  final int talentsUnlocked;

  int valueOf(ProgressMetric metric) => switch (metric) {
    ProgressMetric.equipmentOwned => equipmentOwned,
    ProgressMetric.arenasUnlocked => arenasUnlocked,
    ProgressMetric.petsUnlocked => petsUnlocked,
    ProgressMetric.talentsUnlocked => talentsUnlocked,
    _ => stats.valueOf(metric),
  };
}

/// A single daily task or lifetime achievement.
class QuestDefinition {
  const QuestDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.metric,
    required this.target,
    required this.rewardCoins,
    this.category = QuestCategory.achievement,
  });

  final String id;
  final String title;
  final String description;
  final ProgressMetric metric;
  final int target;
  final int rewardCoins;
  final QuestCategory category;

  int get clampedTarget => math.max(1, target);
}

enum QuestCategory { daily, achievement }

/// Pool of daily quests. Three are picked deterministically for each calendar
/// day, so every device sees the same board without any server.
const List<QuestDefinition> dailyQuestPool = <QuestDefinition>[
  QuestDefinition(
    id: 'daily_kills_30',
    title: 'صياد الوحوش',
    description: 'اقتل 30 عدوًا في جولات اليوم',
    metric: ProgressMetric.kills,
    target: 30,
    rewardCoins: 20,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_kills_80',
    title: 'مذبحة الغزاة',
    description: 'اقتل 80 عدوًا في جولات اليوم',
    metric: ProgressMetric.kills,
    target: 80,
    rewardCoins: 40,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_boss_1',
    title: 'مطارد البوسات',
    description: 'اهزم بوسًا واحدًا اليوم',
    metric: ProgressMetric.bossKills,
    target: 1,
    rewardCoins: 20,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_boss_2',
    title: 'ساحق العمالقة',
    description: 'اهزم بوسين اليوم',
    metric: ProgressMetric.bossKills,
    target: 2,
    rewardCoins: 35,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_ultimate_8',
    title: 'قوة لا تنكسر',
    description: 'استخدم القدرة الخارقة 8 مرات اليوم',
    metric: ProgressMetric.ultimatesUsed,
    target: 8,
    rewardCoins: 20,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_chest_2',
    title: 'فاتح الصناديق',
    description: 'افتح صندوقين اليوم',
    metric: ProgressMetric.chestsOpened,
    target: 2,
    rewardCoins: 20,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_runs_3',
    title: 'مثابر',
    description: 'أكمل 3 جولات اليوم (فوز أو خسارة)',
    metric: ProgressMetric.runsCompleted,
    target: 3,
    rewardCoins: 25,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_win_1',
    title: 'نصر اليوم',
    description: 'اكسب جولة واحدة اليوم',
    metric: ProgressMetric.wins,
    target: 1,
    rewardCoins: 30,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_essence_150',
    title: 'جامع الجوهر',
    description: 'اجمع 150 جوهرًا اليوم',
    metric: ProgressMetric.essenceCollected,
    target: 150,
    rewardCoins: 20,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_coins_120',
    title: 'كيس الذهب',
    description: 'اكسب 120 عملة من الجولات اليوم',
    metric: ProgressMetric.coinsEarned,
    target: 120,
    rewardCoins: 25,
    category: QuestCategory.daily,
  ),
  QuestDefinition(
    id: 'daily_stage2_1',
    title: 'تحدي الساحة الملعونة',
    description: 'اكسب جولة في المرحلة 2 اليوم',
    metric: ProgressMetric.stage2Wins,
    target: 1,
    rewardCoins: 40,
    category: QuestCategory.daily,
  ),
];

/// Lifetime achievements. Progress is derived straight from the persisted
/// lifetime counters and collection sizes — no extra counters to keep in sync.
const List<QuestDefinition> allAchievements = <QuestDefinition>[
  QuestDefinition(
    id: 'ach_first_blood',
    title: 'أول دم',
    description: 'اقتل 10 أعداء',
    metric: ProgressMetric.kills,
    target: 10,
    rewardCoins: 20,
  ),
  QuestDefinition(
    id: 'ach_slayer_100',
    title: 'سفّاح',
    description: 'اقتل 100 عدو',
    metric: ProgressMetric.kills,
    target: 100,
    rewardCoins: 50,
  ),
  QuestDefinition(
    id: 'ach_slayer_1000',
    title: 'أسطورة الميدان',
    description: 'اقتل 1000 عدو',
    metric: ProgressMetric.kills,
    target: 1000,
    rewardCoins: 150,
  ),
  QuestDefinition(
    id: 'ach_boss_5',
    title: 'كاسر البوسات',
    description: 'اهزم 5 بوسات',
    metric: ProgressMetric.bossKills,
    target: 5,
    rewardCoins: 40,
  ),
  QuestDefinition(
    id: 'ach_boss_25',
    title: 'جلّاد العمالقة',
    description: 'اهزم 25 بوسًا',
    metric: ProgressMetric.bossKills,
    target: 25,
    rewardCoins: 120,
  ),
  QuestDefinition(
    id: 'ach_wave_10',
    title: 'الموجة العاشرة',
    description: 'اوصل للموجة 10',
    metric: ProgressMetric.waveReached,
    target: 10,
    rewardCoins: 50,
  ),
  QuestDefinition(
    id: 'ach_combo_30',
    title: 'سلسلة بلا توقف',
    description: 'وصل الكومبو لـ30 قتلة',
    metric: ProgressMetric.bestCombo,
    target: 30,
    rewardCoins: 40,
  ),
  QuestDefinition(
    id: 'ach_ultimate_50',
    title: 'غضب متكرر',
    description: 'استخدم القدرة الخارقة 50 مرة',
    metric: ProgressMetric.ultimatesUsed,
    target: 50,
    rewardCoins: 60,
  ),
  QuestDefinition(
    id: 'ach_chest_10',
    title: 'لص الكنوز',
    description: 'افتح 10 صناديق',
    metric: ProgressMetric.chestsOpened,
    target: 10,
    rewardCoins: 40,
  ),
  QuestDefinition(
    id: 'ach_runs_10',
    title: 'محترف',
    description: 'أكمل 10 جولات',
    metric: ProgressMetric.runsCompleted,
    target: 10,
    rewardCoins: 50,
  ),
  QuestDefinition(
    id: 'ach_win_1',
    title: 'أول انتصار',
    description: 'اكسب جولة واحدة',
    metric: ProgressMetric.wins,
    target: 1,
    rewardCoins: 40,
  ),
  QuestDefinition(
    id: 'ach_win_10',
    title: 'بطل متوّج',
    description: 'اكسب 10 جولات',
    metric: ProgressMetric.wins,
    target: 10,
    rewardCoins: 120,
  ),
  QuestDefinition(
    id: 'ach_stage2_win',
    title: 'فاتح الساحة الملعونة',
    description: 'اكسب جولة في المرحلة 2',
    metric: ProgressMetric.stage2Wins,
    target: 1,
    rewardCoins: 80,
  ),
  QuestDefinition(
    id: 'ach_coins_1000',
    title: 'ثري',
    description: 'اكسب 1000 عملة من الجولات',
    metric: ProgressMetric.coinsEarned,
    target: 1000,
    rewardCoins: 100,
  ),
  QuestDefinition(
    id: 'ach_equip_5',
    title: 'جامع العتاد',
    description: 'امتلك 5 قطع عتاد',
    metric: ProgressMetric.equipmentOwned,
    target: 5,
    rewardCoins: 50,
  ),
  QuestDefinition(
    id: 'ach_equip_all',
    title: 'خزانة الأسطورة',
    description: 'اجمع كل قطع العتاد (19)',
    metric: ProgressMetric.equipmentOwned,
    target: 19,
    rewardCoins: 200,
  ),
  QuestDefinition(
    id: 'ach_arena_3',
    title: 'مستكشف الساحات',
    description: 'افتح 3 ساحات',
    metric: ProgressMetric.arenasUnlocked,
    target: 3,
    rewardCoins: 50,
  ),
  QuestDefinition(
    id: 'ach_arena_all',
    title: 'سيّد الساحات',
    description: 'افتح كل الساحات (5)',
    metric: ProgressMetric.arenasUnlocked,
    target: 5,
    rewardCoins: 100,
  ),
  QuestDefinition(
    id: 'ach_pets_all',
    title: 'صديق الجميع',
    description: 'افتح كل الحيوانات (4)',
    metric: ProgressMetric.petsUnlocked,
    target: 4,
    rewardCoins: 80,
  ),
  QuestDefinition(
    id: 'ach_talents_6',
    title: 'طريق القوة',
    description: 'افتح 6 مهارات',
    metric: ProgressMetric.talentsUnlocked,
    target: 6,
    rewardCoins: 60,
  ),
  QuestDefinition(
    id: 'ach_talents_30',
    title: 'سيد الشجرة',
    description: 'افتح 30 مهارة',
    metric: ProgressMetric.talentsUnlocked,
    target: 30,
    rewardCoins: 180,
  ),
];

/// Persisted daily quest baseline/claims + claimed achievements.
///
/// Daily progress is the delta between the lifetime counter and the baseline
/// captured when the day's board is created, so it resets automatically at
/// midnight without any timer or background work.
class QuestLog {
  QuestLog({
    this.dailyDateKey,
    Map<String, int>? dailyBaseline,
    Set<String>? claimedDaily,
    Set<String>? claimedAchievements,
  }) : dailyBaseline = dailyBaseline ?? <String, int>{},
       claimedDaily = claimedDaily ?? <String>{},
       claimedAchievements = claimedAchievements ?? <String>{};

  String? dailyDateKey;
  final Map<String, int> dailyBaseline;
  final Set<String> claimedDaily;
  final Set<String> claimedAchievements;

  /// Deterministic board of three daily quests for [date].
  static List<QuestDefinition> dailyQuestsFor(DateTime date) {
    final seed = DailyChallenge.dayNumber(date) * 7919 + 17;
    final pool = List<QuestDefinition>.of(dailyQuestPool);
    pool.shuffle(math.Random(seed));
    return pool.take(3).toList(growable: false);
  }

  /// Creates (or keeps) today's board. Calling it on a new day clears the old
  /// progress baseline and claimed flags.
  void ensureDay(DateTime date, MetaStats stats) {
    final key = DailyChallenge.dateKey(date);
    if (dailyDateKey == key) return;
    dailyDateKey = key;
    claimedDaily.clear();
    dailyBaseline.clear();
    for (final quest in dailyQuestsFor(date)) {
      dailyBaseline[quest.metric.name] = stats.valueOf(quest.metric);
    }
  }

  bool isDailyClaimed(String questId) => claimedDaily.contains(questId);

  bool isAchievementClaimed(String id) => claimedAchievements.contains(id);

  /// Progress of today's quest, clamped to its target. Returns 0 when the
  /// quest was not part of the initialized day board.
  int dailyProgress(QuestDefinition quest, MetaStats stats) {
    final baseline = dailyBaseline[quest.metric.name];
    if (baseline == null) return 0;
    final delta = stats.valueOf(quest.metric) - baseline;
    return math.min(quest.clampedTarget, math.max(0, delta));
  }

  bool canClaimDaily(QuestDefinition quest, MetaStats stats) =>
      !isDailyClaimed(quest.id) &&
      dailyProgress(quest, stats) >= quest.clampedTarget;

  /// Marks [quest] as claimed and returns its coin reward (0 when not ready).
  int claimDaily(QuestDefinition quest, MetaStats stats) {
    if (!canClaimDaily(quest, stats)) return 0;
    claimedDaily.add(quest.id);
    return quest.rewardCoins;
  }

  int achievementProgress(QuestDefinition achievement, ProgressSnapshot snap) {
    final value = snap.valueOf(achievement.metric);
    return math.min(achievement.clampedTarget, math.max(0, value));
  }

  bool canClaimAchievement(QuestDefinition achievement, ProgressSnapshot snap) =>
      !isAchievementClaimed(achievement.id) &&
      achievementProgress(achievement, snap) >= achievement.clampedTarget;

  /// Marks [achievement] as claimed and returns its coin reward (0 if not ready).
  int claimAchievement(QuestDefinition achievement, ProgressSnapshot snap) {
    if (!canClaimAchievement(achievement, snap)) return 0;
    claimedAchievements.add(achievement.id);
    return achievement.rewardCoins;
  }

  /// Count of daily quests that can be claimed right now (for the menu badge).
  int claimableDailyCount(MetaStats stats, DateTime date) {
    if (dailyDateKey != DailyChallenge.dateKey(date)) return 0;
    var count = 0;
    for (final quest in dailyQuestsFor(date)) {
      if (canClaimDaily(quest, stats)) count++;
    }
    return count;
  }

  int claimableAchievementCount(ProgressSnapshot snap) {
    var count = 0;
    for (final achievement in allAchievements) {
      if (canClaimAchievement(achievement, snap)) count++;
    }
    return count;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'dailyDate': dailyDateKey,
    'baseline': dailyBaseline,
    'claimedDaily': claimedDaily.toList(),
    'claimedAchievements': claimedAchievements.toList(),
  };

  factory QuestLog.fromJson(Map<String, dynamic> json) {
    final baseline = <String, int>{};
    final rawBaseline = json['baseline'];
    if (rawBaseline is Map) {
      for (final entry in rawBaseline.entries) {
        final value = entry.value;
        if (entry.key is String && value is num) {
          baseline[entry.key as String] = value.toInt();
        }
      }
    }
    Set<String> readSet(Object? raw) {
      if (raw is List) return raw.whereType<String>().toSet();
      return <String>{};
    }

    return QuestLog(
      dailyDateKey: json['dailyDate'] is String
          ? json['dailyDate'] as String
          : null,
      dailyBaseline: baseline,
      claimedDaily: readSet(json['claimedDaily']),
      claimedAchievements: readSet(json['claimedAchievements']),
    );
  }

  QuestLog copy() => QuestLog.fromJson(toJson());
}
