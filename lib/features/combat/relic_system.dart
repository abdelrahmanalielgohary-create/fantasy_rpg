import 'dart:math' as math;

import '../../game/progression/upgrade.dart';

/// A passive modifier picked up during a run (boss drops).
///
/// Relics are deliberately simpler than cards: they are not drafted, they are
/// *earned*, and they last for the whole run. Each one is a small promise the
/// player can build around.
class Relic {
  const Relic({
    required this.id,
    required this.name,
    required this.description,
    required this.mods,
    this.dodgeCooldownMul = 1,
    this.colorValue = 0xFFE3B04B,
  });

  final String id;
  final String name;
  final String description;
  final StatMods mods;

  /// Multiplies the dodge cooldown (below 1 = faster dodges).
  final double dodgeCooldownMul;

  /// ARGB colour used by the HUD chip.
  final int colorValue;
}

/// Every relic that can drop, in the order they are rolled.
const List<Relic> allRelics = <Relic>[
  Relic(
    id: 'ember_heart',
    name: 'قلب الجمر',
    description: '+12% ضرر · +8% سرعة هجوم',
    mods: StatMods(damagePct: 0.12, attackSpeedPct: 0.08),
    colorValue: 0xFFFF7A33,
  ),
  Relic(
    id: 'stone_skin',
    name: 'جلد الحجر',
    description: '+40 صحة · +1.5 صحة/ث',
    mods: StatMods(maxHpFlat: 40, regenPerSecond: 1.5),
    colorValue: 0xFF9BD8FF,
  ),
  Relic(
    id: 'wind_feather',
    name: 'ريشة الريح',
    description: '+10% سرعة حركة · دودج أسرع بـ25%',
    mods: StatMods(moveSpeedPct: 0.10),
    dodgeCooldownMul: 0.75,
    colorValue: 0xFF8AE9A0,
  ),
  Relic(
    id: 'hawk_eye',
    name: 'عين الصقر',
    description: '+12% مدى · +8% فرصة ضربة حرجة',
    mods: StatMods(rangePct: 0.12, critChance: 0.08),
    colorValue: 0xFFFFD84D,
  ),
  Relic(
    id: 'blood_vial',
    name: 'قارورة الدم',
    description: '6% من الضرر يرجع صحة',
    mods: StatMods(lifestealPct: 0.06),
    colorValue: 0xFFE3534B,
  ),
  Relic(
    id: 'storm_seal',
    name: 'ختم العاصفة',
    description: '+15% ضرر حرج · +5% سرعة حركة',
    mods: StatMods(critDamage: 0.15, moveSpeedPct: 0.05),
    colorValue: 0xFFC9A0FF,
  ),
  Relic(
    id: 'sun_coin',
    name: 'عملة الشمس',
    description: '+50 صحة · +10% ضرر',
    mods: StatMods(maxHpFlat: 50, damagePct: 0.10),
    colorValue: 0xFFFFC107,
  ),
  Relic(
    id: 'void_shard',
    name: 'شظية الفراغ',
    description: '+20% ضرر · -15 صحة قصوى',
    mods: StatMods(damagePct: 0.20, maxHpFlat: -15),
    colorValue: 0xFFB388FF,
  ),
];

/// Owns the relics of the current run and aggregates their modifiers.
class RelicSystem {
  final List<Relic> _owned = <Relic>[];

  List<Relic> get owned => List<Relic>.unmodifiable(_owned);
  int get count => _owned.length;
  bool get isEmpty => _owned.isEmpty;

  bool has(String id) => _owned.any((r) => r.id == id);

  /// Sum of every owned relic's stat modifiers.
  StatMods get mods => _owned.fold(StatMods.zero, (sum, r) => sum + r.mods);

  /// Multiplier applied to the dodge cooldown (never below 0.4).
  double get dodgeCooldownMul {
    final mul = _owned.fold<double>(1, (m, r) => m * r.dodgeCooldownMul);
    return math.max(0.4, mul);
  }

  /// Relics not owned yet.
  List<Relic> get available =>
      allRelics.where((r) => !has(r.id)).toList(growable: false);

  /// Grants a random relic that the player does not own yet.
  ///
  /// Returns `null` when every relic has been collected, so callers can fall
  /// back to a heal instead of soft-locking the reward.
  Relic? grantRandom(math.Random random) {
    final pool = available;
    if (pool.isEmpty) return null;
    final relic = pool[random.nextInt(pool.length)];
    _owned.add(relic);
    return relic;
  }

  void add(Relic relic) {
    if (!has(relic.id)) _owned.add(relic);
  }

  void clear() => _owned.clear();
}
