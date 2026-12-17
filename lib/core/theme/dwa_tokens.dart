import 'package:flutter/material.dart';

/// Centralised design tokens for DwaBox.
///
/// The palette follows the "Carnet clair — journal pharmaceutique" direction:
/// warm printed-paper neutrals, deep pine ink, a vermilion editorial accent
/// and restrained clinical tones. Widgets must read colours from here (or
/// from [AppColors] in `app_theme.dart`) instead of hard-coding literals, so a
/// dark theme can be added later without touching every screen.
class DwaColors {
  const DwaColors._();

  // Surfaces ---------------------------------------------------------------
  static const Color canvas = Color(0xFFF5F0E6);
  static const Color surface = Color(0xFFFFFCF6);
  static const Color surfaceMuted = Color(0xFFEFE9DD);
  static const Color surfaceStrong = Color(0xFFE5DDCE);
  static const Color border = Color(0xFFDDD3C3);
  static const Color borderStrong = Color(0xFFC8BBA7);

  // Ink --------------------------------------------------------------------
  static const Color ink = Color(0xFF17231F);
  static const Color inkMuted = Color(0xFF53605A);
  static const Color inkFaint = Color(0xFF69736E);

  // Brand ------------------------------------------------------------------
  static const Color primary = Color(0xFF0B574D);
  static const Color primaryPressed = Color(0xFF07443C);
  static const Color primarySoft = Color(0xFFE2ECE5);
  static const Color onPrimary = Color(0xFFFFFCF5);
  static const Color onPrimarySoft = Color(0xFF063A32);

  // Editorial & clinical accents ------------------------------------------
  /// Vermilion ink used for folio numbers, stamps and plate labels.
  static const Color editorial = Color(0xFFA84932);
  static const Color editorialSoft = Color(0xFFF6E5DC);

  /// Calm sage-clinical ink for line work, blister cavities and gentle
  /// positive details.
  static const Color clinical = Color(0xFF687955);
  static const Color clinicalSoft = Color(0xFFE9EDDF);
  static const Color clinicalInk = Color(0xFF4A5A3C);

  /// Warm apricot used for small highlights on deep pine surfaces.
  static const Color apricot = Color(0xFFE8B690);

  // Semantic ---------------------------------------------------------------
  static const Color success = Color(0xFF177245);
  static const Color successSoft = Color(0xFFE8F4EC);
  static const Color guard = Color(0xFF945800);
  static const Color guardSoft = Color(0xFFFBF0DC);
  static const Color danger = Color(0xFFB42318);
  static const Color dangerSoft = Color(0xFFFDECEA);
  static const Color info = Color(0xFF1D5F8A);
  static const Color infoSoft = Color(0xFFE7F1F8);
}

/// Type families bundled with the app. Fraunces carries editorial headlines
/// and card titles; Instrument Sans keeps interface copy and data crisp.
class DwaFonts {
  const DwaFonts._();

  static const String display = 'Fraunces';
  static const String body = 'Instrument Sans';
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
  static const Curve curve = Curves.easeOutCubic;

  /// Respects the platform's reduced-motion / accessible-navigation settings.
  /// When motion is reduced every duration collapses to zero.
  static Duration resolve(BuildContext context, Duration duration) {
    final media = MediaQuery.maybeOf(context);
    if (media == null) return duration;
    if (media.disableAnimations || media.accessibleNavigation) {
      return Duration.zero;
    }
    return duration;
  }
}
