import 'package:flutter/material.dart';
import 'design_system.dart';

class AppTheme {
  // Backward‑compatible colour references
  static const Color primaryColor = AppColors.primary;
  static const Color secondaryColor = AppColors.secondary;

  // Theme getters
  static ThemeData get lightTheme => DesignSystem.lightTheme;
  static ThemeData get darkTheme => DesignSystem.darkTheme;
}
