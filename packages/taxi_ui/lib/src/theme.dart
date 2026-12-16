import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colors.dart';
import 'tokens.dart';

/// Thème Blasa.
///
/// Police latine : Plus Jakarta Sans. Police arabe : IBM Plex Sans Arabic.
/// En arabe l'interligne est plus grand : les lettres montent et descendent davantage.
/// [webFonts] à `false` dans les tests (pas de réseau) : la police du système est utilisée.
ThemeData blasaTheme({
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('fr'),
  bool webFonts = true,
}) {
  final c = brightness == Brightness.light ? BlasaColors.light : BlasaColors.dark;
  final arabic = locale.languageCode == 'ar';
  final text = _textTheme(c, arabic: arabic, webFonts: webFonts);

  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    secondary: c.brand,
    onSecondary: c.onBrand,
    error: c.danger,
    onError: brightness == Brightness.light ? BlasaPalette.blanc : BlasaPalette.nuit,
    surface: c.surface,
    onSurface: c.text,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    textTheme: text,
    extensions: [c],
    dividerColor: c.border,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.brand,
      contentTextStyle: text.bodyMedium?.copyWith(color: c.onBrand),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BlasaRadii.m)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BlasaRadii.xl)),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.text),
  );
}

TextTheme _textTheme(BlasaColors c, {required bool arabic, required bool webFonts}) {
  String? family;
  List<String>? fallback;
  if (webFonts) {
    final latin = GoogleFonts.plusJakartaSans().fontFamily;
    final ar = GoogleFonts.ibmPlexSansArabic().fontFamily;
    family = arabic ? ar : latin;
    fallback = [if (arabic) latin!, if (!arabic) ar!];
  }
  // Interligne d'un cran de plus en arabe.
  final k = arabic ? 1.15 : 1.0;

  TextStyle s(double size, double line, FontWeight weight, {double spacing = 0}) => TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: size,
        height: line * k / size,
        fontWeight: weight,
        letterSpacing: arabic ? 0 : spacing,
        color: c.text,
      );

  return TextTheme(
    displayMedium: s(34, 40, FontWeight.w800, spacing: -0.5),
    headlineSmall: s(26, 32, FontWeight.w800, spacing: -0.3),
    titleLarge: s(22, 28, FontWeight.w700, spacing: -0.2),
    titleMedium: s(18, 24, FontWeight.w700),
    bodyLarge: s(16, 24, FontWeight.w400),
    bodyMedium: s(14, 20, FontWeight.w400),
    labelLarge: s(16, 20, FontWeight.w700),
    labelMedium: s(14, 18, FontWeight.w600),
    bodySmall: s(12, 16, FontWeight.w400).copyWith(color: c.muted),
  );
}
