import 'dart:ui';

/// Central color palette for placeholder art.
///
/// Everything is hand-picked so the prototype reads clearly even without
/// real sprites. When real tiles arrive in M1 these values become the
/// fallback / UI colors.
class Palette {
  Palette._();

  // World
  static const bg = Color(0xFF14131A);
  static const floorA = Color(0xFF2A2833);
  static const floorB = Color(0xFF252330);
  static const floorEdge = Color(0xFF1C1B24);
  static const wall = Color(0xFF4B4557);
  static const wallTop = Color(0xFF635C72);
  static const wallShadow = Color(0xFF2C2836);

  // Player placeholder
  static const cloak = Color(0xFF2F5D8C);
  static const cloakDark = Color(0xFF1E3C5C);
  static const skin = Color(0xFFE9C6A0);
  static const hair = Color(0xFF3A2A22);
  static const outline = Color(0xFF0E0D13);

  // UI
  static const accent = Color(0xFFE3B04B);
  static const text = Color(0xFFE8E4F0);
  static const textDim = Color(0xFF9A93AD);
}
