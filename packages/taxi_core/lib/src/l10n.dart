import 'package:flutter/material.dart';

import 'messages.dart';
import 'models.dart';

/// Langue de l'écran : français par défaut, arabe (de droite à gauche) si le téléphone est en arabe.
extension TaxiL10n on BuildContext {
  bool get ar => Localizations.localeOf(this).languageCode == 'ar';

  /// Choisit le texte selon la langue.
  String t(String fr, String arabic) => ar ? arabic : fr;

  String error(Object e) => errorText(e, ar: ar);
  String passengers(int n) => passengersText(n, ar: ar);
  String seats(int n) => seatsText(n, ar: ar);
  String duration(int seconds) => durationText(seconds, ar: ar);
  String stateOf(Booking b) => bookingStateText(b, ar: ar);

  /// Icône qui s'inverse en lecture de droite à gauche (sortie, avance…).
  Widget directional(IconData icon, {double? size, Color? color}) {
    final icon0 = Icon(icon, size: size, color: color);
    return Directionality.of(this) == TextDirection.rtl ? Transform.flip(flipX: true, child: icon0) : icon0;
  }
}
