import 'dart:math' as math;

/// Permanent per-hero progression: talent nodes bought with coins earned by
/// slaying enemies and bosses.
enum TalentBranch { blade, guardian, swift }

extension TalentBranchX on TalentBranch {
  String get label => labelForHero('steve');

  String labelForHero(String heroId) => switch ((heroId, this)) {
    ('alex', TalentBranch.blade) => 'اللهب',
    ('alex', TalentBranch.guardian) => 'الحماية',
    ('alex', TalentBranch.swift) => 'الرياح',
    ('arthur', TalentBranch.blade) => 'العدالة',
    ('arthur', TalentBranch.guardian) => 'الحصن',
    ('arthur', TalentBranch.swift) => 'الفروسية',
    (_, TalentBranch.blade) => 'النصل',
    (_, TalentBranch.guardian) => 'الحارس',
    (_, TalentBranch.swift) => 'السرعة',
  };

  int get colorValue => switch (this) {
    TalentBranch.blade => 0xFFE3534B,
    TalentBranch.guardian => 0xFF8AC6FF,
    TalentBranch.swift => 0xFF8AE9A0,
  };
}

/// One node in a hero's skill tree.
///
/// [tier] unlocks progressively within that hero's branch: tier N requires
/// N-1 nodes already bought in the same hero + branch.
class Talent {
  const Talent({
    required this.id,
    required this.heroId,
    required this.branch,
    required this.tier,
    required this.name,
    required this.description,
    required this.cost,
    this.hpFlat = 0,
    this.damageFlat = 0,
    this.speedFlat = 0,
    this.damagePct = 0,
    this.maxHpPct = 0,
    this.attackSpeedPct = 0,
    this.critChance = 0,
    this.dodgeCooldownMul = 1,
    this.ultimateCooldownMul = 1,
  });

  final String id;
  final String heroId;
  final TalentBranch branch;
  final int tier;
  final String name;
  final String description;

  /// Cost in coins.
  final int cost;

  final double hpFlat;
  final double damageFlat;
  final double speedFlat;
  final double damagePct;
  final double maxHpPct;
  final double attackSpeedPct;
  final double critChance;
  final double dodgeCooldownMul;
  final double ultimateCooldownMul;
}

