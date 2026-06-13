import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Couleurs principales de l'application ITHA - Pastels avec gradients et relief
class AppColors {
  // === PALETTES PASTELS ORIGINALES ===
  
  // Pilier Accomplissement - Bleus pastels
  static const Color accomplissement = Color(0xFF8FB9E0); // Pastel blue principal
  static const Color accomplissementLight = Color(0xFFBFD9F2); // Très clair
  static const Color accomplissementDark = Color(0xFF6A94C4); // Plus foncé
  
  // Pilier Vitalité - Verts pastels
  static const Color vitalite = Color(0xFF9FD7B4); // Pastel green principal
  static const Color vitaliteLight = Color(0xFFCDEBD7); // Très clair
  static const Color vitaliteDark = Color(0xFF7EB392); // Plus foncé
  
  // Pilier Exploration - Jaunes/Oranges chaleureux
  static const Color exploration = Color(0xFFF3D48C); // Pastel jaune principal
  static const Color explorationLight = Color(0xFFF8E3B6); // Très clair
  static const Color explorationDark = Color(0xFFD9AF5C); // Plus foncé
  
  // Dark backgrounds pour contrast
  static const Color darkBg = Color(0xFF1A1A1A);
  static const Color darkBgSecondary = Color(0xFF2A2A2A);
  static const Color darkBgTertiary = Color(0xFF353535);
  
  // Couleur Accent principale (doré/jaune)
  static const Color accent = Color(0xFFF3D48C);
  static const Color accentSecondary = Color(0xFF8FB9E0);
  
  // Couleurs de fond
  static const Color backgroundLight = Color(0xFFFAF8F3); // Ivoire
  static const Color backgroundDark = Color(0xFF1A1A1A);
  
  // Couleurs de carte
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF2A2A2A);
  
  // Couleurs de texte
  static const Color textPrimaryLight = Color(0xFF1A1A1A);
  static const Color textPrimaryDark = Color(0xFFFAF8F3);
  static const Color textSecondaryLight = Color(0xFF6B7280);
  static const Color textSecondaryDark = Color(0xFF9CA3AF);
  
  // Colors de succès/alerte
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  
  // === GRADIENTS PASTELS ===
  static const LinearGradient gradientAccomplissement = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accomplissementLight, accomplissement],
  );
  
  static const LinearGradient gradientVitalite = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [vitaliteLight, vitalite],
  );
  
  static const LinearGradient gradientExploration = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [explorationLight, exploration],
  );
  
  static const LinearGradient gradientMulti = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accomplissement, vitalite, exploration, accent],
    stops: [0.0, 0.33, 0.66, 1.0],
  );
}

TextTheme _buildTextTheme(TextTheme base) {
  final isApple = defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  final bodyFontFamily = isApple ? 'SF Pro Text' : 'Roboto';
  final bodyFallback = isApple ? <String>['SF Pro Display', 'Roboto'] : <String>['Roboto'];

  TextStyle? withBodyFont(TextStyle? style) {
    if (style == null) return null;
    return style.copyWith(
      fontFamily: bodyFontFamily,
      fontFamilyFallback: bodyFallback,
    );
  }

  TextStyle? withHeadingFont(TextStyle? style) {
    if (style == null) return null;
    return GoogleFonts.plusJakartaSans(textStyle: style);
  }

  return base.copyWith(
    displayLarge: withHeadingFont(base.displayLarge),
    displayMedium: withHeadingFont(base.displayMedium),
    displaySmall: withHeadingFont(base.displaySmall),
    headlineMedium: withHeadingFont(base.headlineMedium),
    titleLarge: withHeadingFont(base.titleLarge),
    titleMedium: withHeadingFont(base.titleMedium),
    bodyLarge: withBodyFont(base.bodyLarge),
    bodyMedium: withBodyFont(base.bodyMedium),
    bodySmall: withBodyFont(base.bodySmall),
  );
}

/// Thème clair
ThemeData lightTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.light,
  colorScheme: ColorScheme.light(
    primary: AppColors.accent,
    secondary: AppColors.vitalite,
    surface: AppColors.backgroundLight,
    onSurface: AppColors.textPrimaryLight,
    error: Colors.red.shade600,
  ),
  scaffoldBackgroundColor: AppColors.backgroundLight,
  
  // AppBar
  appBarTheme: const AppBarTheme(
    backgroundColor: AppColors.backgroundLight,
    foregroundColor: AppColors.textPrimaryLight,
    elevation: 0,
    centerTitle: true,
  ),
  
  // Card
  cardTheme: CardThemeData(
    color: AppColors.cardLight,
    elevation: 8,
    shadowColor: AppColors.darkBg.withValues(alpha: 0.2),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: Colors.grey.shade100, width: 1),
    ),
  ),
  
  // Text
  textTheme: _buildTextTheme(
    const TextTheme(
      displayLarge: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimaryLight,
      ),
      displayMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimaryLight,
      ),
      displaySmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimaryLight,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimaryLight,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimaryLight,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: AppColors.textPrimaryLight,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        color: AppColors.textPrimaryLight,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        color: AppColors.textPrimaryLight,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        color: AppColors.textSecondaryLight,
      ),
    ),
  ),
  
  // Input
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.grey.shade100,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  ),
  
  // Elevated Button
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.accent,
      foregroundColor: Colors.white,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  ),
  
  // Bottom Navigation
  bottomNavigationBarTheme: const BottomNavigationBarThemeData(
    backgroundColor: AppColors.cardLight,
    selectedItemColor: AppColors.accent,
    unselectedItemColor: AppColors.textSecondaryLight,
    type: BottomNavigationBarType.fixed,
    elevation: 8,
  ),
);

