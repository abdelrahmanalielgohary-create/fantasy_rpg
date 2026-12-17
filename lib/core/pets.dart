import 'dart:math' as math;

/// Playable companion types that can be unlocked, equipped, and upgraded with
/// coins in the Pet Sanctuary.
enum PetType {
  wolf,
  cat,
  miniDragon,
  spirit;

  String get id => name;

  static PetType fromId(String id) => PetType.values.firstWhere(
    (p) => p.name == id,
    orElse: () => PetType.wolf,
  );
}

class PetBlueprint {
  const PetBlueprint({
    required this.type,
    required this.name,
    required this.role,
    required this.skillName,
    required this.skillDescription,
    required this.unlockCost,
    required this.colorValue,
    required this.accentValue,
    this.maxLevel = 8,
  });

  final PetType type;
  final String name;
  final String role;
  final String skillName;
  final String skillDescription;
  final int unlockCost;
  final int colorValue;
  final int accentValue;
  final int maxLevel;

  int upgradeCost(int currentLevel) => currentLevel * 25;
}

const Map<PetType, PetBlueprint> petBlueprints = <PetType, PetBlueprint>{
  PetType.wolf: PetBlueprint(
    type: PetType.wolf,
    name: 'الذئب الرمادي',
    role: 'مقاتل قريب',
    skillName: 'عواء الصياد',
    skillDescription: 'كل 3 ضربات يضرب بضرر مضاعف ويرفع سرعة هجومك مؤقتًا',
    unlockCost: 0,
    colorValue: 0xFF9AA3B2,
    accentValue: 0xFFE8E4F0,
  ),
  PetType.cat: PetBlueprint(
    type: PetType.cat,
    name: 'القطة الظلية',
    role: 'دعم وهجوم سريع',
    skillName: 'مخلب الحظ',
    skillDescription:
        'هجمات سريعة تزيد فرصة الضربة الحاسمة وتجذب الجواهر القريبة',
    unlockCost: 45,
    colorValue: 0xFFE3B04B,
    accentValue: 0xFFFFF2B0,
  ),
  PetType.miniDragon: PetBlueprint(
    type: PetType.miniDragon,
    name: 'التنين الصغير',
    role: 'هجوم بعيد المدى',
    skillName: 'نَفَس الجمر',
    skillDescription:
        'يطلق كرات طاقة بعيدة المدى وكل 3 طلقات يشعل الوحوش بالنار',
    unlockCost: 90,
    colorValue: 0xFF8B5CF6,
    accentValue: 0xFFFF7A33,
  ),
  PetType.spirit: PetBlueprint(
    type: PetType.spirit,
    name: 'الروح الحارسة',
    role: 'داعم دفاعي',
    skillName: 'هالة الصقيع والشفاء',
    skillDescription: 'تبطّئ الوحوش القريبة وتعالجك دوريًا أثناء القتال',
    unlockCost: 140,
    colorValue: 0xFF6FB8E8,
    accentValue: 0xFF7CE38B,
  ),
};

/// Persistent companion unlocks, levels, and currently equipped pet.
class PetProgress {
  PetProgress({
    Set<PetType>? unlocked,
    Map<PetType, int>? levels,
    this.selected = PetType.wolf,
  }) : unlocked = unlocked ?? <PetType>{PetType.wolf},
       levels = levels ?? <PetType, int>{PetType.wolf: 1} {
    this.unlocked.add(PetType.wolf);
    this.levels.putIfAbsent(PetType.wolf, () => 1);
    if (!this.unlocked.contains(selected)) {
      selected = PetType.wolf;
    }
  }

  final Set<PetType> unlocked;
  final Map<PetType, int> levels;
  PetType selected;

  bool isUnlocked(PetType type) => unlocked.contains(type);

  int levelOf(PetType type) {
    final bp = petBlueprints[type]!;
    return (levels[type] ?? 1).clamp(1, bp.maxLevel);
  }

  bool isMaxLevel(PetType type) =>
      levelOf(type) >= petBlueprints[type]!.maxLevel;

  int upgradeCost(PetType type) =>
      petBlueprints[type]!.upgradeCost(levelOf(type));

  bool canBuy(PetType type, int coins) =>
      !isUnlocked(type) && coins >= petBlueprints[type]!.unlockCost;

  bool canUpgrade(PetType type, int coins) =>
      isUnlocked(type) && !isMaxLevel(type) && coins >= upgradeCost(type);

  bool select(PetType type) {
    if (!isUnlocked(type)) return false;
    selected = type;
    return true;
  }

  /// Evolution tier: 0 = base (1-3), 1 = evolved (4-6), 2 = mythic (7-8).
  int evolutionStage(PetType type) {
    final level = levelOf(type);
    if (level >= 7) return 2;
    if (level >= 4) return 1;
    return 0;
  }

  String evolutionLabel(PetType type) => switch (evolutionStage(type)) {
    0 => 'أساسي',
    1 => 'متطوّر',
    _ => 'أسطوري',
  };

  /// Next level that unlocks an evolution, or null at max evolution.
  int? nextEvolutionLevel(PetType type) {
    final level = levelOf(type);
    if (level < 4) return 4;
    if (level < 7) return 7;
    return null;
  }

  /// Damage scale for the companion's attacks & skills based on its level and
  /// evolution stage.
  double damageScale(PetType type) =>
      1.0 +
      (levelOf(type) - 1) * 0.25 +
      evolutionStage(type) * 0.10;

  /// Attack cooldown scale (shorter interval at higher levels).
  double intervalScale(PetType type) =>
      math.max(0.55, 1.0 - (levelOf(type) - 1) * 0.08);

  /// Passive crit chance granted to the hero when the Shadow Cat is equipped.
  double get passiveCritBonus =>
      selected == PetType.cat ? 0.06 + (levelOf(PetType.cat) - 1) * 0.03 : 0;

  /// Extra pickup magnet radius granted by the Shadow Cat.
  double get pickupMagnetRange =>
      selected == PetType.cat ? 75.0 + (levelOf(PetType.cat) - 1) * 20.0 : 0;

  PetProgress copy() => PetProgress(
    unlocked: Set<PetType>.of(unlocked),
    levels: Map<PetType, int>.of(levels),
    selected: selected,
  );
}
