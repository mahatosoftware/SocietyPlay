import 'package:flutter/material.dart';

/// Semantic color tokens and pastel surface tints for SocietyPlay's soft
/// Material 3 community-sports theme, supporting both light and dark modes.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.blue,
    required this.green,
    required this.orange,
    required this.purple,
    required this.pink,
    required this.teal,
    required this.bluePastel,
    required this.greenPastel,
    required this.orangePastel,
    required this.purplePastel,
    required this.pinkPastel,
    required this.tealPastel,
    required this.blueText,
    required this.greenText,
    required this.orangeText,
    required this.purpleText,
    required this.pinkText,
    required this.tealText,
    required this.cardShadow,
    required this.subtleBorder,
    required this.danger,
    required this.dangerPastel,
    required this.dangerText,
  });

  final Color blue;
  final Color green;
  final Color orange;
  final Color purple;
  final Color pink;
  final Color teal;

  final Color bluePastel;
  final Color greenPastel;
  final Color orangePastel;
  final Color purplePastel;
  final Color pinkPastel;
  final Color tealPastel;

  final Color blueText;
  final Color greenText;
  final Color orangeText;
  final Color purpleText;
  final Color pinkText;
  final Color tealText;

  final Color cardShadow;
  final Color subtleBorder;

  final Color danger;
  final Color dangerPastel;
  final Color dangerText;

  static const light = AppPalette(
    blue: AppTheme.primaryBlue,
    green: AppTheme.secondaryGreen,
    orange: AppTheme.accentOrange,
    purple: AppTheme.accentPurple,
    pink: AppTheme.accentPink,
    teal: AppTheme.accentTeal,
    bluePastel: Color(0xFFEAF1FE),
    greenPastel: Color(0xFFE9F7EE),
    orangePastel: Color(0xFFFFF4E3),
    purplePastel: Color(0xFFF2EEFA),
    pinkPastel: Color(0xFFFCEBF1),
    tealPastel: Color(0xFFE7F6F4),
    blueText: Color(0xFF1B5FD9),
    greenText: Color(0xFF1E7E38),
    orangeText: Color(0xFF9E5A00),
    purpleText: Color(0xFF5D3BA8),
    pinkText: Color(0xFFB8285D),
    tealText: Color(0xFF00756A),
    cardShadow: Color(0x121B3A6B),
    subtleBorder: Color(0xFFDCE5F3),
    danger: Color(0xFFE53935),
    dangerPastel: Color(0xFFFDECEC),
    dangerText: Color(0xFFC62828),
  );

  static const dark = AppPalette(
    blue: Color(0xFF6EA8FE),
    green: Color(0xFF57C978),
    orange: Color(0xFFFFCA7A),
    purple: Color(0xFFB39DDB),
    pink: Color(0xFFF48FB1),
    teal: Color(0xFF80CBC4),
    bluePastel: Color(0xFF1A2842),
    greenPastel: Color(0xFF182E22),
    orangePastel: Color(0xFF332615),
    purplePastel: Color(0xFF272038),
    pinkPastel: Color(0xFF361D28),
    tealPastel: Color(0xFF162E2C),
    blueText: Color(0xFF9AC2FF),
    greenText: Color(0xFF81DCA0),
    orangeText: Color(0xFFFFD699),
    purpleText: Color(0xFFD1C4E9),
    pinkText: Color(0xFFF8BBD0),
    tealText: Color(0xFFA7DFD9),
    cardShadow: Color(0x33000000),
    subtleBorder: Color(0xFF2B3648),
    danger: Color(0xFFEF5350),
    dangerPastel: Color(0xFF381C1E),
    dangerText: Color(0xFFFF8A80),
  );

  @override
  AppPalette copyWith({
    Color? blue,
    Color? green,
    Color? orange,
    Color? purple,
    Color? pink,
    Color? teal,
    Color? bluePastel,
    Color? greenPastel,
    Color? orangePastel,
    Color? purplePastel,
    Color? pinkPastel,
    Color? tealPastel,
    Color? blueText,
    Color? greenText,
    Color? orangeText,
    Color? purpleText,
    Color? pinkText,
    Color? tealText,
    Color? cardShadow,
    Color? subtleBorder,
    Color? danger,
    Color? dangerPastel,
    Color? dangerText,
  }) {
    return AppPalette(
      blue: blue ?? this.blue,
      green: green ?? this.green,
      orange: orange ?? this.orange,
      purple: purple ?? this.purple,
      pink: pink ?? this.pink,
      teal: teal ?? this.teal,
      bluePastel: bluePastel ?? this.bluePastel,
      greenPastel: greenPastel ?? this.greenPastel,
      orangePastel: orangePastel ?? this.orangePastel,
      purplePastel: purplePastel ?? this.purplePastel,
      pinkPastel: pinkPastel ?? this.pinkPastel,
      tealPastel: tealPastel ?? this.tealPastel,
      blueText: blueText ?? this.blueText,
      greenText: greenText ?? this.greenText,
      orangeText: orangeText ?? this.orangeText,
      purpleText: purpleText ?? this.purpleText,
      pinkText: pinkText ?? this.pinkText,
      tealText: tealText ?? this.tealText,
      cardShadow: cardShadow ?? this.cardShadow,
      subtleBorder: subtleBorder ?? this.subtleBorder,
      danger: danger ?? this.danger,
      dangerPastel: dangerPastel ?? this.dangerPastel,
      dangerText: dangerText ?? this.dangerText,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      blue: Color.lerp(blue, other.blue, t)!,
      green: Color.lerp(green, other.green, t)!,
      orange: Color.lerp(orange, other.orange, t)!,
      purple: Color.lerp(purple, other.purple, t)!,
      pink: Color.lerp(pink, other.pink, t)!,
      teal: Color.lerp(teal, other.teal, t)!,
      bluePastel: Color.lerp(bluePastel, other.bluePastel, t)!,
      greenPastel: Color.lerp(greenPastel, other.greenPastel, t)!,
      orangePastel: Color.lerp(orangePastel, other.orangePastel, t)!,
      purplePastel: Color.lerp(purplePastel, other.purplePastel, t)!,
      pinkPastel: Color.lerp(pinkPastel, other.pinkPastel, t)!,
      tealPastel: Color.lerp(tealPastel, other.tealPastel, t)!,
      blueText: Color.lerp(blueText, other.blueText, t)!,
      greenText: Color.lerp(greenText, other.greenText, t)!,
      orangeText: Color.lerp(orangeText, other.orangeText, t)!,
      purpleText: Color.lerp(purpleText, other.purpleText, t)!,
      pinkText: Color.lerp(pinkText, other.pinkText, t)!,
      tealText: Color.lerp(tealText, other.tealText, t)!,
      cardShadow: Color.lerp(cardShadow, other.cardShadow, t)!,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerPastel: Color.lerp(dangerPastel, other.dangerPastel, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
    );
  }
}

