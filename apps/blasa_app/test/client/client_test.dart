import 'package:blasa_app/client/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taxi_core/taxi_core.dart';

TaxiOption option() => TaxiOption.fromJson({
      'rideId': 'r1', 'lineId': 'l1', 'label': 'Ligne', 'direction': 'A → B', 'driverName': 'Hassan',
      'vehicleModel': 'Dacia Lodgy', 'rating': 4.5, 'ratingCount': 12, 'etaSec': 300, 'detourSec': 0,
      'direct': true, 'freeSeats': 3, 'position': {'lon': -6.85, 'lat': 34},
    });

void main() {
  for (final (lang, eta, ask, dir) in [
    ('fr', 'Arrive dans 5 min', 'Demander', TextDirection.ltr),
    ('ar', 'يصل خلال 5 د', 'اطلب', TextDirection.rtl),
  ]) {
    testWidgets('une offre de taxi s’affiche en $lang, sans débordement', (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(TaxiApp(
        title: 'test',
        locale: Locale(lang),
        home: Scaffold(body: SingleChildScrollView(child: OptionTile(option: option(), onRequest: () async {}))),
      ));
      await tester.pump();
      expect(find.text(eta), findsOneWidget);
      expect(find.text(ask), findsOneWidget);
      expect(Directionality.of(tester.element(find.text(ask))), dir);
      expect(tester.takeException(), isNull);
    });
  }
}
