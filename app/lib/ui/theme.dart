import 'package:flutter/material.dart';

/// Colours from docs/BRAND.md.
abstract final class Z {
  static const night = Color(0xFF0A0F3D);
  static const deep = Color(0xFF131F86);
  static const royal = Color(0xFF2438D8);
  static const glow = Color(0xFF4262FF);
  static const electric = Color(0xFF2A47FF);
  static const team = Color(0xFF35C8FF);
  static const amber = Color(0xFFFFC53D);
  static const ember = Color(0xFFFF6A2B);
  static const hit = Color(0xFFFF4B55);
  static const heal = Color(0xFF5CE0C6);
  static const soft = Color(0xFFB9C6FF);
  static const pale = Color(0xFFDDE4FF);
  static const ink = Color(0xFF2A0710);

  static const hot = LinearGradient(
    colors: [amber, ember, Color(0xFFFF3B4A)],
    stops: [0, .55, 1],
  );

  static const avatars = [
    Color(0xFFFF6A2B),
    Color(0xFFFF4B55),
    Color(0xFF2A47FF),
    Color(0xFF1E9E8A),
    Color(0xFFA03FD0),
  ];

  /// One colour for each team on the map. Shapes tell them apart as well.
  static const teams = [
    Color(0xFFFF4B55),
    Color(0xFFFFC53D),
    Color(0xFFB57BFF),
    Color(0xFF5CE0C6),
    Color(0xFFFF8A3D),
    Color(0xFFFF8AD8),
  ];

  /// Quick to start, then a soft landing just past the end.
  static const spring = Cubic(.22, 1.12, .36, 1);
  static const settle = Cubic(.22, 1, .36, 1);
}

abstract final class ZText {
  /// Unbounded, for the name, headings and numbers.
  static TextStyle display(
    double size, {
    Color color = Colors.white,
    double weight = 700,
    double height = 1.15,
  }) => TextStyle(
    fontFamily: 'Unbounded',
    fontSize: size,
    height: height,
    color: color,
    fontVariations: [FontVariation.weight(weight)],
    fontWeight: weight >= 600 ? FontWeight.w700 : FontWeight.w400,
    decoration: TextDecoration.none,
  );

  /// Archivo, for everything else.
  static TextStyle body(
    double size, {
    Color color = Colors.white,
    double weight = 400,
    double height = 1.4,
  }) => TextStyle(
    fontFamily: 'Archivo',
    fontSize: size,
    height: height,
    color: color,
    fontVariations: [FontVariation.weight(weight)],
    fontWeight: weight >= 600 ? FontWeight.w600 : FontWeight.w400,
    decoration: TextDecoration.none,
  );
}

ThemeData zordarTheme() => ThemeData(
  useMaterial3: true,
  brightness: Brightness.dark,
  fontFamily: 'Archivo',
  scaffoldBackgroundColor: Colors.transparent,
  canvasColor: Z.night,
  splashFactory: NoSplash.splashFactory,
  highlightColor: Colors.transparent,
  colorScheme: const ColorScheme.dark(
    primary: Z.amber,
    onPrimary: Z.ink,
    surface: Z.night,
    error: Z.hit,
  ),
  sliderTheme: SliderThemeData(
    trackHeight: 6,
    activeTrackColor: Z.amber,
    inactiveTrackColor: Colors.white.withValues(alpha: .18),
    thumbColor: Colors.white,
    overlayColor: Z.amber.withValues(alpha: .18),
    thumbShape: const RoundSliderThumbShape(
      enabledThumbRadius: 11,
      elevation: 3,
    ),
    trackShape: const RoundedRectSliderTrackShape(),
  ),
  textSelectionTheme: const TextSelectionThemeData(
    cursorColor: Z.amber,
    selectionHandleColor: Z.amber,
  ),
);
