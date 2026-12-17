import 'package:flutter/material.dart';

import 'tokens.dart';

/// Couleurs sémantiques. Les composants lisent ces rôles, jamais une valeur en dur.
///
/// Règle d'or : le safran ([accent]) ne sert JAMAIS de texte sur fond clair (1,6:1). Il s'utilise en
/// aplat, avec du texte foncé dessus ([onAccent], plus de 10:1).
///
/// Deux couleurs « encre » ([dangerInk], [successInk]) servent aux textes et icônes sur fond clair ou
/// teinté : les aplats du cahier de charte ne passent pas 4,5:1 dans ces cas (mesuré, voir les tests).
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
    required this.accentSoft,
    required this.violet,
    required this.onViolet,
    required this.violetSoft,
    required this.danger,
    required this.onDanger,
    required this.dangerInk,
    required this.dangerBg,
    required this.success,
    required this.onSuccess,
    required this.successInk,
    required this.successBg,
    required this.warning,
  });

  /// Fond des écrans, panneaux et cartes, zones secondaires (boutons, pastilles), séparateurs.
  final Color background, surface, raised, border;
  final Color text, muted;

  /// Action principale ; texte posé dessus ; fond du bandeau « espèces ».
  final Color accent, onAccent, accentSoft;

  /// Repère (position, destination, avatars) ; texte sur violet ; case d'icône informative.
  final Color violet, onViolet, violetSoft;

  /// Sécurité et annulation : aplat, texte sur l'aplat, texte sur fond clair, fond pâle.
  final Color danger, onDanger, dangerInk, dangerBg;
  final Color success, onSuccess, successInk, successBg;

  /// Texte et icônes d'avertissement (jamais le safran seul sur fond clair).
  final Color warning;

  Color get warningBg => accentSoft;
  Color get info => violet;
  Color get infoBg => violetSoft;

  static const light = BlasaColors(
    background: BlasaPalette.sable,
    surface: BlasaPalette.blanc,
    raised: Color(0xFFEFE8DA),
    border: Color(0xFFE4DCCB),
    text: BlasaPalette.encre,
    muted: Color(0xFF5C5868),
    accent: BlasaPalette.safran,
    onAccent: BlasaPalette.encre,
    accentSoft: Color(0xFFFFF0D1),
    violet: BlasaPalette.violet,
    onViolet: BlasaPalette.blanc,
    violetSoft: Color(0xFFECE6FF),
    danger: Color(0xFFD92D3A),
    onDanger: BlasaPalette.blanc,
    dangerInk: Color(0xFFC42631),
    dangerBg: Color(0xFFFDE6E7),
    success: Color(0xFF13865B),
    onSuccess: BlasaPalette.blanc,
    successInk: Color(0xFF0E7650),
    successBg: Color(0xFFE8F6EE),
    warning: Color(0xFF8A5200),
  );

  static const dark = BlasaColors(
    background: BlasaPalette.nuit,
    surface: Color(0xFF181A28),
    raised: Color(0xFF24263A),
    border: Color(0xFF2C2E43),
    text: Color(0xFFF4F0E8),
    muted: Color(0xFFA6A3B6),
    accent: BlasaPalette.safran,
    onAccent: BlasaPalette.encre,
    accentSoft: Color(0xFF2F2612),
    violet: Color(0xFF9B85FF),
    onViolet: BlasaPalette.encre,
    violetSoft: Color(0xFF262046),
    danger: Color(0xFFFF5A64),
    onDanger: BlasaPalette.encre,
    dangerInk: Color(0xFFFF5A64),
    dangerBg: Color(0xFF3A1A1F),
    success: Color(0xFF3DD68C),
    onSuccess: BlasaPalette.encre,
    successInk: Color(0xFF3DD68C),
    successBg: Color(0xFF12372A),
    warning: BlasaPalette.safran,
  );

  @override
  BlasaColors copyWith() => this;

  @override
  BlasaColors lerp(ThemeExtension<BlasaColors>? other, double t) {
    if (other is! BlasaColors) return this;
    Color m(Color a, Color b) => Color.lerp(a, b, t)!;
    return BlasaColors(
      background: m(background, other.background),
      surface: m(surface, other.surface),
      raised: m(raised, other.raised),
      border: m(border, other.border),
      text: m(text, other.text),
      muted: m(muted, other.muted),
      accent: m(accent, other.accent),
      onAccent: m(onAccent, other.onAccent),
      accentSoft: m(accentSoft, other.accentSoft),
      violet: m(violet, other.violet),
      onViolet: m(onViolet, other.onViolet),
      violetSoft: m(violetSoft, other.violetSoft),
      danger: m(danger, other.danger),
      onDanger: m(onDanger, other.onDanger),
      dangerInk: m(dangerInk, other.dangerInk),
      dangerBg: m(dangerBg, other.dangerBg),
      success: m(success, other.success),
      onSuccess: m(onSuccess, other.onSuccess),
      successInk: m(successInk, other.successInk),
      successBg: m(successBg, other.successBg),
      warning: m(warning, other.warning),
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
