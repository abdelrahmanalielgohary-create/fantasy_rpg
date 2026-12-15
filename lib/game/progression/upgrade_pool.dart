import 'dart:math';

import 'abilities.dart';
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
      id: 'ember_edge',
      title: 'لهب الجمر',
      description: '+10% ضرر · الضربات تشعل الوحوش',
      rarity: Rarity.rare,
      tag: UpgradeTag.flame,
      ability: AbilityKind.burn,
      maxStacks: 2,
      mods: StatMods(damagePct: 0.10),
    ),
    Upgrade(
      id: 'frost_touch',
      title: 'لمسة الصقيع',
      description: 'الضربات تبطّئ الوحوش 45%',
      rarity: Rarity.rare,
      tag: UpgradeTag.frost,
      ability: AbilityKind.chill,
      maxStacks: 1,
      mods: StatMods(maxHpFlat: 15),
    ),
    Upgrade(
      id: 'thorn_mail',
      title: 'درع الأشواك',
      description: 'أي وحش يلمسك بياخد ضرر · +20 صحة',
      rarity: Rarity.rare,
      tag: UpgradeTag.vitality,
      ability: AbilityKind.thorns,
      maxStacks: 2,
      mods: StatMods(maxHpFlat: 20),
    ),
    Upgrade(
      id: 'chain_lightning',
      title: 'برق متسلسل',
      description: 'الضربة تنط لعدو تاني بـ60% ضرر',
      rarity: Rarity.rare,
      tag: UpgradeTag.void_,
      ability: AbilityKind.chain,
      maxStacks: 2,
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
      id: 'whirl_blade',
      title: 'دائرة النصل',
      description: '+15% ضرر · الضربة بتحطم حواليك 360°',
      rarity: Rarity.epic,
      tag: UpgradeTag.blade,
      ability: AbilityKind.cleave,
      maxStacks: 1,
      mods: StatMods(damagePct: 0.15),
    ),
    Upgrade(
      id: 'star_shard',
      title: 'شظية نجمية',
      description: 'بتطلق شظية بتتبع الوحوش كل ثانية',
      rarity: Rarity.epic,
      tag: UpgradeTag.void_,
      ability: AbilityKind.seeker,
      maxStacks: 1,
    ),
    Upgrade(
      id: 'orbiting_blades',
      title: 'نصال دائرية',
      description: 'نصل بيلف حواليك ويقطع أي حد يقرب',
      rarity: Rarity.epic,
      tag: UpgradeTag.blade,
      ability: AbilityKind.orbit,
      maxStacks: 2,
    ),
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
    Upgrade(
      id: 'vampiric_edge',
      title: 'نصل مصاص الدماء',
      description: '+20% ضرر و +7% امتصاص حياة',
      rarity: Rarity.epic,
      tag: UpgradeTag.vitality,
      maxStacks: 2,
      mods: StatMods(damagePct: 0.20, lifestealPct: 0.07),
    ),
    Upgrade(
      id: 'lightning_heart',
      title: 'قلب البرق',
      description: '+22% سرعة هجوم و +8% حاسمة',
      rarity: Rarity.epic,
      tag: UpgradeTag.swift,
      maxStacks: 2,
      mods: StatMods(attackSpeedPct: 0.22, critChance: 0.08),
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
    Upgrade(
      id: 'nova_core',
      title: 'نواة الانفجار',
      description: '+30% ضرر · كل 5 ضربات تطلق موجة تدمير',
      rarity: Rarity.legendary,
      tag: UpgradeTag.flame,
      ability: AbilityKind.nova,
      mods: StatMods(damagePct: 0.30),
    ),

    // --- Synergies (only offered once both tags are owned) --------------
    Upgrade(
      id: 'synergy_inferno',
      title: 'جحيم',
      description: 'الوحش المشتعل ينشر النار على اللي حواليه لما يموت',
      rarity: Rarity.epic,
      tag: UpgradeTag.flame,
      ability: AbilityKind.inferno,
      requiresTags: [UpgradeTag.flame, UpgradeTag.blade],
    ),
    Upgrade(
      id: 'synergy_shatter',
      title: 'تحطيم',
      description: 'الوحوش المتجمدة بتاخد +30% ضرر',
      rarity: Rarity.epic,
      tag: UpgradeTag.frost,
      ability: AbilityKind.shatter,
      requiresTags: [UpgradeTag.frost, UpgradeTag.swift],
    ),
    Upgrade(
      id: 'synergy_storm',
      title: 'عاصفة',
      description: 'البرق يقفز 3 مرات والشظايا تنطلق أسرع',
      rarity: Rarity.epic,
      tag: UpgradeTag.void_,
      ability: AbilityKind.storm,
      requiresTags: [UpgradeTag.void_, UpgradeTag.swift],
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

  /// Tags the player already owns at least one card of.
  static Set<UpgradeTag> ownedTags(Map<String, int> taken) {
    final tags = <UpgradeTag>{};
    for (final upgrade in all) {
      if ((taken[upgrade.id] ?? 0) > 0) tags.add(upgrade.tag);
    }
    return tags;
  }

  /// Builds the next draft. `taken` maps card id -> stacks already owned.
  ///
  /// * normal draft: 6 cards, pick 2 (at least 2 of them change gameplay)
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

    final owned = ownedTags(taken);
    final candidates = <Upgrade, int>{};
    final weights = weightsForLevel(level);

    for (final u in all) {
      if (u.rarity == Rarity.legendary) continue;
      if ((taken[u.id] ?? 0) >= u.maxStacks) continue;
      if (!u.requiresTags.every(owned.contains)) continue;
      final weight = weights
          .firstWhere((w) => w.$1 == u.rarity, orElse: () => (u.rarity, 0))
          .$2;
      if (weight > 0) candidates[u] = weight;
    }

    final choices = <Upgrade>[];

    // Ability cards are what make a run feel different, so reserve slots for
    // them instead of leaving it to the rarity dice.
    final special = <Upgrade, int>{
      for (final entry in candidates.entries)
        if (entry.key.isAbility || entry.key.isSynergy) entry.key: entry.value,
    };
    while (choices.length < 2 && special.isNotEmpty) {
      final pick = _weightedPick(special);
      special.remove(pick);
      candidates.remove(pick);
      choices.add(pick);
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

    choices.shuffle(_random);
    return DraftOffer(choices: choices, picksLeft: min(2, choices.length));
  }

  /// Treasure chest draft: 3 Epic skill/upgrade cards, pick 1.
  /// Prioritizes ability/synergy Epic cards when available and falls back to
  /// Rare cards if every Epic card has already been maxed out.
  DraftOffer rollEpicChest({required Map<String, int> taken}) {
    final owned = ownedTags(taken);
    final epics = all
        .where((u) => u.rarity == Rarity.epic)
        .where((u) => (taken[u.id] ?? 0) < u.maxStacks)
        .where((u) => u.requiresTags.every(owned.contains))
        .toList();

    final abilityEpics = epics.where((u) => u.isAbility || u.isSynergy).toList()
      ..shuffle(_random);
    final statEpics = epics.where((u) => !u.isAbility && !u.isSynergy).toList()
      ..shuffle(_random);

    final choices = <Upgrade>[...abilityEpics.take(3)];
    for (final card in statEpics) {
      if (choices.length >= 3) break;
      choices.add(card);
    }

    if (choices.isEmpty) {
      final rares =
          all
              .where((u) => u.rarity == Rarity.rare)
              .where((u) => (taken[u.id] ?? 0) < u.maxStacks)
              .toList()
            ..shuffle(_random);
      choices.addAll(rares.take(3));
    }

    if (choices.isEmpty) {
      return DraftOffer(choices: const [], picksLeft: 0, epicChest: true);
    }

    choices.shuffle(_random);
    return DraftOffer(choices: choices, picksLeft: 1, epicChest: true);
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
