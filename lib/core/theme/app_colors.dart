import 'package:material_ui/material_ui.dart';

/// Brand colors sampled from the approved logo (gold on deep navy).
///
/// Navy fill of the rounded square: #0C234F (most common solid pixel 12,35,79).
/// Gold of the price tag: #F7BF2C (most common solid pixel 247,191,44).
abstract final class AppColors {
  /// Deep navy — logo fill, app bar, hero, nav, dark cards, text on light.
  static const navy = Color(0xFF0C234F);

  /// Gold — logo tag and viewfinder, accents, strokes, chips, primary buttons.
  static const gold = Color(0xFFF7BF2C);

  /// Cool light body so navy text and gold strokes stay high-contrast.
  static const paper = Color(0xFFF3F5FA);

  static const ink = navy;
  static const muted = Color(0xFF5A6B88);
  static const mutedOnNavy = Color(0xFFC5CBD8);
  static const white = Color(0xFFFFFFFF);
  static const danger = Color(0xFFE85D5D);

  /// Thick outline used on every card/button (gold).
  static const outlineWidth = 3.0;
}