/// 45 nodes: 15 tailored nodes (3 branches × 5 tiers) per hero.
const List<Talent> allTalents = <Talent>[
  // =========================================================================
  // STEVE — Sword & Blade Warrior
  // =========================================================================
  Talent(
    id: 'steve_blade_1',
    heroId: 'steve',
    branch: TalentBranch.blade,
    tier: 1,
    name: 'حدّ السيف',
    description: '+3 ضرر أساسي',
    cost: 15,
    damageFlat: 3,
  ),
  Talent(
    id: 'steve_blade_2',
    heroId: 'steve',
    branch: TalentBranch.blade,
    tier: 2,
    name: 'صقل النصل',
    description: '+12% ضرر',
    cost: 35,
    damagePct: 0.12,
  ),
  Talent(
    id: 'steve_blade_3',
    heroId: 'steve',
    branch: TalentBranch.blade,
    tier: 3,
    name: 'حافة الموت',
    description: '+6 ضرر · +12% ضرر',
    cost: 75,
    damageFlat: 6,
    damagePct: 0.12,
  ),
  Talent(
    id: 'steve_guardian_1',
    heroId: 'steve',
    branch: TalentBranch.guardian,
    tier: 1,
    name: 'درع المحارب',
    description: '+20 صحة قصوى',
    cost: 15,
    hpFlat: 20,
  ),
  Talent(
    id: 'steve_guardian_2',
    heroId: 'steve',
    branch: TalentBranch.guardian,
    tier: 2,
    name: 'قلب حديدي',
    description: '+12% صحة قصوى',
    cost: 35,
    maxHpPct: 0.12,
  ),
  Talent(
    id: 'steve_guardian_3',
    heroId: 'steve',
    branch: TalentBranch.guardian,
    tier: 3,
    name: 'إرادة الفولاذ',
    description: '+45 صحة · ألتيميت أسرع 15%',
    cost: 75,
    hpFlat: 45,
    ultimateCooldownMul: 0.85,
  ),
  Talent(
    id: 'steve_swift_1',
    heroId: 'steve',
    branch: TalentBranch.swift,
    tier: 1,
    name: 'قبضة سريعة',
    description: '+10% سرعة هجوم',
    cost: 15,
    attackSpeedPct: 0.10,
  ),
  Talent(
    id: 'steve_swift_2',
    heroId: 'steve',
    branch: TalentBranch.swift,
    tier: 2,
    name: 'خطوة خاطفة',
    description: '+14 سرعة · دودج أسرع 18%',
    cost: 35,
    speedFlat: 14,
    dodgeCooldownMul: 0.82,
  ),
  Talent(
    id: 'steve_swift_3',
    heroId: 'steve',
    branch: TalentBranch.swift,
    tier: 3,
    name: 'عاصفة القتال',
    description: '+15% سرعة هجوم · +6% حاسمة',
    cost: 75,
    attackSpeedPct: 0.15,
    critChance: 0.06,
  ),
  Talent(
    id: 'steve_blade_4',
    heroId: 'steve',
    branch: TalentBranch.blade,
    tier: 4,
    name: 'إرث النصل',
    description: '+10 ضرر · +20% ضرر',
    cost: 120,
    damageFlat: 10,
    damagePct: 0.20,
  ),
  Talent(
    id: 'steve_guardian_4',
    heroId: 'steve',
    branch: TalentBranch.guardian,
    tier: 4,
    name: 'قلب التنين',
    description: '+80 صحة · +20% صحة قصوى',
    cost: 120,
    hpFlat: 80,
    maxHpPct: 0.20,
  ),
  Talent(
    id: 'steve_swift_4',
    heroId: 'steve',
    branch: TalentBranch.swift,
    tier: 4,
    name: 'ظل الريح',
    description: '+20% سرعة هجوم · دودج أسرع 25%',
    cost: 120,
    attackSpeedPct: 0.20,
    dodgeCooldownMul: 0.75,
  ),
  Talent(
    id: 'steve_blade_5',
    heroId: 'steve',
    branch: TalentBranch.blade,
    tier: 5,
    name: 'سيّد النصال',
    description: '+14 ضرر · +25% ضرر',
    cost: 200,
    damageFlat: 14,
    damagePct: 0.25,
  ),
  Talent(
    id: 'steve_guardian_5',
    heroId: 'steve',
    branch: TalentBranch.guardian,
    tier: 5,
    name: 'جسد الأسطورة',
    description: '+120 صحة · +25% صحة قصوى',
    cost: 200,
    hpFlat: 120,
    maxHpPct: 0.25,
  ),
  Talent(
    id: 'steve_swift_5',
    heroId: 'steve',
    branch: TalentBranch.swift,
    tier: 5,
    name: 'إعصار الفولاذ',
    description: '+25% سرعة هجوم · +10% حاسمة · ألتيميت أسرع 15%',
    cost: 200,
    attackSpeedPct: 0.25,
    critChance: 0.10,
    ultimateCooldownMul: 0.85,
  ),

  // =========================================================================
  // ALEX — Fire & Tornado Sorceress
  // =========================================================================
  Talent(
    id: 'alex_blade_1',
    heroId: 'alex',
    branch: TalentBranch.blade,
    tier: 1,
    name: 'شرارة السحر',
    description: '+4 ضرر أساسي',
    cost: 15,
    damageFlat: 4,
  ),
  Talent(
    id: 'alex_blade_2',
    heroId: 'alex',
    branch: TalentBranch.blade,
    tier: 2,
    name: 'نار متقدة',
    description: '+14% ضرر',
    cost: 35,
    damagePct: 0.14,
  ),
  Talent(
    id: 'alex_blade_3',
    heroId: 'alex',
    branch: TalentBranch.blade,
    tier: 3,
    name: 'سيدة العاصفة',
    description: '+7 ضرر · +15% ضرر',
    cost: 75,
    damageFlat: 7,
    damagePct: 0.15,
  ),
  Talent(
    id: 'alex_guardian_1',
    heroId: 'alex',
    branch: TalentBranch.guardian,
    tier: 1,
    name: 'عباءة السحر',
    description: '+15 صحة قصوى',
    cost: 15,
    hpFlat: 15,
  ),
  Talent(
    id: 'alex_guardian_2',
    heroId: 'alex',
    branch: TalentBranch.guardian,
    tier: 2,
    name: 'حاجز طاقة',
    description: '+12% صحة قصوى',
    cost: 35,
    maxHpPct: 0.12,
  ),
  Talent(
    id: 'alex_guardian_3',
    heroId: 'alex',
    branch: TalentBranch.guardian,
    tier: 3,
    name: 'روح متقدة',
    description: '+35 صحة · +8% فرصة حاسمة',
    cost: 75,
    hpFlat: 35,
    critChance: 0.08,
  ),
  Talent(
    id: 'alex_swift_1',
    heroId: 'alex',
    branch: TalentBranch.swift,
    tier: 1,
    name: 'رشاقة الساحرة',
    description: '+16 سرعة حركة',
    cost: 15,
    speedFlat: 16,
  ),
  Talent(
    id: 'alex_swift_2',
    heroId: 'alex',
    branch: TalentBranch.swift,
    tier: 2,
    name: 'وميض سحري',
    description: 'دودج أسرع بـ22%',
    cost: 35,
    dodgeCooldownMul: 0.78,
  ),
  Talent(
    id: 'alex_swift_3',
    heroId: 'alex',
    branch: TalentBranch.swift,
    tier: 3,
    name: 'تسارع المانا',
    description: '+12% سرعة هجوم · ألتيميت أسرع 20%',
    cost: 75,
    attackSpeedPct: 0.12,
    ultimateCooldownMul: 0.80,
  ),
  Talent(
    id: 'alex_blade_4',
    heroId: 'alex',
    branch: TalentBranch.blade,
    tier: 4,
    name: 'قلب النار',
    description: '+10 ضرر · +20% ضرر',
    cost: 120,
    damageFlat: 10,
    damagePct: 0.20,
  ),
  Talent(
    id: 'alex_guardian_4',
    heroId: 'alex',
    branch: TalentBranch.guardian,
    tier: 4,
    name: 'حجاب اللهب',
    description: '+70 صحة · +8% فرصة حاسمة',
    cost: 120,
    hpFlat: 70,
    critChance: 0.08,
  ),
  Talent(
    id: 'alex_swift_4',
    heroId: 'alex',
    branch: TalentBranch.swift,
    tier: 4,
    name: 'عين الإعصار',
    description: '+18% سرعة هجوم · ألتيميت أسرع 25%',
    cost: 120,
    attackSpeedPct: 0.18,
    ultimateCooldownMul: 0.75,
  ),
  Talent(
    id: 'alex_blade_5',
    heroId: 'alex',
    branch: TalentBranch.blade,
    tier: 5,
    name: 'انفجار النجم',
    description: '+14 ضرر · +25% ضرر · +8% حاسمة',
    cost: 200,
    damageFlat: 14,
    damagePct: 0.25,
    critChance: 0.08,
  ),
  Talent(
    id: 'alex_guardian_5',
    heroId: 'alex',
    branch: TalentBranch.guardian,
    tier: 5,
    name: 'تاج اللهب',
    description: '+100 صحة · +20% صحة قصوى · ألتيميت أسرع 15%',
    cost: 200,
    hpFlat: 100,
    maxHpPct: 0.20,
    ultimateCooldownMul: 0.85,
  ),
  Talent(
    id: 'alex_swift_5',
    heroId: 'alex',
    branch: TalentBranch.swift,
    tier: 5,
    name: 'زمن الرياح',
    description: '+22% سرعة هجوم · دودج أسرع 25% · +16 سرعة',
    cost: 200,
    attackSpeedPct: 0.22,
    speedFlat: 16,
    dodgeCooldownMul: 0.75,
  ),

  // =========================================================================
  // ARTHUR — Royal Guard Knight
  // =========================================================================
  Talent(
    id: 'arthur_blade_1',
    heroId: 'arthur',
    branch: TalentBranch.blade,
    tier: 1,
    name: 'سيف الفارس',
    description: '+3 ضرر أساسي',
    cost: 15,
    damageFlat: 3,
  ),
  Talent(
    id: 'arthur_blade_2',
    heroId: 'arthur',
    branch: TalentBranch.blade,
    tier: 2,
    name: 'ضربة القائد',
    description: '+10% ضرر · +5% حاسمة',
    cost: 35,
    damagePct: 0.10,
    critChance: 0.05,
  ),
  Talent(
    id: 'arthur_blade_3',
    heroId: 'arthur',
    branch: TalentBranch.blade,
    tier: 3,
    name: 'نصل الملك',
    description: '+5 ضرر · +15% ضرر',
    cost: 75,
    damageFlat: 5,
    damagePct: 0.15,
  ),
  Talent(
    id: 'arthur_guardian_1',
    heroId: 'arthur',
    branch: TalentBranch.guardian,
    tier: 1,
    name: 'درع ملكي',
    description: '+30 صحة قصوى',
    cost: 15,
    hpFlat: 30,
  ),
  Talent(
    id: 'arthur_guardian_2',
    heroId: 'arthur',
    branch: TalentBranch.guardian,
    tier: 2,
    name: 'قلب الأسد',
    description: '+15% صحة قصوى',
    cost: 35,
    maxHpPct: 0.15,
  ),
  Talent(
    id: 'arthur_guardian_3',
    heroId: 'arthur',
    branch: TalentBranch.guardian,
    tier: 3,
    name: 'حصن لا يُقهر',
    description: '+60 صحة · +15% صحة',
    cost: 75,
    hpFlat: 60,
    maxHpPct: 0.15,
  ),
  Talent(
    id: 'arthur_swift_1',
    heroId: 'arthur',
    branch: TalentBranch.swift,
    tier: 1,
    name: 'مسيرة الحرس',
    description: '+12 سرعة حركة',
    cost: 15,
    speedFlat: 12,
  ),
  Talent(
    id: 'arthur_swift_2',
    heroId: 'arthur',
    branch: TalentBranch.swift,
    tier: 2,
    name: 'تكتيك المعركة',
    description: '+8% سرعة هجوم · دودج أسرع 18%',
    cost: 35,
    attackSpeedPct: 0.08,
    dodgeCooldownMul: 0.82,
  ),
  Talent(
    id: 'arthur_swift_3',
    heroId: 'arthur',
    branch: TalentBranch.swift,
    tier: 3,
    name: 'نداء الفرسان',
    description: '+10% سرعة هجوم · ألتيميت أسرع 25%',
    cost: 75,
    attackSpeedPct: 0.10,
    ultimateCooldownMul: 0.75,
  ),
  Talent(
    id: 'arthur_blade_4',
    heroId: 'arthur',
    branch: TalentBranch.blade,
    tier: 4,
    name: 'سيف الملك',
    description: '+8 ضرر · +15% ضرر · +8% حاسمة',
    cost: 120,
    damageFlat: 8,
    damagePct: 0.15,
    critChance: 0.08,
  ),
  Talent(
    id: 'arthur_guardian_4',
    heroId: 'arthur',
    branch: TalentBranch.guardian,
    tier: 4,
    name: 'الحصن الأبدي',
    description: '+100 صحة · +20% صحة قصوى',
    cost: 120,
    hpFlat: 100,
    maxHpPct: 0.20,
  ),
  Talent(
    id: 'arthur_swift_4',
    heroId: 'arthur',
    branch: TalentBranch.swift,
    tier: 4,
    name: 'زحف الفرسان',
    description: '+15% سرعة هجوم · دودج أسرع 25% · +10 سرعة',
    cost: 120,
    attackSpeedPct: 0.15,
    speedFlat: 10,
    dodgeCooldownMul: 0.75,
  ),
  Talent(
    id: 'arthur_blade_5',
    heroId: 'arthur',
    branch: TalentBranch.blade,
    tier: 5,
    name: 'عدالة الملك',
    description: '+12 ضرر · +22% ضرر · +10% حاسمة',
    cost: 200,
    damageFlat: 12,
    damagePct: 0.22,
    critChance: 0.10,
  ),
  Talent(
    id: 'arthur_guardian_5',
    heroId: 'arthur',
    branch: TalentBranch.guardian,
    tier: 5,
    name: 'قلعة الأبد',
    description: '+160 صحة · +25% صحة قصوى · دودج أسرع 15%',
    cost: 200,
    hpFlat: 160,
    maxHpPct: 0.25,
    dodgeCooldownMul: 0.85,
  ),
  Talent(
    id: 'arthur_swift_5',
    heroId: 'arthur',
    branch: TalentBranch.swift,
    tier: 5,
    name: 'مسيرة النصر',
    description: '+18% سرعة هجوم · +16 سرعة · ألتيميت أسرع 20%',
    cost: 200,
    attackSpeedPct: 0.18,
    speedFlat: 16,
    ultimateCooldownMul: 0.80,
  ),
];

