import 'package:flutter/material.dart';

/// Centralised design tokens for DwaBox.
///
/// The palette follows the "family medicine ledger" direction: warm paper
/// neutrals, deep pharmacy green ink and restrained semantic accents. Widgets
/// must read colours from here (or from [AppColors] in `app_theme.dart`)
/// instead of hard-coding literals, so a dark theme can be added later without
/// touching every screen.
class DwaColors {
  const DwaColors._();

  // Surfaces ---------------------------------------------------------------
  static const Color canvas = Color(0xFFF7F5F0);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF2EFE8);
  static const Color surfaceStrong = Color(0xFFEAE6DC);
  static const Color border = Color(0xFFE2DED4);
  static const Color borderStrong = Color(0xFFCFC9BD);

  // Ink --------------------------------------------------------------------
  static const Color ink = Color(0xFF17211E);
  static const Color inkMuted = Color(0xFF5C6862);
  static const Color inkFaint = Color(0xFF66726C);

  // Brand ------------------------------------------------------------------
  static const Color primary = Color(0xFF0B5D52);
  static const Color primaryPressed = Color(0xFF08493F);
  static const Color primarySoft = Color(0xFFE3EFEA);
  static const Color onPrimary = Color(0xFFFFFDF8);
  static const Color onPrimarySoft = Color(0xFF063B33);

  // Semantic ---------------------------------------------------------------
  static const Color success = Color(0xFF177245);
  static const Color successSoft = Color(0xFFE8F4EC);
  static const Color guard = Color(0xFF9A5B00);
  static const Color guardSoft = Color(0xFFFBF0DC);
  static const Color danger = Color(0xFFB42318);
  static const Color dangerSoft = Color(0xFFFDECEA);
  static const Color info = Color(0xFF1D5F8A);
  static const Color infoSoft = Color(0xFFE7F1F8);
}

/// Spacing scale (4 pt rhythm). Use [screen] for page gutters.
class DwaSpacing {
  const DwaSpacing._();

  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;

  static const double screen = 20;
}

/// Corner radii. Keep the set small and predictable.
class DwaRadius {
  const DwaRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double pill = 999;
}

/// Motion timings used by the shared components.
class DwaMotion {
  const DwaMotion._();

  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 300);
}
