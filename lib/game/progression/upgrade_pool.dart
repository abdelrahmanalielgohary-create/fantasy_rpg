import 'dart:math';

import 'upgrade.dart';

/// All cards in the game, with their draft weights per rarity.
///
/// Adding a card is a one-line change here — nothing else in the codebase
/// needs to know about it.
class UpgradePool {
  UpgradePool([Random? random]) : _random = random ?? Random();

  final Random _random;

  static const List<Upgrade> all = <Upgrade>[
    // --- Common ---------------------------------------------------------
    Upgrade(
      id: 'sharp_blade',
      title: 'حدّ النصل',
      description: '+12% ضرر',
      rarity: Rarity.common,
      tag: UpgradeTag.blade,
      maxStacks: 8,
      mods: StatMods(damagePct: 0.12),
    ),
    Upgrade(
      id: 'quick_hands',
      title: 'يد سريعة',
      description: '+12% سرعة هجوم',
      rarity: Rarity.common,
      tag: UpgradeTag.blade,
      maxStacks: 8,
      mods: StatMods(attackSpeedPct: 0.12),
    ),
    Upgrade(
      id: 'light_step',
      title: 'خطوة خفيفة',
      description: '+8% سرعة حركة',
      rarity: Rarity.common,
      tag: UpgradeTag.swift,
      maxStacks: 6,
      mods: StatMods(moveSpeedPct: 0.08),
    ),
    Upgrade(
      id: 'tough_skin',
      title: 'جلد سميك',
      description: '+20 حد أقصى للصحة',
      rarity: Rarity.common,
      tag: UpgradeTag.vitality,
      maxStacks: 10,
      mods: StatMods(maxHpFlat: 20),
    ),
    Upgrade(
      id: 'keen_eye',
      title: 'عين صقر',
      description: '+6% فرصة ضربة حاسمة',
      rarity: Rarity.common,
      tag: UpgradeTag.void_,
      maxStacks: 5,
      mods: StatMods(critChance: 0.06),
    ),
    Upgrade(
      id: 'bloodthirst',
      title: 'ظمأ',
      description: '+4% امتصاص حياة',
      rarity: Rarity.common,
      tag: UpgradeTag.vitality,
      maxStacks: 5,
      mods: StatMods(lifestealPct: 0.04),
    ),
    Upgrade(
      id: 'long_reach',
      title: 'مدى أطول',
      description: '+10% مدى الضربة',
      rarity: Rarity.common,
      tag: UpgradeTag.blade,
      maxStacks: 4,
      mods: StatMods(rangePct: 0.10),
    ),

    // --- Rare -----------------------------------------------------------
    Upgrade(
      id: 'fury',
      title: 'غضب',
      description: '+25% ضرر',
      rarity: Rarity.rare,
      tag: UpgradeTag.blade,
      maxStacks: 4,
      mods: StatMods(damagePct: 0.25),
    ),
    Upgrade(
      id: 'berserk',
      title: 'همجية',
      description: '+20% سرعة هجوم',
      rarity: Rarity.rare,
      tag: UpgradeTag.swift,
      maxStacks: 4,
      mods: StatMods(attackSpeedPct: 0.20),
    ),
    Upgrade(
      id: 'thick_hide',
      title: 'درع جلدي',
      description: '+35 حد أقصى للصحة',
      rarity: Rarity.rare,
      tag: UpgradeTag.vitality,
      maxStacks: 5,
      mods: StatMods(maxHpFlat: 35),
    ),
    Upgrade(
      id: 'ember_blade',
      title: 'نصل الجمر',
      description: '+18% ضرر و +4% امتصاص',
      rarity: Rarity.rare,
      tag: UpgradeTag.flame,
      maxStacks: 3,
      mods: StatMods(damagePct: 0.18, lifestealPct: 0.04),
    ),
    Upgrade(
      id: 'wind_runner',
      title: 'عدّاء الريح',
      description: '+16% سرعة حركة',
      rarity: Rarity.rare,
      tag: UpgradeTag.swift,
      maxStacks: 3,
      mods: StatMods(moveSpeedPct: 0.16),
    ),
    Upgrade(
      id: 'scholar',
      title: 'حكيم',
      description: '+25% نقاط خبرة',
      rarity: Rarity.rare,
      tag: UpgradeTag.void_,
      maxStacks: 3,
      mods: StatMods(xpGainPct: 0.25),
    ),

    // --- Epic -----------------------------------------------------------
    Upgrade(
      id: 'dusk_blade',
      title: 'نصل الشفق',
      description: '+35% ضرر و +8% فرصة حاسمة',
      rarity: Rarity.epic,
      tag: UpgradeTag.blade,
      maxStacks: 2,
      mods: StatMods(damagePct: 0.35, critChance: 0.08),
    ),
    Upgrade(
      id: 'iron_heart',
      title: 'قلب حديدي',
      description: '+60 صحة و تجديد 1/ث',
      rarity: Rarity.epic,
      tag: UpgradeTag.vitality,
      maxStacks: 2,
      mods: StatMods(maxHpFlat: 60, regenPerSecond: 1),
    ),
    Upgrade(
      id: 'blade_storm',
      title: 'عاصفة النصل',
      description: '+28% سرعة هجوم و +6% حركة',
      rarity: Rarity.epic,
      tag: UpgradeTag.swift,
      maxStacks: 2,
      mods: StatMods(attackSpeedPct: 0.28, moveSpeedPct: 0.06),
    ),
    Upgrade(
      id: 'void_pact',
      title: 'ميثاق الفراغ',
      description: '+45% ضرر و +10% امتصاص',
      rarity: Rarity.epic,
      tag: UpgradeTag.void_,
      maxStacks: 2,
      mods: StatMods(damagePct: 0.45, lifestealPct: 0.10),
    ),

    // --- Legendary ------------------------------------------------------
    Upgrade(
      id: 'dawnblade',
      title: 'سيف الفجر',
      description: '+60% ضرر و +25% مدى',
      rarity: Rarity.legendary,
      tag: UpgradeTag.flame,
      mods: StatMods(damagePct: 0.60, rangePct: 0.25),
    ),
    Upgrade(
      id: 'titan_shell',
      title: 'درع العملاق',
      description: '+120 صحة و تجديد 2/ث',
      rarity: Rarity.legendary,
      tag: UpgradeTag.vitality,
      mods: StatMods(maxHpFlat: 120, regenPerSecond: 2),
    ),
    Upgrade(
      id: 'death_glint',
      title: 'بريق الموت',
      description: '+15% فرصة حاسمة و +50% ضرر حاسم',
      rarity: Rarity.legendary,
      tag: UpgradeTag.void_,
      mods: StatMods(critChance: 0.15, critDamage: 0.50),
    ),
    Upgrade(
      id: 'storm_soul',
      title: 'روح العاصفة',
      description: '+35% سرعة هجوم و +18% حركة',
      rarity: Rarity.legendary,
      tag: UpgradeTag.swift,
      mods: StatMods(attackSpeedPct: 0.35, moveSpeedPct: 0.18),
    ),
    Upgrade(
      id: 'frost_crown',
      title: 'تاج الصقيع',
      description: '+40% ضرر و +30 صحة',
      rarity: Rarity.legendary,
      tag: UpgradeTag.frost,
      mods: StatMods(damagePct: 0.40, maxHpFlat: 30),
    ),
  ];

