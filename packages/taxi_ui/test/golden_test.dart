// Tests « golden » : on compare l'image d'une planche de composants à une référence.
// Les images dépendent du système : elles sont faites sous Windows. Pour les refaire après
// un changement voulu : `flutter test --update-goldens test/golden_test.dart`.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taxi_ui/taxi_ui.dart';

Widget board(bool ar) {
  String t(String fr, String a) => ar ? a : fr;
  return Padding(
    padding: const EdgeInsets.all(blasaEdge),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      HeroAmount('16 MAD', caption: t('Prix fixe, affiché avant ta demande', 'سعر ثابت، معروض قبل طلبك')),
      CashBanner(t('Tu paies en espèces au chauffeur, à bord.', 'تدفع نقدًا للسائق داخل السيارة.')),
      BlasaButton(t('Demander', 'اطلب'), onPressed: () async {}),
      BlasaButton(t('Appeler', 'اتصال'), kind: BlasaButtonKind.secondary, icon: Icons.call_outlined, onPressed: () async {}),
      BlasaButton(t('Annuler la course', 'إلغاء الرحلة'), kind: BlasaButtonKind.dangerGhost, onPressed: () async {}),
      TripRoute(from: t('Agdal', 'أكدال'), to: t('Hay Riad', 'حي الرياض')),
      TaxiOptionCard(
        etaText: t('Arrive dans 5 min', 'يصل خلال 5 د'),
        driverName: t('Hassan', 'حسان'),
        vehicle: 'Dacia Lodgy',
        rating: 4.5,
        ratingCount: 12,
        newLabel: t('Nouveau', 'جديد'),
        kindText: t('Trajet direct', 'رحلة مباشرة'),
        seatsText: t('3 places libres', '3 مقاعد شاغرة'),
        requestLabel: t('Demander', 'اطلب'),
        onRequest: () async {},
      ),
      DarkBanner(t('200 m', '200 م'), detail: t('puis à droite, av. de France', 'ثم يمينًا، شارع فرنسا'), icon: Icons.arrow_forward_rounded, iconBox: true),
      StatusBanner(t('Position ancienne : le taxi ne répond plus.', 'موقع قديم: التاكسي لا يستجيب.'), tone: BlasaTone.danger),
      Row(spacing: 16, children: [
        const CountdownRing(secondsLeft: 12, totalSeconds: 15, size: 120, semanticLabel: '12', secondsWord: 'secondes'),
        const Avatar('S'),
        ShieldButton(tooltip: t('Sécurité', 'الأمان')),
      ]),
      SegmentChoice(labels: [t('Aujourd’hui', 'اليوم'), t('Cette semaine', 'هذا الأسبوع')], selected: 0, onChanged: (_) {}),
    ]),
  );
}

void main() {
  for (final ar in [false, true]) {
    for (final dark in [false, true]) {
      final name = '${ar ? 'ar' : 'fr'}_${dark ? 'sombre' : 'clair'}';
      testWidgets('planche de composants : $name', (tester) async {
        tester.view.physicalSize = const Size(390, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: Locale(ar ? 'ar' : 'fr'),
          theme: blasaTheme(brightness: dark ? Brightness.dark : Brightness.light, locale: Locale(ar ? 'ar' : 'fr'), webFonts: false),
          home: Directionality(
            textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(body: SingleChildScrollView(child: board(ar))),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);
        await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/planche_$name.png'));
      });
    }
  }
}