/// Thème sombre - Design moderne avec gradients et vibrant colors
ThemeData darkTheme = ThemeData(
  useMaterial3: true,
  brightness: Brightness.dark,
  colorScheme: ColorScheme.dark(
    primary: AppColors.accent,
    secondary: AppColors.accentSecondary,
    surface: AppColors.darkBgSecondary,
    onSurface: AppColors.textPrimaryDark,
    error: AppColors.error,
  ),
  scaffoldBackgroundColor: AppColors.darkBg,
  
  // AppBar - Minimal et élégant
  appBarTheme: const AppBarTheme(
    backgroundColor: AppColors.darkBg,
    foregroundColor: AppColors.textPrimaryDark,
    elevation: 0,
    centerTitle: true,
    scrolledUnderElevation: 0,
  ),
  
  // Card - Dark avec relief 3D
  cardTheme: CardThemeData(
    color: AppColors.darkBgTertiary,
    elevation: 16,
    shadowColor: Colors.black.withValues(alpha: 0.45),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(
        color: AppColors.accomplissement.withValues(alpha: 0.1),
        width: 1.5,
      ),
    ),
  ),
  
  // Text - Optimisé pour dark mode
  textTheme: _buildTextTheme(
    const TextTheme(
      displayLarge: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimaryDark,
        letterSpacing: -0.5,
      ),
      displayMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimaryDark,
        letterSpacing: -0.5,
      ),
      displaySmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimaryDark,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimaryDark,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimaryDark,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimaryDark,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        color: AppColors.textPrimaryDark,
        height: 1.5,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        color: AppColors.textSecondaryDark,
        height: 1.5,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        color: AppColors.textSecondaryDark,
      ),
    ),
  ),
  
  // Input - Modern avec fond sombre
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: AppColors.darkBgSecondary,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: AppColors.accentSecondary.withValues(alpha: 0.2),
        width: 1,
      ),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: AppColors.accentSecondary.withValues(alpha: 0.2),
        width: 1,
      ),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: AppColors.accent,
        width: 2,
      ),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    hintStyle: TextStyle(
      color: AppColors.textSecondaryDark,
      fontSize: 14,
    ),
  ),
  
  // Elevated Button - Dark avec relief
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.accent,
      foregroundColor: Colors.white,
      elevation: 12,
      shadowColor: AppColors.accent.withValues(alpha: 0.5),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      textStyle: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    ),
  ),
  
  // Text Button
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: AppColors.accent,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  ),
  
  // Outlined Button
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.accent,
      side: const BorderSide(color: AppColors.accent, width: 1.5),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    ),
  ),
  
  // Bottom Navigation - Sleek design avec relief
  bottomNavigationBarTheme: BottomNavigationBarThemeData(
    backgroundColor: AppColors.darkBgSecondary,
    selectedItemColor: AppColors.accent,
    unselectedItemColor: AppColors.textSecondaryDark,
    type: BottomNavigationBarType.fixed,
    elevation: 24,
    enableFeedback: true,
    showUnselectedLabels: false,
    selectedLabelStyle: const TextStyle(
      fontWeight: FontWeight.w600,
      fontSize: 12,
    ),
    unselectedLabelStyle: const TextStyle(
      fontWeight: FontWeight.w500,
      fontSize: 10,
    ),
  ),
  
  // FAB - avec relief et ombre
  floatingActionButtonTheme: FloatingActionButtonThemeData(
    backgroundColor: AppColors.accent,
    foregroundColor: Colors.white,
    elevation: 16,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
    ),
  ),
  
  // Sliders & Progress
  sliderTheme: SliderThemeData(
    activeTrackColor: AppColors.accent,
    inactiveTrackColor: AppColors.darkBgTertiary,
    thumbColor: AppColors.accent,
    overlayColor: AppColors.accent.withValues(alpha: 0.2),
    trackHeight: 6,
    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
    valueIndicatorShape: const PaddleSliderValueIndicatorShape(),
  ),
  
  // Checkbox - avec relief
  checkboxTheme: CheckboxThemeData(
    fillColor: MaterialStateProperty.resolveWith<Color?>(
      (Set<MaterialState> states) {
        if (states.contains(MaterialState.selected)) {
          return AppColors.accent;
        }
        return AppColors.darkBgTertiary;
      },
    ),
    side: MaterialStateBorderSide.resolveWith(
      (states) => BorderSide(
        color: states.contains(MaterialState.selected) 
          ? AppColors.accent 
          : AppColors.accentSecondary.withValues(alpha: 0.3),
        width: 2,
      ),
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
  ),
  
  // Radio - avec relief
  radioTheme: RadioThemeData(
    fillColor: MaterialStateProperty.resolveWith<Color?>(
      (Set<MaterialState> states) {
        if (states.contains(MaterialState.selected)) {
          return AppColors.accent;
        }
        return Colors.transparent;
      },
    ),
    overlayColor: MaterialStateProperty.all(AppColors.accent.withValues(alpha: 0.2)),  ),
);