import 'package:blasa_app/driver/open_ride_screen.dart';
import 'package:blasa_app/driver/position_source.dart';
import 'package:blasa_app/driver/ride_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

Booking booking(String state) => Booking.fromJson({
      'id': 'b1', 'reference': 'GT-1', 'state': state, 'version': 1, 'partySize': 2, 'refusalReason': null,
      'direction': 'A → B', 'driverName': 'Hassan', 'clientName': 'Salma', 'reviewed': false,
      'createdAt': '2026-12-16T10:00:00Z', 'secondsLeft': 25,
      'pickup': {'lon': -6.85, 'lat': 34}, 'dropoff': {'lon': -6.85, 'lat': 33.95},
    });

void main() {
  testWidgets('accepter se fait en un geste, et un double appui n’envoie qu’une décision', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: taxiTheme(),
      home: Scaffold(
        body: SingleChildScrollView(child: RequestCard(
          booking: booking('pending'),
          waiting: 0,
          onAnswer: (a) async {
            sent.add(a);
            await Future<void>.delayed(const Duration(milliseconds: 200));
          },
        )),
      ),
    ));
    expect(find.text('2 passagers'), findsOneWidget);
    expect(tester.getSize(find.widgetWithText(BlasaButton, 'Accepter')).height, greaterThanOrEqualTo(64));
    await tester.tap(find.text('Accepter'));
    await tester.pump();
    await tester.tap(find.text('Accepter'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(sent, ['accept']);
  });

  testWidgets('en arabe, la demande est traduite, de droite à gauche, sans débordement', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TaxiApp(
      title: 'test',
      locale: const Locale('ar'),
      home: Scaffold(
        body: SingleChildScrollView(child: RequestCard(booking: booking('pending'), waiting: 2, onAnswer: (_) async {})),
      ),
    ));
    await tester.pump();
    expect(find.text('راكبان'), findsOneWidget);
    expect(find.text('قبول'), findsOneWidget);
    expect(find.text('رفض'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('قبول'))), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chaque état propose la seule étape suivante', (tester) async {
    for (final (state, label, action) in [
      ('accepted', 'J’arrive', 'approach'),
      ('approaching', 'Groupe à bord', 'board'),
      ('on_board', 'Groupe déposé', 'drop'),
    ]) {
      String? sent;
      await tester.pumpWidget(MaterialApp(
          theme: taxiTheme(),
          home: Scaffold(body: GroupTile(booking: booking(state), onAction: (a) async => sent = a))));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(sent, action);
    }
  });

  test('la conduite simulée suit le tracé et s’arrête au terminus', () {
    const path = [LatLng(34, -6.85), LatLng(33.99, -6.85), LatLng(33.99, -6.84)];
    final drive = SimulatedDrive(path, metersPerFix: 600);
    expect(drive.latest().at, path.first);
    expect(drive.latest().at.latitude, closeTo(33.9946, 0.0005));
    expect(drive.latest().at.longitude, greaterThan(-6.85), reason: 'a tourné au coin');
    for (var i = 0; i < 10; i++) {
      drive.latest();
    }
    expect(drive.latest().at, path.last);
  });

  Future<void> showHotspots(WidgetTester tester, Hotspots h, {Locale locale = const Locale('fr')}) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TaxiApp(
      title: 'test',
      locale: locale,
      home: Scaffold(body: SingleChildScrollView(child: HotspotsCard(future: Future.value(h), onPick: (_) {}))),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('créneaux conseillés : lignes, heures, passagers attendus et origine simulée dite', (tester) async {
    await showHotspots(
      tester,
      Hotspots.fromJson({
        'available': true,
        'origin': 'simulated',
        'slots': [
          {'lineId': 'l1', 'label': 'A', 'direction': 'Gare → Centre', 'hour': 8, 'expectedPax': 7.4},
        ],
      }),
    );
    expect(find.text('CRÉNEAUX CONSEILLÉS'), findsOneWidget);
    expect(find.text('Gare → Centre'), findsOneWidget);
    expect(find.textContaining('8 h · environ 7 passagers'), findsOneWidget);
    expect(find.textContaining('données simulées'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('prévision indisponible : un bandeau, rien d’autre, en français comme en arabe', (tester) async {
    await showHotspots(tester, const Hotspots.unavailable());
    expect(find.text('Prévision indisponible'), findsOneWidget);
    expect(find.text('CRÉNEAUX CONSEILLÉS'), findsNothing);
    await showHotspots(tester, const Hotspots.unavailable(), locale: const Locale('ar'));
    expect(find.text('التوقعات غير متاحة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('créneaux conseillés : le nom arabe de la ligne en arabe, le français sinon', (tester) async {
    final h = Hotspots.fromJson({
      'available': true,
      'origin': 'real',
      'slots': [
        {'lineId': 'l1', 'label': 'Ligne 7', 'labelAr': 'الخط 7', 'direction': 'Agdal → Hay Riad', 'directionAr': 'أكدال ← حي الرياض', 'hour': 8, 'expectedPax': 4.0},
        {'lineId': 'l2', 'label': 'Ligne 3', 'direction': 'Centre → Océan', 'hour': 9, 'expectedPax': 3.0},
      ],
    });
    await showHotspots(tester, h, locale: const Locale('ar'));
    expect(find.text('أكدال ← حي الرياض'), findsOneWidget);
    expect(find.text('Centre → Océan'), findsOneWidget, reason: 'sans nom arabe, le français sert de repli');
    expect(find.text('Agdal → Hay Riad'), findsNothing);
    await showHotspots(tester, h);
    expect(find.text('Agdal → Hay Riad'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
