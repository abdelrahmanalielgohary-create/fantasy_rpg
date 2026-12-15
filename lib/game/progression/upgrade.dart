import 'package:flutter/foundation.dart';

import 'abilities.dart';

/// Rarity drives how often a card appears in a draft and how loud it is on
/// screen.
enum Rarity { common, rare, epic, legendary }

/// Build "tags". Cards sharing a tag will later unlock synergy cards; keeping
/// the tag on every card from day one means we never have to retrofit it.
enum UpgradeTag { blade, flame, frost, swift, vitality, void_ }

/// Additive stat modifiers contributed by a card.
///
/// Everything is additive so stacking 40 cards can never overflow into
/// nonsense, and the final numbers stay readable while tuning.
class StatMods {
  final double damagePct;
  final double attackSpeedPct;
  final double moveSpeedPct;
  final double maxHpFlat;
  final double critChance;
  final double critDamage;
  final double lifestealPct;
  final double rangePct;
  final double regenPerSecond;
  final double xpGainPct;

  const StatMods({
    this.damagePct = 0,
    this.attackSpeedPct = 0,
    this.moveSpeedPct = 0,
    this.maxHpFlat = 0,
    this.critChance = 0,
    this.critDamage = 0,
    this.lifestealPct = 0,
    this.rangePct = 0,
    this.regenPerSecond = 0,
    this.xpGainPct = 0,
  });

  static const zero = StatMods();

  StatMods operator +(StatMods other) => StatMods(
    damagePct: damagePct + other.damagePct,
    attackSpeedPct: attackSpeedPct + other.attackSpeedPct,
    moveSpeedPct: moveSpeedPct + other.moveSpeedPct,
    maxHpFlat: maxHpFlat + other.maxHpFlat,
    critChance: critChance + other.critChance,
    critDamage: critDamage + other.critDamage,
    lifestealPct: lifestealPct + other.lifestealPct,
    rangePct: rangePct + other.rangePct,
    regenPerSecond: regenPerSecond + other.regenPerSecond,
    xpGainPct: xpGainPct + other.xpGainPct,
  );
}

/// One card the player can draft.
class Upgrade {
  final String id;
  final String title;
  final String description;
  final Rarity rarity;
  final UpgradeTag tag;
  final int maxStacks;
  final StatMods mods;

  /// Unlocked gameplay ability, if this card grants one.
  final AbilityKind? ability;

  /// Synergy gate: the card is only offered once the player owns at least one
  /// card carrying *every* one of these tags.
  final List<UpgradeTag> requiresTags;

  const Upgrade({
    required this.id,
    required this.title,
    required this.description,
    required this.rarity,
    required this.tag,
    this.maxStacks = 1,
    this.mods = StatMods.zero,
    this.ability,
    this.requiresTags = const <UpgradeTag>[],
  });

  bool get isAbility => ability != null;
  bool get isSynergy => requiresTags.isNotEmpty;
}

/// A single draft shown to the player: [picksLeft] cards to choose.
class DraftOffer {
  DraftOffer({
    required List<Upgrade> choices,
    required this.picksLeft,
    this.legendary = false,
    this.epicChest = false,
  }) : choices = List<Upgrade>.of(choices);

  final List<Upgrade> choices;
  int picksLeft;
  final bool legendary;
  final bool epicChest;
}

@immutable
class UpgradeCount {
  const UpgradeCount(this.upgrade, this.stacks);
  final Upgrade upgrade;
  final int stacks;
}

/// Rarity display data kept next to the model so UI and logic cannot drift.
extension RarityX on Rarity {
  String get label => switch (this) {
    Rarity.common => 'عادي',
    Rarity.rare => 'نادر',
    Rarity.epic => 'ملحمي',
    Rarity.legendary => 'أسطوري',
  };
}
