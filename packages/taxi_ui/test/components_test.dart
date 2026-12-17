import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taxi_ui/taxi_ui.dart';

Widget host(Widget child, {Brightness brightness = Brightness.light, TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      theme: blasaTheme(brightness: brightness, webFonts: false),
      home: Directionality(textDirection: direction, child: Scaffold(body: SingleChildScrollView(child: child))),
    );

void main() {
  testWidgets('un appui pendant l\'exécution est ignoré, le bouton affiche un indicateur', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host(BlasaButton('Demander', onPressed: () async {
      calls++;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    })));
    await tester.tap(find.text('Demander'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(BlasaButton), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(calls, 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('un bouton désactivé ne réagit pas', (tester) async {
    await tester.pumpWidget(host(const BlasaButton('Demander')));
    await tester.tap(find.text('Demander'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('toutes les cibles tactiles font au moins 44 sur 44', (tester) async {
    await tester.pumpWidget(host(Column(children: [
      const BlasaButton('Principal'),
      const BlasaButton('Compact', compact: true),
      SeatStepper(
        value: 2,
        onChanged: (_) {},
        label: '2 passagers',
        decrementLabel: 'Moins',
        incrementLabel: 'Plus',
      ),
      RatingStars(value: 3, onChanged: (_) {}, starLabel: (n) => '$n sur 5'),
    ])));
    final targets = [
      ...find.byType(BlasaButton).evaluate(),
      ...find.byType(IconButton).evaluate(),
    ];
    expect(targets, isNotEmpty);
    for (final e in targets) {
      final size = tester.getSize(find.byWidget(e.widget).first);
      expect(size.height, greaterThanOrEqualTo(44), reason: '${e.widget.runtimeType} ${size.height}');
      expect(size.width, greaterThanOrEqualTo(44), reason: '${e.widget.runtimeType} ${size.width}');
    }
  });

  testWidgets('le sélecteur de places respecte ses bornes', (tester) async {
    var value = 1;
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, set) => SeatStepper(
        value: value,
        onChanged: (v) => set(() => value = v),
        label: '$value passager',
        decrementLabel: 'Moins',
        incrementLabel: 'Plus',
      ),
    )));
    await tester.tap(find.byTooltip('Moins'), warnIfMissed: false);
    expect(value, 1);
    for (var i = 0; i < 8; i++) {
      await tester.tap(find.byTooltip('Plus'));
      await tester.pump();
    }
    expect(value, 6);
  });

  for (final dark in [false, true]) {
    for (final rtl in [false, true]) {
      testWidgets('les composants tiennent sur 320 px, texte à 200 %, ${dark ? 'sombre' : 'clair'}, ${rtl ? 'RTL' : 'LTR'}',
          (tester) async {
        tester.view.physicalSize = const Size(320, 2600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(size: Size(320, 900), textScaler: TextScaler.linear(2)),
          child: host(
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(spacing: 12, children: [
                TaxiOptionCard(
                  etaText: 'Arrive dans 5 min',
                  driverName: 'Hassan',
                  vehicle: 'Dacia Lodgy',
                  rating: 4.5,
                  ratingCount: 12,
                  newLabel: 'Nouveau',
                  kindText: 'Trajet direct',
                  seatsText: '4 places libres',
                  requestLabel: 'Demander',
                  onRequest: () async {},
                ),
                const TripRoute(from: 'Agdal', to: 'Hay Riad'),
                const StatusBanner('Hors ligne. Reconnexion en cours…', tone: BlasaTone.warning, actionLabel: 'Réessayer'),
                const PlateTag('12345-A-1'),
                const EmptyState(icon: Icons.local_taxi, title: 'Aucun taxi', message: 'Réessayez dans quelques minutes.'),
                const CountdownRing(secondsLeft: 20, totalSeconds: 30, semanticLabel: '20 secondes'),
                const HeroAmount('16 MAD', caption: 'Prix fixe, affiché avant ta demande'),
                const CashBanner('À encaisser à l\'arrivée : 16 MAD en espèces'),
                const DarkBanner('200 m', detail: 'puis à droite, avenue de France', icon: Icons.arrow_forward_rounded, iconBox: true),
                const OutcomeView(icon: Icons.wifi_off_rounded, title: 'Tu es hors ligne', message: 'Ta place et ton prix restent les mêmes.', tone: BlasaTone.warning),
                SegmentChoice(labels: const ['Aujourd\'hui', 'Cette semaine'], selected: 0, onChanged: (_) {}),
                const Row(spacing: 12, children: [Avatar('S'), Expanded(child: SectionLabel('Dernières courses'))]),
                const BlasaButton('Se mettre en ligne', height: 72),
              ]),
            ),
            brightness: dark ? Brightness.dark : Brightness.light,
            direction: rtl ? TextDirection.rtl : TextDirection.ltr,
          ),
        ));
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('animations réduites : le compte à rebours et les squelettes restent immobiles', (tester) async {
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: host(const Column(children: [Skeleton(width: 100), CountdownRing(secondsLeft: 5, totalSeconds: 30, semanticLabel: '5')])),
    ));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
