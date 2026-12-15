/// Abilities that actually change how the player fights, as opposed to the
/// flat stat numbers on common cards.
///
/// Each one is unlocked by a specific card in `upgrade_pool.dart`; the player
/// can stack some of them to make them stronger.
enum AbilityKind {
  /// The blade swings in a full circle instead of a forward arc.
  cleave,

  /// Hits bounce lightning to nearby enemies.
  chain,

  /// Hits set enemies on fire for damage over time.
  burn,

  /// Hits slow enemies down.
  chill,

  /// Touching the player hurts the attacker back.
  thorns,

  /// A star shard is fired at the closest enemy every few seconds.
  seeker,

  /// Blades circle the player and cut anything they touch.
  orbit,

  /// Every few hits releases a shockwave around the player.
  nova,

  /// Synergy: burning enemies spread fire when they die.
  inferno,

  /// Synergy: slowed enemies take extra damage.
  shatter,

  /// Synergy: lightning jumps further and the shard fires faster.
  storm,
}

extension AbilityKindLabel on AbilityKind {
  String get label => switch (this) {
    AbilityKind.cleave => 'دائرة',
    AbilityKind.chain => 'برق',
    AbilityKind.burn => 'حرق',
    AbilityKind.chill => 'تجميد',
    AbilityKind.thorns => 'أشواك',
    AbilityKind.seeker => 'شظايا',
    AbilityKind.orbit => 'نصال',
    AbilityKind.nova => 'موجة',
    AbilityKind.inferno => 'جحيم',
    AbilityKind.shatter => 'تحطيم',
    AbilityKind.storm => 'عاصفة',
  };
}
