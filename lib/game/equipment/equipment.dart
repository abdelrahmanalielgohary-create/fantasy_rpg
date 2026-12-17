import 'dart:math' as math;
import 'dart:ui';

import '../progression/upgrade.dart';

/// How a weapon class attacks. The player's attack routine branches on this,
/// so every class has a genuinely different feel instead of a stat reskin.
///
/// * `sword`   — balanced forward arc (the original feel).
/// * `staff`   — long-range magic bolt, slower swing.
/// * `spear`   — long narrow thrust with heavy knockback.
/// * `daggers` — very fast short swings, low per-hit damage.
/// * `bow`     — long-range arrow that pierces one extra target.
enum WeaponClass {
  sword,
  staff,
  spear,
  daggers,
  bow;

  String get label => switch (this) {
    WeaponClass.sword => 'سيف',
    WeaponClass.staff => 'عصا سحرية',
    WeaponClass.spear => 'رمح',
    WeaponClass.daggers => 'خناجر',
    WeaponClass.bow => 'قوس',
  };

  String get attackStyle => switch (this) {
    WeaponClass.sword => 'ضربة قوسية متوازنة',
    WeaponClass.staff => 'قذيفة سحرية بعيدة المدى',
    WeaponClass.spear => 'طعنة طويلة تدفع الأعداء',
    WeaponClass.daggers => 'ضربات سريعة قصيرة المدى',
    WeaponClass.bow => 'سهم بعيد يخترق هدفين',
  };

  bool get isRanged => this == WeaponClass.staff || this == WeaponClass.bow;

  /// Multiplier on the base 62px attack reach.
  double get reachMul => switch (this) {
    WeaponClass.sword => 1.0,
    WeaponClass.staff => 3.6,
    WeaponClass.spear => 1.45,
    WeaponClass.daggers => 0.8,
    WeaponClass.bow => 4.2,
  };

  /// Minimum dot product between aim and target direction. Negative values
  /// widen the cone past 180°.
  double get arcDot => switch (this) {
    WeaponClass.sword => 0.1,
    WeaponClass.staff => 0.0,
    WeaponClass.spear => 0.72,
    WeaponClass.daggers => -0.35,
    WeaponClass.bow => 0.0,
  };

  /// Multiplier on the base attack interval.
  double get intervalMul => switch (this) {
    WeaponClass.sword => 1.0,
    WeaponClass.staff => 1.05,
    WeaponClass.spear => 1.05,
    WeaponClass.daggers => 0.55,
    WeaponClass.bow => 0.95,
  };

  /// Multiplier on attack damage.
  double get damageMul => switch (this) {
    WeaponClass.sword => 1.0,
    WeaponClass.staff => 0.95,
    WeaponClass.spear => 1.12,
    WeaponClass.daggers => 0.6,
    WeaponClass.bow => 0.85,
  };

  /// Multiplier on knockback dealt by a hit.
  double get knockbackMul => switch (this) {
    WeaponClass.sword => 1.0,
    WeaponClass.staff => 0.6,
    WeaponClass.spear => 1.7,
    WeaponClass.daggers => 0.45,
    WeaponClass.bow => 0.5,
  };

  /// Projectile speed for ranged classes (unused by melee).
  double get projectileSpeed => switch (this) {
    WeaponClass.staff => 340,
    WeaponClass.bow => 430,
    _ => 0,
  };

  /// Extra enemies a projectile can pass through after its first hit.
  int get pierce => switch (this) {
    WeaponClass.bow => 1,
    _ => 0,
  };

  Color get color => switch (this) {
    WeaponClass.sword => const Color(0xFFC9D4E6),
    WeaponClass.staff => const Color(0xFFFF7A33),
    WeaponClass.spear => const Color(0xFFE3B04B),
    WeaponClass.daggers => const Color(0xFF8AE9FF),
    WeaponClass.bow => const Color(0xFF7CE38B),
  };
}

enum EquipmentSlot {
  weapon,
  armor,
  charm;

  String get label => switch (this) {
    EquipmentSlot.weapon => 'السلاح',
    EquipmentSlot.armor => 'الدرع',
    EquipmentSlot.charm => 'التعويذة',
  };
}

Color rarityColor(Rarity rarity) => switch (rarity) {
  Rarity.common => const Color(0xFFB8B2C9),
  Rarity.rare => const Color(0xFF8AC6FF),
  Rarity.epic => const Color(0xFFC084FC),
  Rarity.legendary => const Color(0xFFE3B04B),
};