/// Resolved accent bundle (accent, pastel background, high-contrast foreground).
@immutable
class AccentTone {
  const AccentTone({
    required this.accent,
    required this.pastel,
    required this.foreground,
  });

  final Color accent;
  final Color pastel;
  final Color foreground;
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

class AppTheme {
  AppTheme._();

  static const Color primaryBlue = Color(0xFF4285F4);
  static const Color secondaryGreen = Color(0xFF34A853);
  static const Color accentOrange = Color(0xFFFFB74D);
  static const Color accentPurple = Color(0xFF9575CD);
  static const Color accentPink = Color(0xFFF06292);
  static const Color accentTeal = Color(0xFF4DB6AC);
  static const Color lightBackground = Color(0xFFF4F7FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color darkBackground = Color(0xFF0F141D);
  static const Color darkSurface = Color(0xFF18202C);

  static AccentTone toneForSport(BuildContext context, String sport) {
    final p = context.palette;
    final s = sport.toLowerCase();
    if (s.contains('cricket')) {
      return AccentTone(accent: p.green, pastel: p.greenPastel, foreground: p.greenText);
    }
    if (s.contains('football') || s.contains('soccer')) {
      return AccentTone(accent: p.blue, pastel: p.bluePastel, foreground: p.blueText);
    }
    if (s.contains('badminton') || s.contains('tennis')) {
      return AccentTone(accent: p.teal, pastel: p.tealPastel, foreground: p.tealText);
    }
    if (s.contains('basketball') || s.contains('volleyball')) {
      return AccentTone(accent: p.orange, pastel: p.orangePastel, foreground: p.orangeText);
    }
    if (s.contains('chess') || s.contains('table') || s.contains('indoor')) {
      return AccentTone(accent: p.purple, pastel: p.purplePastel, foreground: p.purpleText);
    }
    if (s.contains('running') || s.contains('fitness') || s.contains('cycling')) {
      return AccentTone(accent: p.pink, pastel: p.pinkPastel, foreground: p.pinkText);
    }
    return AccentTone(accent: p.blue, pastel: p.bluePastel, foreground: p.blueText);
  }

  static IconData iconForSport(String sport) {
    final s = sport.toLowerCase();
    if (s.contains('cricket')) return Icons.sports_cricket_rounded;
    if (s.contains('football') || s.contains('soccer')) return Icons.sports_soccer_rounded;
    if (s.contains('badminton') || s.contains('tennis')) return Icons.sports_tennis_rounded;
    if (s.contains('basketball')) return Icons.sports_basketball_rounded;
    if (s.contains('volleyball')) return Icons.sports_volleyball_rounded;
    if (s.contains('chess') || s.contains('indoor')) return Icons.extension_rounded;
    if (s.contains('running') || s.contains('fitness')) return Icons.directions_run_rounded;
    return Icons.sports_rounded;
  }

  static AccentTone toneForCategory(BuildContext context, String categoryId) {
    final p = context.palette;
    switch (categoryId) {
      case 'cricket':
        return AccentTone(accent: p.green, pastel: p.greenPastel, foreground: p.greenText);
      case 'football':
        return AccentTone(accent: p.blue, pastel: p.bluePastel, foreground: p.blueText);
      case 'badminton':
        return AccentTone(accent: p.teal, pastel: p.tealPastel, foreground: p.tealText);
      case 'basketball':
        return AccentTone(accent: p.orange, pastel: p.orangePastel, foreground: p.orangeText);
      case 'indoor_games':
        return AccentTone(accent: p.purple, pastel: p.purplePastel, foreground: p.purpleText);
      case 'fitness':
        return AccentTone(accent: p.pink, pastel: p.pinkPastel, foreground: p.pinkText);
      case 'jerseys':
        return AccentTone(accent: p.teal, pastel: p.tealPastel, foreground: p.tealText);
      default:
        return AccentTone(accent: p.orange, pastel: p.orangePastel, foreground: p.orangeText);
    }
  }

  static ThemeData light() {
    const palette = AppPalette.light;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: primaryBlue,
      secondary: secondaryGreen,
      tertiary: accentPurple,
      brightness: Brightness.light,
    );

    final scheme = baseScheme.copyWith(
      primary: primaryBlue,
      onPrimary: Colors.white,
      primaryContainer: palette.bluePastel,
      onPrimaryContainer: palette.blueText,
      secondary: secondaryGreen,
      onSecondary: Colors.white,
      secondaryContainer: palette.greenPastel,
      onSecondaryContainer: palette.greenText,
      tertiary: accentPurple,
      onTertiary: Colors.white,
      tertiaryContainer: palette.purplePastel,
      onTertiaryContainer: palette.purpleText,
      surface: lightSurface,
      surfaceContainerLowest: lightSurface,
      surfaceContainerLow: const Color(0xFFF8FAFF),
      surfaceContainer: const Color(0xFFEFF4FC),
      surfaceContainerHigh: const Color(0xFFE5EDF9),
      outlineVariant: palette.subtleBorder,
    );

    return _buildTheme(
      scheme: scheme,
      palette: palette,
      scaffoldBackground: lightBackground,
      isDark: false,
    );
  }