List<Talent> talentsForHero(String heroId) =>
    allTalents.where((t) => t.heroId == heroId).toList(growable: false);

/// Persisted talent state per hero + shared coin wallet.
class TalentProgress {
  TalentProgress({Map<String, Set<String>>? unlockedByHero, this.coins = 0})
    : unlockedByHero = unlockedByHero ?? <String, Set<String>>{};

  final Map<String, Set<String>> unlockedByHero;
  int coins;

  Set<String> _setFor(String heroId) =>
      unlockedByHero.putIfAbsent(heroId, () => <String>{});

  bool isUnlocked(Talent talent) =>
      unlockedByHero[talent.heroId]?.contains(talent.id) ?? false;

  int countIn(String heroId, TalentBranch branch) => allTalents
      .where((t) => t.heroId == heroId && t.branch == branch && isUnlocked(t))
      .length;

  /// Tier N needs N-1 nodes already unlocked in the same hero & branch.
  bool isAvailable(Talent talent) =>
      !isUnlocked(talent) &&
      countIn(talent.heroId, talent.branch) >= talent.tier - 1;

  bool canUnlock(Talent talent) => coins >= talent.cost && isAvailable(talent);

  bool unlock(Talent talent) {
    if (!canUnlock(talent)) return false;
    coins -= talent.cost;
    _setFor(talent.heroId).add(talent.id);
    return true;
  }

