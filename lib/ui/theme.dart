import 'package:flutter/material.dart';

/// Dark only, after the stock clock (docs/reference/android-timers.jpeg).
final ThemeData appTheme = () {
  const background = Color(0xFF0F1416);
  const card = Color(0xFF1E252B);
  const ring = Color(0xFF7FCFFF);
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: ring,
      brightness: Brightness.dark,
      primary: ring,
      surface: background,
    ),
    cardTheme: const CardThemeData(
      color: card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(28)),
      ),
    ),
  );
}();
