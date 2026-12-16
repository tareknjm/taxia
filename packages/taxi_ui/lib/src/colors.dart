import 'package:flutter/material.dart';

import 'tokens.dart';

/// Couleurs sémantiques. Les composants lisent ces rôles, jamais une valeur en dur.
///
/// Le safran ([accent]) sert à l'action principale et au point de la marque.
/// Sur fond clair il n'atteint que 1,6:1 : jamais de texte ni d'indicateur seul en safran.
@immutable
class BlasaColors extends ThemeExtension<BlasaColors> {
  const BlasaColors({
    required this.background,
    required this.surface,
    required this.raised,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.brand,
    required this.onBrand,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.successBg,
    required this.warningBg,
    required this.dangerBg,
    required this.infoBg,
  });

  final Color background, surface, raised, border;
  final Color text, muted;
  final Color accent, onAccent;
  final Color brand, onBrand;
  final Color success, warning, danger, info;
  final Color successBg, warningBg, dangerBg, infoBg;

  static const light = BlasaColors(
    background: BlasaPalette.sable,
    surface: BlasaPalette.blanc,
    raised: Color(0xFFEFEADF),
    border: Color(0xFFDDD6C6),
    text: BlasaPalette.nuit,
    muted: Color(0xFF56667A),
    accent: BlasaPalette.safran,
    onAccent: BlasaPalette.nuit,
    brand: BlasaPalette.nuit,
    onBrand: BlasaPalette.blanc,
    success: Color(0xFF13794A),
    warning: Color(0xFF8A5200),
    danger: Color(0xFFB3261E),
    info: Color(0xFF1D5FA8),
    successBg: Color(0xFFE3F4EA),
    warningBg: Color(0xFFFFF1D6),
    dangerBg: Color(0xFFFBE4E1),
    infoBg: Color(0xFFE2EDF9),
  );

  static const dark = BlasaColors(
    background: Color(0xFF0A1B2E),
    surface: Color(0xFF112840),
    raised: Color(0xFF1A3550),
    border: Color(0xFF2A4766),
    text: Color(0xFFF3F6F9),
    muted: Color(0xFFA9B7C6),
    accent: BlasaPalette.safran,
    onAccent: BlasaPalette.nuit,
    brand: Color(0xFF1F3F63),
    onBrand: BlasaPalette.blanc,
    success: Color(0xFF4CC38A),
    warning: Color(0xFFFFC24D),
    danger: Color(0xFFFF8A7D),
    info: Color(0xFF7DB4F0),
    successBg: Color(0xFF12372A),
    warningBg: Color(0xFF3A2E10),
    dangerBg: Color(0xFF3D1B18),
    infoBg: Color(0xFF14304D),
  );

  @override
  BlasaColors copyWith() => this;

  @override
  BlasaColors lerp(ThemeExtension<BlasaColors>? other, double t) {
    if (other is! BlasaColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return BlasaColors(
      background: c(background, other.background),
      surface: c(surface, other.surface),
      raised: c(raised, other.raised),
      border: c(border, other.border),
      text: c(text, other.text),
      muted: c(muted, other.muted),
      accent: c(accent, other.accent),
      onAccent: c(onAccent, other.onAccent),
      brand: c(brand, other.brand),
      onBrand: c(onBrand, other.onBrand),
      success: c(success, other.success),
      warning: c(warning, other.warning),
      danger: c(danger, other.danger),
      info: c(info, other.info),
      successBg: c(successBg, other.successBg),
      warningBg: c(warningBg, other.warningBg),
      dangerBg: c(dangerBg, other.dangerBg),
      infoBg: c(infoBg, other.infoBg),
    );
  }
}

extension BlasaColorsContext on BuildContext {
  BlasaColors get colors => Theme.of(this).extension<BlasaColors>()!;
}

/// Rapport de contraste WCAG entre deux couleurs (1 à 21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
