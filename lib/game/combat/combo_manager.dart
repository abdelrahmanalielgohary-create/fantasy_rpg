import 'dart:math' as math;

/// Tracks the kill streak and turns it into a damage multiplier.
///
/// Arcade survivors live and die by feedback: the combo counter is what makes
/// a good wave feel good. Every kill refreshes a short window; letting the
/// window expire drops the chain back to zero.
///
/// Pure logic (no Flame, no widgets) so it can be unit tested directly.
class ComboManager {
  ComboManager({
    this.window = 2.6,
    this.maxCount = 30,
    this.perKillBonus = 0.015,
  });

  /// Seconds a chain stays alive after the last kill.
  final double window;

  /// Hard cap so a long wave cannot inflate damage forever.
  final int maxCount;

  /// Extra damage per kill (1.5% each, up to +45%).
  final double perKillBonus;

  int _count = 0;
  int _bestCount = 0;
  double _timer = 0;

  int get count => _count;

  /// Highest streak reached this run (feeds lifetime records/achievements).
  int get bestCount => _bestCount;
  bool get isActive => _count > 0;

  /// 1.0 at zero kills, up to `1 + maxCount * perKillBonus`.
  double get multiplier => 1 + _count * perKillBonus;

  /// 0..1, how much of the combo window is left. Drives the HUD ring.
  double get remaining => window <= 0 ? 0 : (_timer / window).clamp(0.0, 1.0);

  /// Visual tier: 0 = cold, 1 = warm, 2 = hot, 3 = blazing.
  int get tier {
    if (_count >= 25) return 3;
    if (_count >= 15) return 2;
    if (_count >= 6) return 1;
    return 0;
  }

  String get label => switch (tier) {
    0 => 'عادي',
    1 => 'متسلسل',
    2 => 'مشتعل',
    _ => 'جحيم',
  };

  void registerKill() {
    _count = math.min(maxCount, _count + 1);
    _bestCount = math.max(_bestCount, _count);
    _timer = window;
  }

  void tick(double dt) {
    if (_count == 0) return;
    _timer -= dt;
    if (_timer <= 0) {
      _count = 0;
      _timer = 0;
    }
  }

  void reset() {
    _count = 0;
    _bestCount = 0;
    _timer = 0;
  }

  /// Drops the live chain without erasing the run's best-streak record.
  void breakStreak() {
    _count = 0;
    _timer = 0;
  }
}