/// One piece of equipment the player can own and equip.
class EquipmentItem {
  const EquipmentItem({
    required this.id,
    required this.name,
    required this.description,
    required this.slot,
    required this.rarity,
    this.mods = StatMods.zero,
    this.weaponClass,
    this.minStage = 1,
  });

  final String id;
  final String name;
  final String description;
  final EquipmentSlot slot;
  final Rarity rarity;
  final StatMods mods;

  /// Only set for [EquipmentSlot.weapon] items.
  final WeaponClass? weaponClass;

  /// First stage whose loot table can contain this item. Starters use 0.
  final int minStage;

  Color get color => rarityColor(rarity);
}

/// Every item in the game, with drop pools by rarity.
class EquipmentCatalog {
  EquipmentCatalog._();

  static const String starterWeaponId = 'iron_sword';
  static const String starterArmorId = 'wanderer_cloak';
  static const String starterCharmId = 'lucky_charm';

  static const Set<String> starterIds = <String>{
    starterWeaponId,
    starterArmorId,
    starterCharmId,
  };

  static const Map<EquipmentSlot, String> defaultEquipped = {
    EquipmentSlot.weapon: starterWeaponId,
    EquipmentSlot.armor: starterArmorId,
    EquipmentSlot.charm: starterCharmId,
  };

  /// Rarity weights for regular drops. The stage loot table can override them.
  static const Map<Rarity, int> normalRarityWeights = <Rarity, int>{
    Rarity.common: 55,
    Rarity.rare: 35,
    Rarity.epic: 8,
    Rarity.legendary: 2,
  };

  /// Bosses favour the top of the table.
  static const Map<Rarity, int> bossRarityWeights = <Rarity, int>{
    Rarity.common: 10,
    Rarity.rare: 35,
    Rarity.epic: 40,
    Rarity.legendary: 15,
  };

