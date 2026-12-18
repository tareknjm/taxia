// Image de référence de l'offre de taxi, en clair, sombre, français et arabe.
// Refaire après un changement voulu : `flutter test --update-goldens test/golden_test.dart`.
import 'package:blasa_app/client/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taxi_core/taxi_core.dart';

TaxiOption option() => TaxiOption.fromJson({
      'rideId': 'r1', 'lineId': 'l1', 'label': 'Ligne', 'direction': 'A → B', 'driverName': 'Hassan',
      'vehicleModel': 'Dacia Lodgy', 'rating': 4.5, 'ratingCount': 12, 'etaSec': 300, 'detourSec': 0,
      'direct': true, 'freeSeats': 3, 'position': {'lon': -6.85, 'lat': 34},
    });

void main() {
  for (final lang in ['fr', 'ar']) {
    for (final dark in [false, true]) {
      final name = '${lang}_${dark ? 'sombre' : 'clair'}';
      testWidgets('offre de taxi : $name', (tester) async {
        tester.view.physicalSize = const Size(390, 360);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(lang),
          supportedLocales: const [Locale('fr'), Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: blasaTheme(brightness: dark ? Brightness.dark : Brightness.light, locale: Locale(lang), webFonts: false),
          home: Scaffold(
            body: Padding(padding: const EdgeInsets.all(blasaEdge), child: OptionTile(option: option(), onRequest: () async {})),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/offre_$name.png'));
      });
    }
  }
}
