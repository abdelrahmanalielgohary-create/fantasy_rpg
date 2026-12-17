import 'dart:math' as math;

import 'package:flame/components.dart';

/// Active dodge with invulnerability frames.
///
/// The player taps `Shift` (or the dodge button) and gets a short, fast dash
/// plus ~0.34s of i-frames. It is the one "get out of jail" button in a game
/// where crowds can otherwise pin you against a wall.
///
/// Kept independent from the [Player] component so the tuning can be tested
/// and reused by pets/bosses later.
class DodgeEffect {
  DodgeEffect({
    this.cooldown = 1.15,
    this.duration = 0.16,
    this.invulnerability = 0.34,
    this.speed = 620,
  });

  /// Seconds between dodges. Mutable so talents/relics can shorten it between
  /// runs without rebuilding the effect.
  double cooldown;

  /// How long the dash itself lasts.
  final double duration;

  /// How long the player ignores damage after starting a dodge.
  final double invulnerability;

  /// Dash speed in world units per second.
  final double speed;

  double _cooldownLeft = 0;
  double _dashLeft = 0;
  double _invulnLeft = 0;
  Vector2 _direction = Vector2(0, 1);

  bool get isReady => _cooldownLeft <= 0;
  bool get isDashing => _dashLeft > 0;
  bool get isInvulnerable => _invulnLeft > 0;

  /// 0 when the dodge is ready, 1 right after using it.
  double get cooldownFraction =>
      cooldown <= 0 ? 0 : (_cooldownLeft / cooldown).clamp(0.0, 1.0);

  double get cooldownLeft => _cooldownLeft;
  Vector2 get direction => _direction.clone();

  /// Velocity to add this frame, or zero when not dashing.
  Vector2 get velocity => isDashing ? _direction * speed : Vector2.zero();

  /// Starts a dodge if possible. [direction] is normalised internally; a zero
  /// vector falls back to the last used direction.
  bool tryDodge(Vector2 direction) {
    if (!isReady) return false;
    if (direction.length2 > 0.0001) {
      _direction = direction.normalized();
    }
    _cooldownLeft = cooldown;
    _dashLeft = duration;
    _invulnLeft = invulnerability;
    return true;
  }

  void update(double dt) {
    if (_cooldownLeft > 0) _cooldownLeft = math.max(0, _cooldownLeft - dt);
    if (_dashLeft > 0) _dashLeft = math.max(0, _dashLeft - dt);
    if (_invulnLeft > 0) _invulnLeft = math.max(0, _invulnLeft - dt);
  }

  void reset() {
    _cooldownLeft = 0;
    _dashLeft = 0;
    _invulnLeft = 0;
    _direction = Vector2(0, 1);
  }
}
