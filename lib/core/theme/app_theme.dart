import 'package:flutter/material.dart';

import 'dwa_tokens.dart';

/// Centralised Material 3 theme for DwaBox.
///
/// The palette keeps a calm medical/pharmacy identity: deep pine green as the
/// primary action colour, warm paper surfaces and restrained semantic accents
/// for stock, expiry and on-call states.
class AppTheme {
  const AppTheme._();

  static const Color seed = DwaColors.primary;

  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ).copyWith(
          primary: DwaColors.primary,
          onPrimary: DwaColors.onPrimary,
          primaryContainer: DwaColors.primarySoft,
          onPrimaryContainer: DwaColors.onPrimarySoft,
          secondary: DwaColors.info,
          onSecondary: Colors.white,
          secondaryContainer: DwaColors.infoSoft,
          onSecondaryContainer: const Color(0xFF0E3A52),
          tertiary: DwaColors.guard,
          onTertiary: Colors.white,
          tertiaryContainer: DwaColors.guardSoft,
          onTertiaryContainer: const Color(0xFF522E00),
          surface: DwaColors.canvas,
          onSurface: DwaColors.ink,
          surfaceContainerLowest: DwaColors.surface,
          surfaceContainerLow: DwaColors.canvas,
          surfaceContainer: DwaColors.surfaceMuted,
          surfaceContainerHigh: DwaColors.surfaceMuted,
          surfaceContainerHighest: DwaColors.surfaceStrong,
          onSurfaceVariant: DwaColors.inkMuted,
          outline: DwaColors.inkFaint,
          outlineVariant: DwaColors.border,
          error: DwaColors.danger,
          onError: Colors.white,
          errorContainer: DwaColors.dangerSoft,
          onErrorContainer: const Color(0xFF7A1B12),
          shadow: DwaColors.ink,
        );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: DwaColors.canvas,
      fontFamily: DwaFonts.body,
      visualDensity: VisualDensity.standard,
    );

    final textTheme = _textTheme(base.textTheme, scheme);

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: DwaColors.canvas,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: DwaSpacing.lg,
        shape: const Border(bottom: BorderSide(color: DwaColors.border)),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontFamily: DwaFonts.display,
          fontSize: 21,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.15,
        ),
      ),
      cardTheme: CardThemeData(
        color: DwaColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DwaRadius.lg),
          side: const BorderSide(color: DwaColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DwaColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DwaSpacing.md,
          vertical: 15,
        ),
        prefixIconColor: DwaColors.inkMuted,
        suffixIconColor: DwaColors.inkMuted,
        labelStyle: textTheme.bodyMedium?.copyWith(color: DwaColors.inkMuted),
        hintStyle: textTheme.bodyMedium?.copyWith(color: DwaColors.inkFaint),
        helperStyle: textTheme.bodySmall?.copyWith(color: DwaColors.inkMuted),
        errorStyle: textTheme.bodySmall?.copyWith(color: DwaColors.danger),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
          borderSide: const BorderSide(color: DwaColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
          borderSide: const BorderSide(color: DwaColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
          borderSide: const BorderSide(color: DwaColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
          borderSide: const BorderSide(color: DwaColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
          borderSide: const BorderSide(color: DwaColors.danger, width: 1.5),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: DwaColors.surface,
        selectedColor: DwaColors.primarySoft,
        checkmarkColor: DwaColors.onPrimarySoft,
        side: const BorderSide(color: DwaColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
        ),
        labelStyle: textTheme.labelLarge?.copyWith(color: DwaColors.ink),
        secondaryLabelStyle: textTheme.labelLarge?.copyWith(
          color: DwaColors.onPrimarySoft,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: DwaSpacing.lg),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DwaRadius.md),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: DwaSpacing.lg),
          foregroundColor: DwaColors.primary,
          side: const BorderSide(color: DwaColors.borderStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DwaRadius.md),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 44),
          foregroundColor: DwaColors.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DwaRadius.sm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? DwaColors.primarySoft
                : DwaColors.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? DwaColors.onPrimarySoft
                : DwaColors.inkMuted,
          ),
          side: const WidgetStatePropertyAll(
            BorderSide(color: DwaColors.border),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DwaRadius.md),
            ),
          ),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: DwaColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 74,
        indicatorColor: DwaColors.primarySoft,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
          side: BorderSide(color: DwaColors.primary.withValues(alpha: 0.16)),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => textTheme.labelMedium?.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? DwaColors.primary
                : DwaColors.inkMuted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? DwaColors.primary
                : DwaColors.inkMuted,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: DwaColors.primary,
        foregroundColor: DwaColors.onPrimary,
        elevation: 1,
        focusElevation: 1,
        hoverElevation: 1,
        extendedTextStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DwaRadius.lg),
          side: BorderSide(color: DwaColors.onPrimary.withValues(alpha: 0.12)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: DwaColors.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: DwaColors.onPrimary,
        ),
        actionTextColor: const Color(0xFF9FE0D1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: DwaColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DwaRadius.xl),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: DwaColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: DwaColors.surface,
        dragHandleColor: DwaColors.borderStrong,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(DwaRadius.xl),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: DwaColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DwaRadius.lg),
          side: const BorderSide(color: DwaColors.border),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      dividerTheme: const DividerThemeData(
        color: DwaColors.border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: DwaSpacing.md,
          vertical: 6,
        ),
        iconColor: DwaColors.inkMuted,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DwaRadius.md),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: DwaColors.primary,
        linearTrackColor: DwaColors.surfaceMuted,
        linearMinHeight: 6,
      ),
    );
  }

  static TextTheme _textTheme(TextTheme base, ColorScheme scheme) {
    final themed = base.apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );
    return themed.copyWith(
      displaySmall: themed.displaySmall?.copyWith(
        fontFamily: DwaFonts.display,
        fontSize: 34,
        height: 1.12,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
      ),
      headlineMedium: themed.headlineMedium?.copyWith(
        fontFamily: DwaFonts.display,
        fontSize: 28,
        height: 1.18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.35,
      ),
      headlineSmall: themed.headlineSmall?.copyWith(
        fontFamily: DwaFonts.display,
        fontSize: 24,
        height: 1.22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
      ),
      titleLarge: themed.titleLarge?.copyWith(
        fontFamily: DwaFonts.display,
        fontSize: 21,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
      ),
      titleMedium: themed.titleMedium?.copyWith(
        fontFamily: DwaFonts.display,
        fontSize: 18,
        height: 1.28,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      titleSmall: themed.titleSmall?.copyWith(
        fontSize: 14.5,
        height: 1.35,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.05,
      ),
      bodyLarge: themed.bodyLarge?.copyWith(fontSize: 16, height: 1.5),
      bodyMedium: themed.bodyMedium?.copyWith(fontSize: 14, height: 1.48),
      bodySmall: themed.bodySmall?.copyWith(fontSize: 12.5, height: 1.42),
      labelLarge: themed.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.05,
      ),
      labelMedium: themed.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
      ),
      labelSmall: themed.labelSmall?.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.55,
      ),
    );
  }
}

/// Semantic colours shared by badges, charts and status pills.
///
/// Kept as the stable public names used across the codebase; values now come
/// from [DwaColors] so there is a single source of truth.
class AppColors {
  const AppColors._();

  static const Color success = DwaColors.success;
  static const Color successSurface = DwaColors.successSoft;
  static const Color warning = DwaColors.guard;
  static const Color warningSurface = DwaColors.guardSoft;
  static const Color danger = DwaColors.danger;
  static const Color dangerSurface = DwaColors.dangerSoft;
  static const Color neutral = DwaColors.inkMuted;
  static const Color neutralSurface = DwaColors.surfaceMuted;
  static const Color info = DwaColors.info;
  static const Color infoSurface = DwaColors.infoSoft;
}

/// Small rounded label used for expiry, stock and role states.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
    this.icon,
  });

  final String label;
  final Color foreground;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(DwaRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: foreground),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
