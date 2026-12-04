import 'package:flutter/material.dart';

abstract final class AppColors {
  static const canvas = Color(0xFFE9DDC8);
  static const surface = Color(0xFFF5EBDD);
  static const surfaceMuted = Color(0xFFDFCCAE);
  static const textPrimary = Color(0xFF3D2D20);
  static const textSecondary = Color(0xFF725C45);
  static const border = Color(0xFFB9A184);
  static const accent = Color(0xFF80502F);
  static const accentSoft = Color(0xFFB9875C);
  static const accentText = Color(0xFF2D1E14);
  static const success = Color(0xFF55724A);
  static const error = Color(0xFF9A4437);

  static ThemeData get themeData => ThemeData(
    useMaterial3: true,
    colorScheme: const ColorScheme.light(
      primary: accent,
      onPrimary: Colors.white,
      secondary: success,
      onSecondary: Colors.white,
      surface: surface,
      onSurface: textPrimary,
      outline: border,
      error: error,
      onError: Colors.white,
    ),
    scaffoldBackgroundColor: canvas,
    appBarTheme: const AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: textPrimary,
      surfaceTintColor: Colors.transparent,
    ),
    textTheme: ThemeData.light().textTheme.apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
    ),
  );
}
