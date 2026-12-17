import 'package:flutter/material.dart';

/// Les couleurs de la marque. Tout le reste en dérive (voir `colors.dart`).
abstract final class BlasaPalette {
  /// Texte et traits en mode clair (« encre »).
  static const encre = Color(0xFF15131D);
  static const safran = Color(0xFFFFB020);
  static const sable = Color(0xFFF6F1E7);
  static const blanc = Color(0xFFFFFFFF);

  /// Repère : ma position, la destination, les avatars.
  static const violet = Color(0xFF5B2EFF);

  /// Fond du mode sombre (« nuit »).
  static const nuit = Color(0xFF0D0E18);
}

/// Espacements : grille de 4.
abstract final class BlasaSpace {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double huge = 48;
}

/// Rayons de coins.
abstract final class BlasaRadii {
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;

  /// Bouton principal.
  static const double button = 18;

  /// Cartes.
  static const double xl = 20;

  /// Grandes cartes.
  static const double xxl = 28;

  /// Haut du panneau du bas.
  static const double sheet = 32;
  static const double pill = 999;
}

/// Tailles tactiles : rien ne descend sous 44.
abstract final class BlasaTouch {
  static const double min = 44;
  static const double round = 48;
  static const double ghost = 44;
  static const double secondary = 52;
  static const double primary = 58;

  /// « Accepter », côté chauffeur.
  static const double accept = 64;

  /// « Passer en ligne », côté chauffeur.
  static const double goOnline = 72;

  /// Bouton de sécurité.
  static const double shield = 60;
}

/// Marge de l'écran.
const double blasaEdge = 20;

/// Durées et courbes : une animation sert à expliquer un changement d'état.
abstract final class BlasaMotion {
  static const fast = Duration(milliseconds: 120);
  static const normal = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 360);
  static const curve = Curves.easeOutCubic;

  /// Zéro si la personne a demandé de réduire les animations.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}
