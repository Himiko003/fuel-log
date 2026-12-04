import 'package:flutter/material.dart';

/// Color tokens for FuelLog following the Modern Automotive Minimalism palette.
abstract final class AppColors {
  // Brand & Accent
  static const Color primary = Color(0xFF10B981);
  static const Color deepForest = Color(0xFF064E3B);
  static const Color mint = Color(0xFFD1FAE5);

  // Semantic
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  // Light Mode Surfaces & Borders
  static const Color lightBackground = Color(0xFFF5F7F6);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFECF0EE);
  static const Color lightBorder = Color(0xFFE2E8E5);

  // Light Mode Text
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);
  static const Color lightTextMuted = Color(0xFF64748B);

  // Dark Mode Surfaces & Borders
  static const Color darkBackground = Color(0xFF0B0F19);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkSurfaceVariant = Color(0xFF1F2937);
  static const Color darkBorder = Color(0xFF273244);

  // Dark Mode Text
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkTextMuted = Color(0xFF94A3B8);
}
