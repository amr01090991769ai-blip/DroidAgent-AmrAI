import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// DroidAgent visual identity — Dark Tech / Terminal aesthetic.
class AppColors {
  static const Color bg = Color(0xFF0A0E14);
  static const Color surface = Color(0xFF111721);
  static const Color surfaceAlt = Color(0xFF1A2230);
  static const Color card = Color(0xFF151C28);
  static const Color border = Color(0xFF243044);

  static const Color accent = Color(0xFF00E5C4); // cyan-green
  static const Color accentDim = Color(0xFF0B8C7A);
  static const Color secondary = Color(0xFF7C5CFF); // violet
  static const Color warn = Color(0xFFFFB020);
  static const Color danger = Color(0xFFFF5468);
  static const Color success = Color(0xFF2FD98A);

  static const Color textPrimary = Color(0xFFE6EDF6);
  static const Color textSecondary = Color(0xFF8A97AB);
  static const Color textFaint = Color(0xFF556072);
}

class AppTheme {
  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        surface: AppColors.surface,
        primary: AppColors.accent,
        secondary: AppColors.secondary,
        error: AppColors.danger,
      ),
      textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
      cardTheme: const CardThemeData(
        color: AppColors.card,
        elevation: 0,
      ),
      dividerColor: AppColors.border,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        elevation: 0,
        centerTitle: false,
      ),
    );
  }

  static TextStyle mono({
    double size = 13,
    Color color = AppColors.textPrimary,
    FontWeight weight = FontWeight.w500,
    double height = 1.5,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: height,
    );
  }
}
