import 'package:flutter/material.dart';

/// Brand colours. Screens should read colours from the active
/// [ColorScheme] so light and dark mode both work; these constants are for
/// fixed brand surfaces such as the riding maneuver card and SOS.
abstract final class CommRideColors {
  static const Color commBlack = Color(0xFF161616);
  static const Color roadWhite = Color(0xFFF7F6F3);
  static const Color signalOrange = Color(0xFFFF6A1A);
  static const Color roadGrey = Color(0xFF767676);
  static const Color textSecondary = Color(0xFF5E5B55);
  static const Color surfaceMuted = Color(0xFFEFECE6);
  static const Color disabled = Color(0xFF8A867F);
  static const Color criticalRed = Color(0xFFB42318);
  static const Color liveGreen = Color(0xFF2E7D32);
}

abstract final class CommRideSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

abstract final class CommRideRadii {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
}

abstract final class CommRideTargets {
  static const double minimum = 56;
  static const double activeRide = 64;
  static const double sos = 72;
}

abstract final class CommRideDurations {
  static const Duration sosHold = Duration(seconds: 3);
}

/// "Bersih & lembut": calm neutral surfaces, generous spacing, large soft
/// corners, and Signal Orange reserved for the one main action per screen.
/// Signal Orange keeps a dark foreground for accessible contrast.
abstract final class CommRideTheme {
  static ThemeData light() {
    return _build(
      const ColorScheme(
        brightness: Brightness.light,
        primary: CommRideColors.signalOrange,
        onPrimary: CommRideColors.commBlack,
        primaryContainer: Color(0xFFFFE6D6),
        onPrimaryContainer: Color(0xFF5A2205),
        secondary: Color(0xFF3D3A35),
        onSecondary: Colors.white,
        secondaryContainer: Color(0xFFECE8E1),
        onSecondaryContainer: Color(0xFF1C1B1A),
        tertiary: CommRideColors.liveGreen,
        onTertiary: Colors.white,
        tertiaryContainer: Color(0xFFDDF0DE),
        onTertiaryContainer: Color(0xFF0F3D12),
        error: CommRideColors.criticalRed,
        onError: Colors.white,
        errorContainer: Color(0xFFFDE3E0),
        onErrorContainer: Color(0xFF5C0E07),
        surface: Colors.white,
        onSurface: Color(0xFF1C1B1A),
        onSurfaceVariant: CommRideColors.textSecondary,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: Color(0xFFFBFAF8),
        surfaceContainer: Color(0xFFF7F6F3),
        surfaceContainerHigh: Color(0xFFF1EFEA),
        surfaceContainerHighest: CommRideColors.surfaceMuted,
        outline: Color(0xFFB9B4AB),
        outlineVariant: Color(0xFFE7E3DC),
        shadow: Colors.black,
        inverseSurface: Color(0xFF2B2A28),
        onInverseSurface: Color(0xFFF4F2EE),
        inversePrimary: Color(0xFFFFB68F),
      ),
      background: CommRideColors.roadWhite,
    );
  }

  static ThemeData dark() {
    return _build(
      const ColorScheme(
        brightness: Brightness.dark,
        primary: Color(0xFFFF7A33),
        onPrimary: CommRideColors.commBlack,
        primaryContainer: Color(0xFF4D2A16),
        onPrimaryContainer: Color(0xFFFFDBC8),
        secondary: Color(0xFFD9D4CC),
        onSecondary: Color(0xFF1C1B1A),
        secondaryContainer: Color(0xFF34322F),
        onSecondaryContainer: Color(0xFFEDE9E2),
        tertiary: Color(0xFF7FCB83),
        onTertiary: Color(0xFF0F2E11),
        tertiaryContainer: Color(0xFF1E3B20),
        onTertiaryContainer: Color(0xFFCDEFCF),
        error: Color(0xFFFF8A80),
        onError: Color(0xFF3A0703),
        errorContainer: Color(0xFF5C1610),
        onErrorContainer: Color(0xFFFFDAD5),
        surface: Color(0xFF1C1C1B),
        onSurface: Color(0xFFF2F0EC),
        onSurfaceVariant: Color(0xFFB8B3AB),
        surfaceContainerLowest: Color(0xFF111111),
        surfaceContainerLow: Color(0xFF191918),
        surfaceContainer: Color(0xFF1F1F1E),
        surfaceContainerHigh: Color(0xFF282826),
        surfaceContainerHighest: Color(0xFF32312F),
        outline: Color(0xFF6E6A63),
        outlineVariant: Color(0xFF3A3936),
        shadow: Colors.black,
        inverseSurface: Color(0xFFF2F0EC),
        onInverseSurface: Color(0xFF1C1B1A),
        inversePrimary: Color(0xFFB04A0E),
      ),
      background: const Color(0xFF131313),
    );
  }

  static ThemeData _build(ColorScheme colors, {required Color background}) {
    const RoundedRectangleBorder controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(CommRideRadii.md)),
    );
    final OutlineInputBorder softBorder = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(CommRideRadii.md)),
      borderSide: BorderSide(color: colors.outlineVariant),
    );

    final TextTheme text = TextTheme(
      headlineSmall: TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleLarge: TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(color: colors.onSurface, height: 1.45),
      bodyMedium: TextStyle(color: colors.onSurfaceVariant, height: 1.45),
      bodySmall: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
      labelLarge: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      labelMedium: TextStyle(
        color: colors.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: background,
      disabledColor: CommRideColors.disabled,
      dividerColor: colors.outlineVariant,
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        elevation: 0,
        titleTextStyle: text.titleLarge?.copyWith(fontSize: 20),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 72,
        indicatorColor: colors.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData?>(
          (Set<WidgetState> states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.onPrimaryContainer
                : colors.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>((
          Set<WidgetState> states,
        ) {
          final bool selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? colors.onSurface : colors.onSurfaceVariant,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 12,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(CommRideRadii.lg),
          ),
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.onSurfaceVariant,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(CommRideRadii.lg)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.secondaryContainer,
        labelStyle: TextStyle(
          color: colors.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, CommRideTargets.minimum),
          padding: const EdgeInsets.symmetric(
            horizontal: CommRideSpacing.lg,
            vertical: CommRideSpacing.sm,
          ),
          shape: controlShape,
          disabledBackgroundColor: colors.surfaceContainerHighest,
          disabledForegroundColor: CommRideColors.disabled,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, CommRideTargets.minimum),
          padding: const EdgeInsets.symmetric(
            horizontal: CommRideSpacing.lg,
            vertical: CommRideSpacing.sm,
          ),
          shape: controlShape,
          side: BorderSide(color: colors.outline),
          foregroundColor: colors.onSurface,
          disabledForegroundColor: CommRideColors.disabled,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: CommRideSpacing.sm,
            vertical: CommRideSpacing.xs,
          ),
          shape: controlShape,
          foregroundColor: colors.onSurface,
          disabledForegroundColor: CommRideColors.disabled,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 2,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(CommRideRadii.md)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerHigh,
        border: softBorder,
        enabledBorder: softBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(CommRideRadii.md),
          ),
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
        disabledBorder: softBorder,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(CommRideRadii.lg)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(CommRideRadii.lg),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.inverseSurface,
        contentTextStyle: TextStyle(color: colors.onInverseSurface),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(CommRideRadii.md)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.surfaceContainerHighest,
      ),
    );
  }
}