  static ThemeData dark() {
    const palette = AppPalette.dark;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: primaryBlue,
      secondary: secondaryGreen,
      tertiary: accentPurple,
      brightness: Brightness.dark,
    );

    final scheme = baseScheme.copyWith(
      primary: palette.blue,
      secondary: palette.green,
      tertiary: palette.purple,
      primaryContainer: palette.bluePastel,
      onPrimaryContainer: palette.blueText,
      secondaryContainer: palette.greenPastel,
      onSecondaryContainer: palette.greenText,
      tertiaryContainer: palette.purplePastel,
      onTertiaryContainer: palette.purpleText,
      surface: darkSurface,
      surfaceContainerLowest: const Color(0xFF131A24),
      surfaceContainerLow: const Color(0xFF18202C),
      surfaceContainer: const Color(0xFF1E2837),
      surfaceContainerHigh: const Color(0xFF253143),
      outlineVariant: palette.subtleBorder,
    );

    return _buildTheme(
      scheme: scheme,
      palette: palette,
      scaffoldBackground: darkBackground,
      isDark: true,
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required AppPalette palette,
    required Color scaffoldBackground,
    required bool isDark,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBackground,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: scaffoldBackground,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shadowColor: palette.cardShadow,
        indicatorColor: palette.bluePastel,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? palette.blue : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? palette.blueText : scheme.onSurfaceVariant,
          );
        }),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.subtleBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? scheme.surfaceContainerLow : scheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.subtleBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: palette.subtleBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          side: BorderSide(color: palette.subtleBorder, width: 1.3),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: isDark ? scheme.surfaceContainer : scheme.surface,
        selectedColor: palette.bluePastel,
        side: BorderSide(color: palette.subtleBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: TextStyle(
          color: palette.blueText,
          fontWeight: FontWeight.w600,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return palette.bluePastel;
            }
            return isDark ? scheme.surfaceContainerLow : scheme.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return palette.blueText;
            }
            return scheme.onSurfaceVariant;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: palette.subtleBorder)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(
        color: palette.subtleBorder,
        thickness: 1,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
