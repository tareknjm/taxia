import 'package:flutter/material.dart';

/// Les quatre couleurs de la marque. Tout le reste en dérive (voir `colors.dart`).
abstract final class BlasaPalette {
  static const nuit = Color(0xFF0E2A47);
  static const safran = Color(0xFFFFB400);
  static const sable = Color(0xFFF6F3EC);
  static const blanc = Color(0xFFFFFFFF);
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
  static const double xl = 24;
  static const double pill = 999;
}

/// Tailles tactiles : jamais en dessous de 48.
abstract final class BlasaTouch {
  static const double min = 48;
  static const double button = 56;
}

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
