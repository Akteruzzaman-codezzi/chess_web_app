import 'package:flutter/material.dart';

/// Copied from bcf-design-tokens/src/tokens.css, the web apps' single source.
abstract final class Bcf {
  static const primary = Color(0xFF015C43);
  static const deep = Color(0xFF003127);
  static const accent = Color(0xFFDC1C24);
  static const gold = Color(0xFFC4A055);
  static const surface = Color(0xFFFFFFFF);
  static const background = Color(0xFFF6F8F6);
  static const ink = Color(0xFF14211D);
  static const muted = Color(0xFF55635E);
  static const line = Color(0xFFDDE5E1);
  static const success = Color(0xFF0F7A3D);
  static const warning = Color(0xFF9A5B00);
  static const danger = Color(0xFFB4121A);
  static const radius = BorderRadius.all(Radius.circular(4));
}

ThemeData bcfTheme() {
  const shape = RoundedRectangleBorder(borderRadius: Bcf.radius);
  final scheme = ColorScheme.fromSeed(seedColor: Bcf.primary).copyWith(
    primary: Bcf.primary,
    onPrimary: Bcf.surface,
    secondary: Bcf.deep,
    tertiary: Bcf.gold,
    error: Bcf.danger,
    surface: Bcf.surface,
    onSurface: Bcf.ink,
    onSurfaceVariant: Bcf.muted,
    outline: Bcf.line,
    outlineVariant: Bcf.line,
    secondaryContainer: const Color(0xFFDCEAE4),
    onSecondaryContainer: Bcf.deep,
  );
  const border = OutlineInputBorder(borderRadius: Bcf.radius, borderSide: BorderSide(color: Bcf.line));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Bcf.background,
    appBarTheme: const AppBarTheme(backgroundColor: Bcf.deep, foregroundColor: Bcf.surface),
    cardTheme: const CardThemeData(
      color: Bcf.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: Bcf.radius, side: BorderSide(color: Bcf.line)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Bcf.surface,
      border: border,
      enabledBorder: border,
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 48), shape: shape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48), shape: shape),
    ),
    chipTheme: const ChipThemeData(shape: shape, side: BorderSide(color: Bcf.line)),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Bcf.surface),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? Bcf.surface : Bcf.muted,
      ),
    ),
    dividerTheme: const DividerThemeData(color: Bcf.line),
    tabBarTheme: const TabBarThemeData(
      labelColor: Bcf.surface,
      unselectedLabelColor: Color(0xFFB7C9C2),
      indicatorColor: Bcf.gold,
    ),
  );
}
