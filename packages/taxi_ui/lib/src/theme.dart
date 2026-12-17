import 'package:flutter/material.dart';

import 'colors.dart';
import 'tokens.dart';

/// Thème Blasa.
///
/// Titres et montants : Bricolage Grotesque 800 (arabe : Noto Kufi Arabic).
/// Texte : Inter (arabe : IBM Plex Sans Arabic). Interlettrage des titres : −0,02 em, nul en arabe.
/// En arabe l'interligne est plus grand : les lettres montent et descendent davantage.
/// [webFonts] (polices embarquées) à `false` dans les tests : la police de test est utilisée.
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
    secondary: c.raised,
    onSecondary: c.text,
    error: c.danger,
    onError: c.onDanger,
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
      backgroundColor: c.text,
      contentTextStyle: text.bodyMedium?.copyWith(color: c.background),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BlasaRadii.m)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(BlasaRadii.xxl)),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.text),
  );
}

TextTheme _textTheme(BlasaColors c, {required bool arabic, required bool webFonts}) {
  String? title, body;
  List<String>? titleFallback, bodyFallback;
  if (webFonts) {
    // Polices embarquées dans le package (licence OFL, voir assets/fonts/licences).
    const latinTitle = 'packages/taxi_ui/Bricolage Grotesque';
    const latinBody = 'packages/taxi_ui/Inter';
    const arTitle = 'packages/taxi_ui/Noto Kufi Arabic';
    const arBody = 'packages/taxi_ui/IBM Plex Sans Arabic';
    title = arabic ? arTitle : latinTitle;
    body = arabic ? arBody : latinBody;
    titleFallback = [arabic ? latinTitle : arTitle];
    bodyFallback = [arabic ? latinBody : arBody];
  }
  // Interligne d'un cran de plus en arabe.
  final k = arabic ? 1.15 : 1.0;

  TextStyle heading(double size, double lineRatio, {FontWeight weight = FontWeight.w800}) => TextStyle(
        fontFamily: title,
        fontFamilyFallback: titleFallback,
        fontSize: size,
        height: lineRatio * k,
        fontWeight: weight,
        fontVariations: [FontVariation('wght', weight.value.toDouble())],
        letterSpacing: arabic ? 0 : -0.02 * size,
        color: c.text,
      );

  TextStyle text(double size, double lineRatio, FontWeight weight, {double spacingEm = 0}) => TextStyle(
        fontFamily: body,
        fontFamilyFallback: bodyFallback,
        fontSize: size,
        height: lineRatio * k,
        fontWeight: weight,
        fontVariations: [FontVariation('wght', weight.value.toDouble())],
        letterSpacing: arabic ? 0 : spacingEm * size,
        color: c.text,
      );

  return TextTheme(
    displayLarge: heading(56, 1.0), // montant héros : « 16 MAD »
    displayMedium: heading(38, 1.12), // grand titre d'écran
    headlineSmall: heading(26, 1.12), // titre d'écran, chiffre du compte à rebours
    titleLarge: heading(22, 1.18),
    titleMedium: text(17.5, 1.3, FontWeight.w700), // nom, titre de carte
    bodyLarge: text(16, 1.45, FontWeight.w500),
    bodyMedium: text(15, 1.4, FontWeight.w500),
    bodySmall: text(13, 1.35, FontWeight.w500).copyWith(color: c.muted),
    labelLarge: text(17, 1.2, FontWeight.w700), // bouton principal
    labelMedium: text(14, 1.3, FontWeight.w600),
    labelSmall: text(12, 1.3, FontWeight.w700, spacingEm: 0.08).copyWith(color: c.muted), // étiquette de section
  );
}
