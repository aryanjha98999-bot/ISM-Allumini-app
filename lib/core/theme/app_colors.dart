import 'package:flutter/material.dart';

class AppColors {
  // Primary Heritage & Authority
  static const deepNavy = Color(0xFF0B1F3A);
  static const royalNavy = Color(0xFF12305A);
  static const navySurface = Color(0xFF1A3D6E);

  // Centenary Gold & Highlights
  static const heritageGold = Color(0xFFC9A24B);
  static const softGold = Color(0xFFE8D5A3);
  static const goldMuted = Color(0xFFD4B36A);
  static const goldLight = Color(0xFFF9F5EA);

  // Background & Canvas
  static const ivory = Color(0xFFFAF7F0);
  static const cardWhite = Colors.white;
  static const charcoal = Color(0xFF1C1C1E);
  static const charcoalLight = Color(0xFF48484A);
  static const muted = Color(0xFF6E6E73);
  static const line = Color(0xFFE5E0D8);

  // Semantic
  static const success = Color(0xFF2E7D5B);
  static const warning = Color(0xFFC98A1B);
  static const error = Color(0xFFB3261E);
  static const info = Color(0xFF1E6091);

  // Aliases for compatibility
  static const navy = deepNavy;
  static const gold = heritageGold;
  static const canvas = ivory;
  static const ink = charcoal;
  static const slate = muted;

  static Color tint(Color c, [double opacity = 0.12]) =>
      c.withAlpha((opacity * 255).round());
}