  static const List<EquipmentItem> all = <EquipmentItem>[
    // --- Weapons ---------------------------------------------------------
    EquipmentItem(
      id: starterWeaponId,
      name: 'سيف الحديد',
      description: 'سيف متوازن — ضربة قوسية أمامك',
      slot: EquipmentSlot.weapon,
      rarity: Rarity.common,
      weaponClass: WeaponClass.sword,
      minStage: 0,
    ),
    EquipmentItem(
      id: 'flame_staff',
      name: 'عصا اللهب',
      description: '+8% ضرر · تطلق كرات نار بعيدة المدى',
      slot: EquipmentSlot.weapon,
      rarity: Rarity.rare,
      weaponClass: WeaponClass.staff,
      mods: StatMods(damagePct: 0.08),
    ),
    EquipmentItem(
      id: 'royal_spear',
      name: 'رمح الحرس',
      description: '+8% مدى · +4% فرصة حرجة · طعنة طويلة تدفع الأعداء',
      slot: EquipmentSlot.weapon,
      rarity: Rarity.rare,
      weaponClass: WeaponClass.spear,
      mods: StatMods(rangePct: 0.08, critChance: 0.04),
    ),
    EquipmentItem(
      id: 'twin_daggers',
      name: 'الخناجر التوأم',
      description: '+8% سرعة هجوم · +4% حركة · ضربات سريعة قصيرة',
      slot: EquipmentSlot.weapon,
      rarity: Rarity.rare,
      weaponClass: WeaponClass.daggers,
      mods: StatMods(attackSpeedPct: 0.08, moveSpeedPct: 0.04),
    ),
    EquipmentItem(
      id: 'hunter_bow',
      name: 'قوس الصياد',
      description: '+8% فرصة حرجة · +5% مدى · سهم يخترق هدفين',
      slot: EquipmentSlot.weapon,
      rarity: Rarity.epic,
      weaponClass: WeaponClass.bow,
      mods: StatMods(critChance: 0.08, rangePct: 0.05),
      minStage: 2,
    ),
    EquipmentItem(
      id: 'dawn_greatsword',
      name: 'سيف الفجر العظيم',
      description: '+18% ضرر · +15% ضرر حرج · ضربة قوسية ثقيلة',
      slot: EquipmentSlot.weapon,
      rarity: Rarity.legendary,
      weaponClass: WeaponClass.sword,
      mods: StatMods(damagePct: 0.18, critDamage: 0.15),
      minStage: 4,
    ),
    EquipmentItem(
      id: 'storm_staff',
      name: 'عصا العاصفة',
      description: '+12% ضرر · +15% سرعة هجوم · قذائف سحرية سريعة',
      slot: EquipmentSlot.weapon,
      rarity: Rarity.legendary,
      weaponClass: WeaponClass.staff,
      mods: StatMods(damagePct: 0.12, attackSpeedPct: 0.15),
      minStage: 4,
    ),

    // --- Armor -----------------------------------------------------------
    EquipmentItem(
      id: starterArmorId,
      name: 'عباءة المسافر',
      description: '+4% سرعة حركة',
      slot: EquipmentSlot.armor,
      rarity: Rarity.common,
      mods: StatMods(moveSpeedPct: 0.04),
      minStage: 0,
    ),
    EquipmentItem(
      id: 'leather_vest',
      name: 'درع جلدي',
      description: '+20 حد أقصى للصحة',
      slot: EquipmentSlot.armor,
      rarity: Rarity.common,
      mods: StatMods(maxHpFlat: 20),
    ),
    EquipmentItem(
      id: 'knight_plate',
      name: 'درع الفارس',
      description: '+45 حد أقصى للصحة',
      slot: EquipmentSlot.armor,
      rarity: Rarity.rare,
      mods: StatMods(maxHpFlat: 45),
      minStage: 2,
    ),
    EquipmentItem(
      id: 'mage_robe',
      name: 'رداء الساحر',
      description: '+20 صحة · +8% سرعة هجوم',
      slot: EquipmentSlot.armor,
      rarity: Rarity.rare,
      mods: StatMods(maxHpFlat: 20, attackSpeedPct: 0.08),
      minStage: 2,
    ),
    EquipmentItem(
      id: 'dragon_scale',
      name: 'حراشف التنين',
      description: '+70 صحة · +8% ضرر',
      slot: EquipmentSlot.armor,
      rarity: Rarity.epic,
      mods: StatMods(maxHpFlat: 70, damagePct: 0.08),
      minStage: 3,
    ),
    EquipmentItem(
      id: 'titan_armor',
      name: 'درع العملاق',
      description: '+120 صحة · تجديد 1 صحة/ث',
      slot: EquipmentSlot.armor,
      rarity: Rarity.legendary,
      mods: StatMods(maxHpFlat: 120, regenPerSecond: 1.0),
      minStage: 4,
    ),

    // --- Charms ----------------------------------------------------------
    EquipmentItem(
      id: starterCharmId,
      name: 'تعويذة الحظ',
      description: '+10% ضرر حرج',
      slot: EquipmentSlot.charm,
      rarity: Rarity.common,
      mods: StatMods(critDamage: 0.10),
      minStage: 0,
    ),
    EquipmentItem(
      id: 'swift_feather',
      name: 'ريشة الريح',
      description: '+8% سرعة حركة',
      slot: EquipmentSlot.charm,
      rarity: Rarity.rare,
      mods: StatMods(moveSpeedPct: 0.08),
    ),
    EquipmentItem(
      id: 'hawk_charm',
      name: 'تعويذة الصقر',
      description: '+7% فرصة حرجة · +6% مدى',
      slot: EquipmentSlot.charm,
      rarity: Rarity.rare,
      mods: StatMods(critChance: 0.07, rangePct: 0.06),
      minStage: 2,
    ),
    EquipmentItem(
      id: 'vampire_fang',
      name: 'ناب مصاص الدماء',
      description: '+5% امتصاص حياة · +5% ضرر',
      slot: EquipmentSlot.charm,
      rarity: Rarity.epic,
      mods: StatMods(lifestealPct: 0.05, damagePct: 0.05),
      minStage: 3,
    ),
    EquipmentItem(
      id: 'storm_amulet',
      name: 'تميمة العاصفة',
      description: '+12% سرعة هجوم · +5% فرصة حرجة',
      slot: EquipmentSlot.charm,
      rarity: Rarity.epic,
      mods: StatMods(attackSpeedPct: 0.12, critChance: 0.05),
      minStage: 3,
    ),
    EquipmentItem(
      id: 'phoenix_heart',
      name: 'قلب العنقاء',
      description: '+40 صحة · تجديد 1.5 صحة/ث · +8% ضرر',
      slot: EquipmentSlot.charm,
      rarity: Rarity.legendary,
      mods: StatMods(maxHpFlat: 40, regenPerSecond: 1.5, damagePct: 0.08),
      minStage: 5,
    ),
  ];

  static EquipmentItem byId(String id) =>
      all.firstWhere((item) => item.id == id, orElse: () => all.first);