  /// Rarity weights by player level. Legendary never shows up in a normal
  /// draft — it is reserved for the milestone draft every 5 levels.
  static List<(Rarity, int)> weightsForLevel(int level) {
    if (level <= 3) {
      return const [(Rarity.common, 70), (Rarity.rare, 25), (Rarity.epic, 5)];
    }
    if (level <= 7) {
      return const [(Rarity.common, 48), (Rarity.rare, 34), (Rarity.epic, 18)];
    }
    return const [(Rarity.common, 30), (Rarity.rare, 36), (Rarity.epic, 34)];
  }

  /// Builds the next draft. `taken` maps card id -> stacks already owned.
  ///
  /// * normal draft: 6 cards, pick 2
  /// * milestone draft (every 5 levels): 3 legendary cards, pick 1
  DraftOffer roll({
    required int level,
    required Map<String, int> taken,
    required bool milestone,
  }) {
    if (milestone) {
      final pool = all
          .where((u) => u.rarity == Rarity.legendary)
          .where((u) => (taken[u.id] ?? 0) < u.maxStacks)
          .toList();
      // Every legendary already owned: fall through to a normal draft instead
      // of showing an empty card screen (which would soft-lock the run).
      if (pool.isNotEmpty) {
        pool.shuffle(_random);
        return DraftOffer(
          choices: pool.take(3).toList(growable: false),
          picksLeft: 1,
          legendary: true,
        );
      }
    }

    final choices = <Upgrade>[];
    final candidates = <Upgrade, int>{};
    final weights = weightsForLevel(level);

    for (final u in all) {
      if (u.rarity == Rarity.legendary) continue;
      if ((taken[u.id] ?? 0) >= u.maxStacks) continue;
      final weight = weights
          .firstWhere((w) => w.$1 == u.rarity, orElse: () => (u.rarity, 0))
          .$2;
      if (weight > 0) candidates[u] = weight;
    }

    while (choices.length < 6 && candidates.isNotEmpty) {
      final pick = _weightedPick(candidates);
      candidates.remove(pick);
      choices.add(pick);
    }

    if (choices.isEmpty) {
      // Every card maxed out — nothing to draft, keep the run going.
      return DraftOffer(choices: const [], picksLeft: 0);
    }

    return DraftOffer(choices: choices, picksLeft: min(2, choices.length));
  }

  Upgrade _weightedPick(Map<Upgrade, int> candidates) {
    final total = candidates.values.fold<int>(0, (a, b) => a + b);
    var roll = _random.nextInt(total);
    for (final entry in candidates.entries) {
      roll -= entry.value;
      if (roll < 0) return entry.key;
    }
    return candidates.keys.last;
  }
}
