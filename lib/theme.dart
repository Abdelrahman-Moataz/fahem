import 'package:flutter/material.dart';

/// Warm dark palette: the app is read at night, in a few minutes, on a phone.
class Pal {
  static const bg = Color(0xFF100F0D);
  static const surface = Color(0xFF1A1714);
  static const card = Color(0xFF241E18);
  static const line = Color(0xFF342C24);
  static const text = Color(0xFFF3ECE2);
  static const muted = Color(0xFFA29585);
  static const accent = Color(0xFFE3A94F);
  static const win = Color(0xFF8FBF9F);
  static const cost = Color(0xFFD98B7A);
}

/// Each track has its own colour, so the other person in a scene reads as
/// theirs at a glance.
Color trackColor(String trackId) => switch (trackId) {
      'people' => const Color(0xFF8FA9D6),
      'body' => const Color(0xFFC79BC4),
      'situations' => const Color(0xFFE3A94F),
      'thinking' => const Color(0xFF7FBDB2),
      _ => Pal.accent,
    };

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Pal.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: Pal.accent,
      secondary: Pal.accent,
      surface: Pal.surface,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: 'Tajawal',
      bodyColor: Pal.text,
      displayColor: Pal.text,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Pal.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: Pal.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Pal.line),
      ),
      margin: EdgeInsets.zero,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Pal.accent,
        foregroundColor: const Color(0xFF241A0C),
        textStyle: const TextStyle(fontFamily: 'Tajawal', fontWeight: FontWeight.w700, fontSize: 16),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Pal.surface,
      indicatorColor: Pal.accent.withValues(alpha: 0.18),
      labelTextStyle: WidgetStatePropertyAll(
        const TextStyle(fontFamily: 'Tajawal', fontSize: 12, color: Pal.text),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? Pal.accent : Pal.muted,
        ),
      ),
    ),
  );
}