  static EquipmentItem? tryById(String id) {
    for (final item in all) {
      if (item.id == id) return item;
    }
    return null;
  }

  static List<EquipmentItem> forSlot(EquipmentSlot slot) =>
      all.where((item) => item.slot == slot).toList(growable: false);

  /// Picks a random item the player does not own yet.
  ///
  /// When [stage] is supplied only items whose [EquipmentItem.minStage] is at
  /// or below it can drop, which spreads the collection across stages. Boss
  /// drops favour higher rarities; normal drops are mostly common/rare.
  static EquipmentItem? rollDrop(
    math.Random random,
    EquipmentLoadout loadout, {
    bool boss = false,
    int? stage,
    Map<Rarity, int>? weights,
  }) {
    final pool = all
        .where((item) => !loadout.owns(item.id))
        .where((item) => stage == null || item.minStage <= stage)
        .toList();
    if (pool.isEmpty) return null;

    final table = weights ?? (boss ? bossRarityWeights : normalRarityWeights);

    var total = 0;
    for (final item in pool) {
      total += table[item.rarity] ?? 1;
    }
    if (total <= 0) return pool[random.nextInt(pool.length)];

    var roll = random.nextInt(total);
    for (final item in pool) {
      roll -= table[item.rarity] ?? 1;
      if (roll < 0) return item;
    }
    return pool.last;
  }
}

/// The player's permanent equipment collection and loadout.
///
/// Saved with SharedPreferences through [SaveManager]; never cleared by
/// [RunState.reset] because it is meta progression, not run progress.
class EquipmentLoadout {
  EquipmentLoadout({
    Set<String>? owned,
    Map<EquipmentSlot, String>? equipped,
  }) : owned = <String>{...EquipmentCatalog.starterIds, ...?owned},
       equipped = <EquipmentSlot, String>{...EquipmentCatalog.defaultEquipped} {
    if (equipped != null) {
      for (final entry in equipped.entries) {
        final item = EquipmentCatalog.tryById(entry.value);
        if (item != null &&
            item.slot == entry.key &&
            this.owned.contains(item.id)) {
          this.equipped[entry.key] = item.id;
        }
      }
    }
  }

  factory EquipmentLoadout.starter() => EquipmentLoadout();

  final Set<String> owned;
  final Map<EquipmentSlot, String> equipped;

  EquipmentItem? itemIn(EquipmentSlot slot) {
    final id = equipped[slot];
    if (id == null) return null;
    return EquipmentCatalog.tryById(id);
  }

  EquipmentItem get weapon =>
      itemIn(EquipmentSlot.weapon) ?? EquipmentCatalog.byId(EquipmentCatalog.starterWeaponId);

  EquipmentItem get armor =>
      itemIn(EquipmentSlot.armor) ?? EquipmentCatalog.byId(EquipmentCatalog.starterArmorId);

  EquipmentItem get charm =>
      itemIn(EquipmentSlot.charm) ?? EquipmentCatalog.byId(EquipmentCatalog.starterCharmId);

  WeaponClass get weaponClass => weapon.weaponClass ?? WeaponClass.sword;

  bool owns(String id) => owned.contains(id);

  bool isEquipped(String id) => equipped.values.contains(id);

  List<EquipmentItem> ownedFor(EquipmentSlot slot) => EquipmentCatalog.forSlot(slot)
      .where((item) => owned.contains(item.id))
      .toList(growable: false);

  /// Adds an item to the collection. Returns true only the first time.
  bool grant(String id) {
    if (EquipmentCatalog.tryById(id) == null) return false;
    return owned.add(id);
  }

  /// Equips an owned item into its slot. Returns false for locked items.
  bool equip(String id) {
    final item = EquipmentCatalog.tryById(id);
    if (item == null || !owned.contains(id)) return false;
    equipped[item.slot] = item.id;
    return true;
  }

  /// Sum of all three equipped items' modifiers.
  StatMods get mods => equipped.values.fold<StatMods>(StatMods.zero, (sum, id) {
    final item = EquipmentCatalog.tryById(id);
    return item == null ? sum : sum + item.mods;
  });

  Map<String, List<String>> toJson() => <String, List<String>>{
    for (final entry in equipped.entries) entry.key.name: <String>[entry.value],
  };

  Map<String, String> equippedIds() => <String, String>{
    for (final entry in equipped.entries) entry.key.name: entry.value,
  };

  EquipmentLoadout copy() => EquipmentLoadout(
    owned: <String>{...owned},
    equipped: Map<EquipmentSlot, String>.of(equipped),
  );
}
