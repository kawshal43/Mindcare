import 'package:flutter/material.dart';

// Colours sampled from the uploaded MindCare counsellor Figma exports.
class AppColors {
  static const Color background = Color(0xFFF1F0EC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color primaryBlue = Color(0xFF1067FF);
  static const Color buttonBlue = Color(0xFF3670E8);
  static const Color softBlue = Color(0xFFEAF1FF);
  static const Color orange = Color(0xFFFCAC52);
  static const Color pink = Color(0xFFFF5F94);
  static const Color purple = Color(0xFF7458FF);
  static const Color green = Color(0xFF4EFC54);
  static const Color logoPink = Color(0xFFFCA8A7);
  static const Color textDark = Color(0xFF10233D);
  static const Color textMuted = Color(0xFF687385);
  static const Color navDivider = Color(0xFFC8C8C4);
  static const Color errorRed = Color(0xFFD92D20);
}

class AppTheme {
  static ThemeData light() {
    final defaultBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: AppColors.softBlue, width: 1.5),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryBlue,
        primary: AppColors.primaryBlue,
        surface: AppColors.surface,
        error: AppColors.errorRed,
      ),
      scaffoldBackgroundColor: AppColors.background,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 15),
        prefixIconColor: AppColors.textMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: defaultBorder,
        enabledBorder: defaultBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: AppColors.primaryBlue,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.errorRed, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppColors.errorRed, width: 1.5),
        ),
      ),
    );
  }
}
