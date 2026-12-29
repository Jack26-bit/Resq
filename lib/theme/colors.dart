import 'package:flutter/material.dart';

class C {
  static const bg = Color(0xFF10111A);
  static const surface = Color(0xFF191B28);
  static const surfaceLowest = Color(0xFF0E0F16);
  static const surfaceLow = Color(0xFF161823);
  static const surfaceMid = Color(0xFF1D2030);
  static const surfaceHigh = Color(0xFF25293B);
  static const surfaceHighest = Color(0xFF2E3247);
  static const surfaceBright = Color(0xFF373C54);

  static const primary = Color(0xFFADC4FF);
  static const onPrimary = Color(0xFF121D38);
  static const primaryContainer = Color(0xFF283755);

  static const onSurface = Color(0xFFE8EDF6);
  static const onSurfaceVar = Color(0xFFB6C0CF);
  static const outline = Color(0xFFB6C0CF);
  static const outlineVar = Color(0xFF30344A);

  static const error = Color(0xFFFF6B6B);
  static const onError = Color(0xFF3B0A0A);
  static const errorContainer = Color(0xFF5A0E14);
  static const onErrorContainer = Color(0xFFFFD6D6);

  static const green = Color(0xFF54E39A);
  static const greenDim = Color(0x1A54E39A);
  static const amber = Color(0xFFFFB74D);
  static const info = Color(0xFF6AD7FF);
}

const kHeadline = TextStyle(fontFamily: 'SpaceGrotesk');
const kBody = TextStyle(fontFamily: 'Inter');

ThemeData buildTheme({Brightness brightness = Brightness.dark}) {
  final dark = brightness == Brightness.dark;
  final scheme = dark
      ? const ColorScheme.dark(
          surface: C.surface,
          surfaceContainerLowest: C.surfaceLowest,
          surfaceContainerLow: C.surfaceLow,
          surfaceContainer: C.surfaceMid,
          surfaceContainerHigh: C.surfaceHigh,
          onSurface: C.onSurface,
          onSurfaceVariant: C.onSurfaceVar,
          primary: C.primary,
          onPrimary: C.onPrimary,
          primaryContainer: C.primaryContainer,
          onPrimaryContainer: C.onSurface,
          error: C.error,
          onError: C.onError,
          errorContainer: C.errorContainer,
          onErrorContainer: C.onErrorContainer,
          outline: C.outline,
          outlineVariant: C.outlineVar,
        )
      : ColorScheme.fromSeed(
          seedColor: const Color(0xFF415A9C),
          brightness: Brightness.light,
        );
  final base = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: dark ? C.bg : scheme.surfaceContainerLowest,
    colorScheme: scheme,
  );

  final textTheme = base.textTheme.copyWith(
    displayLarge: kHeadline.copyWith(
      fontSize: 40,
      fontWeight: FontWeight.w800,
      color: scheme.onSurface,
      letterSpacing: -0.6,
    ),
    displayMedium: kHeadline.copyWith(
      fontSize: 32,
      fontWeight: FontWeight.w800,
      color: scheme.onSurface,
      letterSpacing: -0.4,
    ),
    titleLarge: kHeadline.copyWith(
      fontSize: 21,
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    ),
    titleMedium: kHeadline.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: scheme.onSurface,
    ),
    bodyLarge: kBody.copyWith(fontSize: 16, color: scheme.onSurface, height: 1.5),
    bodyMedium: kBody.copyWith(
      fontSize: 14,
      color: scheme.onSurfaceVariant,
      height: 1.5,
    ),
    labelLarge: kBody.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: scheme.onSurface,
    ),
    labelMedium: kBody.copyWith(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      letterSpacing: 2.2,
      color: scheme.onSurfaceVariant,
    ),
  );

  final textThemeApplied = textTheme.apply(fontFamily: 'Inter');

  return base.copyWith(
    textTheme: textThemeApplied,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
    ),
    iconTheme: IconThemeData(color: scheme.onSurface),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    cardTheme: CardThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      hintStyle: TextStyle(color: scheme.outline),
      labelStyle: TextStyle(color: scheme.onSurfaceVariant),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: scheme.primary),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      contentTextStyle: TextStyle(color: scheme.onSurface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outlineVariant),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
