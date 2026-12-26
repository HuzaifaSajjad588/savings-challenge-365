import 'package:material_ui/material_ui.dart';

/// Custom color tokens for our warm, calm, minimal theme.
/// Access anywhere via `Theme.of(context).extension<AppColors>()!`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.secondarySurface,
    required this.accent,
    required this.mainText,
    required this.mutedText,
    required this.border,
  });

  final Color background;
  final Color surface;
  final Color secondarySurface;
  final Color accent;
  final Color mainText;
  final Color mutedText;
  final Color border;

  static const light = AppColors(
    background: Color(0xFFFAF9F5),
    surface: Color(0xFFFFFFFF),
    secondarySurface: Color(0xFFF0EEE6),
    accent: Color(0xFFD97757),
    mainText: Color(0xFF141413),
    mutedText: Color(0xFF6B6A63),
    border: Color(0xFFE8E6DC),
  );

  static const dark = AppColors(
    background: Color(0xFF262624),
    surface: Color(0xFF30302E),
    secondarySurface: Color(0xFF1F1E1D),
    accent: Color(0xFFD97757),
    mainText: Color(0xFFFAF9F5),
    mutedText: Color(0xFFB0AEA5),
    border: Color(0xFF3D3D3A),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? secondarySurface,
    Color? accent,
    Color? mainText,
    Color? mutedText,
    Color? border,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      secondarySurface: secondarySurface ?? this.secondarySurface,
      accent: accent ?? this.accent,
      mainText: mainText ?? this.mainText,
      mutedText: mutedText ?? this.mutedText,
      border: border ?? this.border,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      secondarySurface:
          Color.lerp(secondarySurface, other.secondarySurface, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      mainText: Color.lerp(mainText, other.mainText, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

/// Convenience getter on BuildContext so widgets stay clean and readable.
extension AppColorsContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}

/// Central theme configuration for Light and Dark modes.
/// Uses bundled SourceSerif4 for headings/big numbers and Inter for body text.
class AppTheme {
  AppTheme._();

  static const String serifFont = 'SourceSerif4';
  static const String sansFont = 'Inter';

  static ThemeData light() => _buildTheme(Brightness.light, AppColors.light);

  static ThemeData dark() => _buildTheme(Brightness.dark, AppColors.dark);

  /// Large serif style used for the main total saved figure on Home.
  static TextStyle heroNumberStyle(BuildContext context) {
    final colors = context.appColors;
    return TextStyle(
      fontFamily: serifFont,
      fontSize: 40,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.8,
      height: 1.1,
      color: colors.mainText,
    );
  }

  static ThemeData _buildTheme(Brightness brightness, AppColors colors) {
    final isDark = brightness == Brightness.dark;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.accent,
      onPrimary: Colors.white,
      secondary: colors.accent,
      onSecondary: Colors.white,
      surface: colors.surface,
      onSurface: colors.mainText,
      surfaceContainerHighest: colors.secondarySurface,
      onSurfaceVariant: colors.mutedText,
      outline: colors.border,
      outlineVariant: colors.border,
      error: isDark ? const Color(0xFFE57373) : const Color(0xFFB3261E),
      onError: Colors.white,
    );

    final textTheme = TextTheme(
      displaySmall: TextStyle(
        fontFamily: serifFont,
        fontSize: 32,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
        color: colors.mainText,
      ),
      headlineMedium: TextStyle(
        fontFamily: serifFont,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: colors.mainText,
      ),
      headlineSmall: TextStyle(
        fontFamily: serifFont,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: colors.mainText,
      ),
      titleLarge: TextStyle(
        fontFamily: serifFont,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: colors.mainText,
      ),
      titleMedium: TextStyle(
        fontFamily: sansFont,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colors.mainText,
      ),
      titleSmall: TextStyle(
        fontFamily: sansFont,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colors.mainText,
      ),
      bodyLarge: TextStyle(
        fontFamily: sansFont,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: colors.mainText,
      ),
      bodyMedium: TextStyle(
        fontFamily: sansFont,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: colors.mainText,
      ),
      bodySmall: TextStyle(
        fontFamily: sansFont,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: colors.mutedText,
      ),
      labelLarge: TextStyle(
        fontFamily: sansFont,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colors.mainText,
      ),
      labelMedium: TextStyle(
        fontFamily: sansFont,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: colors.mutedText,
      ),
      labelSmall: TextStyle(
        fontFamily: sansFont,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: colors.mutedText,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      fontFamily: sansFont,
      textTheme: textTheme,
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.mainText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: serifFont,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: colors.mainText,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.secondarySurface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.accent, width: 1.5),
        ),
        hintStyle: TextStyle(
          fontFamily: sansFont,
          fontSize: 14,
          color: colors.mutedText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: sansFont,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.mainText,
          backgroundColor: colors.surface,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: BorderSide(color: colors.border, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: sansFont,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.secondarySurface,
        selectedColor: colors.accent.withValues(alpha: 0.16),
        side: BorderSide(color: colors.border, width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        labelStyle: TextStyle(
          fontFamily: sansFont,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: colors.mainText,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surface,
        elevation: 0,
        height: 68,
        indicatorColor: colors.accent.withValues(alpha: 0.15),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? colors.accent : colors.mutedText,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: sansFont,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? colors.accent : colors.mutedText,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? colors.surface : colors.mainText,
        contentTextStyle: TextStyle(
          fontFamily: sansFont,
          fontSize: 14,
          color: isDark ? colors.mainText : colors.background,
        ),
        actionTextColor: colors.accent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.border, width: 1),
        ),
      ),
    );
  }
}
