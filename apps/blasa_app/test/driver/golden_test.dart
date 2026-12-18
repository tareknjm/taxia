// Image de référence de la demande entrante, en clair, sombre, français et arabe.
// Refaire après un changement voulu : `flutter test --update-goldens test/golden_test.dart`.
import 'package:blasa_app/driver/ride_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taxi_core/taxi_core.dart';

Booking booking() => Booking.fromJson({
      'id': 'b1', 'reference': 'GT-1', 'state': 'pending', 'version': 1, 'partySize': 2, 'refusalReason': null,
      'direction': 'Agdal → Hay Riad', 'driverName': 'Hassan', 'clientName': 'Salma', 'reviewed': false,
      'createdAt': '2026-12-16T10:00:00Z', 'secondsLeft': 12,
      'pickup': {'lon': -6.85, 'lat': 34}, 'dropoff': {'lon': -6.85, 'lat': 33.95},
    });

void main() {
  for (final lang in ['fr', 'ar']) {
    for (final dark in [false, true]) {
      final name = '${lang}_${dark ? 'sombre' : 'clair'}';
      testWidgets('demande entrante : $name', (tester) async {
        tester.view.physicalSize = const Size(390, 420);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(lang),
          supportedLocales: const [Locale('fr'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: blasaTheme(brightness: dark ? Brightness.dark : Brightness.light, locale: Locale(lang), webFonts: false),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: RequestCard(booking: booking(), waiting: 1, onAnswer: (_) async {}),
            ),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/demande_$name.png'));
      });
    }
  }
}