  List<Talent> ownedFor(String heroId) => allTalents
      .where((t) => t.heroId == heroId && isUnlocked(t))
      .toList(growable: false);

  // --- Aggregated bonuses per hero -----------------------------------------

  double hpFlatFor(String heroId) =>
      ownedFor(heroId).fold(0, (sum, t) => sum + t.hpFlat);

  double hpPctFor(String heroId) =>
      ownedFor(heroId).fold(0, (sum, t) => sum + t.maxHpPct);

  double damageFlatFor(String heroId) =>
      ownedFor(heroId).fold(0, (sum, t) => sum + t.damageFlat);

  double damagePctFor(String heroId) =>
      ownedFor(heroId).fold(0, (sum, t) => sum + t.damagePct);

  double speedFlatFor(String heroId) =>
      ownedFor(heroId).fold(0, (sum, t) => sum + t.speedFlat);

  double attackSpeedPctFor(String heroId) =>
      ownedFor(heroId).fold(0, (sum, t) => sum + t.attackSpeedPct);

  double critChanceFor(String heroId) =>
      ownedFor(heroId).fold(0, (sum, t) => sum + t.critChance);

  double dodgeCooldownMulFor(String heroId) => math.max(
    0.5,
    ownedFor(heroId).fold<double>(1, (m, t) => m * t.dodgeCooldownMul),
  );

  double ultimateCooldownMulFor(String heroId) => math.max(
    0.5,
    ownedFor(heroId).fold<double>(1, (m, t) => m * t.ultimateCooldownMul),
  );

  TalentProgress copy() => TalentProgress(
    unlockedByHero: <String, Set<String>>{
      for (final e in unlockedByHero.entries) e.key: Set<String>.of(e.value),
    },
    coins: coins,
  );
}
