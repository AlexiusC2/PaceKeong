import 'package:flutter/material.dart';

/// Semantic color tokens for PaceKeong light and dark themes.
abstract final class AppColors {
  static const Color brandPrimary = Color(0xFFD94414);
  static const Color brandPrimaryDark = Color(0xFFFF6A3D);

  static const Color lightBackground = Color(0xFFFAF9F6);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceMuted = Color(0xFFF1EFEA);
  static const Color lightBorder = Color(0xFFE3E0D8);
  static const Color lightTextPrimary = Color(0xFF16181D);
  static const Color lightTextSecondary = Color(0xFF575B66);

  static const Color darkBackground = Color(0xFF111317);
  static const Color darkSurface = Color(0xFF1A1D24);
  static const Color darkSurfaceMuted = Color(0xFF242833);
  static const Color darkBorder = Color(0xFF2F3542);
  static const Color darkTextPrimary = Color(0xFFF4F5F7);
  static const Color darkTextSecondary = Color(0xFFA7AEBC);

  static const Color statusSuccess = Color(0xFF1E874B);
  static const Color statusWarning = Color(0xFFC27803);
  static const Color statusDanger = Color(0xFFCC2E2E);
  static const Color statusInfo = Color(0xFF2563EB);
}
