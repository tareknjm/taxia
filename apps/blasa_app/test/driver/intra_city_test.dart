// Règles intra-ville côté chauffeur et passager (docs/TRAJETS.md).
import 'dart:async';
import 'dart:convert';

import 'package:blasa_app/client/booking_panel.dart';
import 'package:blasa_app/client/client_controller.dart';
import 'package:blasa_app/driver/driver_controller.dart';
import 'package:blasa_app/driver/position_source.dart';
import 'package:blasa_app/driver/ride_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

Booking booking(String state, {int? waitLeft, String? reason}) => Booking.fromJson({
      'id': 'b1', 'reference': 'GT-1', 'state': state, 'version': 1, 'partySize': 2, 'refusalReason': reason,
      'direction': 'A → B', 'driverName': 'Hassan', 'clientName': 'Salma', 'reviewed': false,
      'createdAt': '2026-12-16T10:00:00Z', 'waitLeft': waitLeft,
      'pickup': {'lon': -6.85, 'lat': 34}, 'dropoff': {'lon': -6.85, 'lat': 33.95},
    });

Map<String, dynamic> ride({String id = 'r1', int walkIns = 0, String? back = 'B → A', String line = 'l1'}) => {
      'id': id, 'state': 'open', 'lineId': line, 'label': 'L', 'direction': 'A → B', 'capacity': 4,
      'committedSeats': 0, 'onboardSeats': 0, 'walkInSeats': walkIns, 'freeSeats': 4 - walkIns, 'lastSeq': 0,
      'returnDirection': back,
    };

class NoGps implements PositionSource {
  @override
  Future<void> start() async {}
  @override
  Fix? latest() => null;
  @override
  Future<void> stop() async {}
}

/// Chauffeur branché sur un faux serveur ; [answer] répond aux commandes, tout le reste est fixe.
DriverController driver(Future<http.Response> Function(http.Request) answer) {
  final api = TaxiApi(
    baseUrl: 'http://127.0.0.1:9',
    client: MockClient((r) async {
      if (r.method != 'GET') return answer(r);
      return switch (r.url.path) {
        '/rides/current' => ok(ride()),
        '/bookings/incoming' => ok([]),
        _ => http.Response('{"message":"dossier_not_found"}', 404),
      };
    }),
  )..token = 't';
  return DriverController(Session(api), source: (_) => NoGps());
}

http.Response ok(Object body) => http.Response.bytes(utf8.encode(jsonEncode(body)), 200);

Future<void> phone(WidgetTester tester, Widget child, {Locale locale = const Locale('fr'), Size size = const Size(360, 700)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(TaxiApp(title: 'test', locale: locale, home: Scaffold(body: child)));
  await tester.pump();
}

void main() {
  for (final lang in ['fr', 'ar']) {
    testWidgets('compteur de la rue ($lang) : bornes respectées, sans débordement', (tester) async {
      final asked = <int>[];
      Future<void> show(int walkIns) => phone(
            tester,
            SeatsCard(ride: Ride.fromJson(ride()), walkIns: walkIns, free: 4 - walkIns, onWalkIns: asked.add),
            locale: Locale(lang),
            size: const Size(320, 640),
          );
      await show(0);
      await tester.tap(find.byIcon(Icons.remove), warnIfMissed: false); // rien à retirer
      await tester.tap(find.byIcon(Icons.add));
      expect(asked, [1]);
      await show(4);
      await tester.tap(find.byIcon(Icons.add), warnIfMissed: false); // taxi plein
      await tester.tap(find.byIcon(Icons.remove));
      expect(asked, [1, -1]);
      expect(tester.takeException(), isNull);
    });
  }

  test('deux appuis rapides sur « + » comptent deux passagers', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final sent = <int>[];
    final gate = Completer<void>();
    final d = driver((r) async {
      final n = (jsonDecode(r.body) as Map)['count'] as int;
      sent.add(n);
      if (n == 1) await gate.future;
      return ok(ride(walkIns: n));
    });
    while (d.loading) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    final first = d.addWalkIns(1);
    final second = d.addWalkIns(1);
    expect([d.walkIns, d.freeSeats], [2, 2], reason: 'affiché sans attendre le serveur');
    gate.complete();
    await Future.wait([first, second]);
    expect(sent, [1, 2]);
    expect([d.walkIns, d.freeSeats, d.ride!.walkIns], [2, 2, 2]);
    await d.addWalkIns(3); // plus que 2 places
    await d.addWalkIns(-3);
    expect(sent, [1, 2], reason: 'hors bornes : rien n’est envoyé');
    d.dispose();
  });

  test('un refus du serveur ramène le vrai compte', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final d = driver((_) async => http.Response('{"message":"places_indisponibles"}', 409));
    while (d.loading) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await expectLater(d.addWalkIns(3), throwsA(isA<ApiException>()));
    expect([d.walkIns, d.freeSeats], [0, 4]);
    d.dispose();
  });

  test('demi-tour : la course affichée devient celle du retour', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final called = <String>[];
    final d = driver((r) async {
      called.add('${r.method} ${r.url.path}');
      return ok(ride(id: 'r2', line: 'l2', back: 'A → B'));
    });
    while (d.loading) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    await d.turnBack();
    expect(called, ['POST /rides/r1/turn-back']);
    expect([d.ride!.id, d.ride!.lineId], ['r2', 'l2']);
    d.dispose();
  });

  testWidgets('passager absent : proposé seulement après l’attente, avec confirmation', (tester) async {
    final sent = <String>[];
    Future<void> show(Booking b) => phone(tester, GroupTile(booking: b, onAction: (a) async => sent.add(a)));
    await show(booking('approaching'));
    expect(find.text('Passager absent'), findsNothing, reason: 'taxi pas encore arrivé');
    await show(booking('approaching', waitLeft: 95));
    expect(find.text('Passager absent'), findsNothing);
    expect(find.textContaining('1 min 3'), findsOneWidget);
    await show(booking('approaching', waitLeft: 0));
    await tester.tap(find.text('Passager absent'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(sent, isEmpty);
    await tester.tap(find.text('Repartir maintenant'));
    await tester.pumpAndSettle();
    expect(sent, ['no_show']);
  });

  testWidgets('annuler un groupe demande un motif ; impossible une fois à bord', (tester) async {
    final reasons = <String>[];
    Future<void> show(String state) => phone(
        tester, GroupTile(booking: booking(state), onAction: (_) async {}, onAbandon: (r) async => reasons.add(r)));
    await show('on_board');
    expect(find.text('Annuler ce groupe'), findsNothing);
    await show('accepted');
    await tester.tap(find.text('Annuler ce groupe'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Garder ce groupe'));
    await tester.pumpAndSettle();
    expect(reasons, isEmpty);
    await tester.tap(find.text('Annuler ce groupe'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Taxi en panne'));
    await tester.pumpAndSettle();
    expect(reasons, ['chauffeur_panne']);
  });

  for (final (state, wait, reason, fr, ar) in [
    ('approaching', 60, null, 'Ton taxi est là', 'سيارتك وصلت'),
    ('no_show', null, 'passager_absent', 'Ton taxi est reparti', 'غادرت سيارتك'),
    ('cancelled', null, 'chauffeur_panne', 'Le chauffeur a annulé', 'ألغى السائق'),
    ('cancelled', null, null, 'Réservation annulée', 'أُلغي الحجز'),
  ]) {
    testWidgets('le passager comprend ce qui se passe : $fr', (tester) async {
      for (final (lang, title) in [('fr', fr), ('ar', ar)]) {
        final api = TaxiApi(baseUrl: 'http://127.0.0.1:9', client: MockClient((_) async => ok([])))..token = 't';
        final client = ClientController(Session(api))..booking = booking(state, waitLeft: wait, reason: reason);
        await phone(tester, Column(children: [BookingPanel(client: client)]), locale: Locale(lang), size: const Size(320, 640));
        expect(find.text(title), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        client.dispose();
      }
      await tester.pump(const Duration(seconds: 30));
    });
  }

  testWidgets('taxi sur place : plus d’heure d’arrivée affichée', (tester) async {
    final api = TaxiApi(baseUrl: 'http://127.0.0.1:9', client: MockClient((_) async => ok([])))..token = 't';
    final taxi = TaxiView.fromJson({
      'bookingId': 'b1', 'rideId': 'r1', 'driverName': 'Hassan', 'vehicleModel': 'Dacia', 'plate': 'DEMO',
      'seq': 1, 'etaSec': 30, 'lon': -6.85, 'lat': 34, 'ageSec': 1,
    });
    for (final (wait, shown) in [(null, findsOneWidget), (60, findsNothing)]) {
      final client = ClientController(Session(api))
        ..booking = booking('accepted', waitLeft: wait)
        ..taxi = taxi;
      await phone(tester, Column(children: [BookingPanel(client: client)]));
      expect(find.textContaining('Arrive dans'), shown);
      await tester.pumpWidget(const SizedBox());
      client.dispose();
    }
    await tester.pump(const Duration(seconds: 30));
  });

  test('la conduite simulée attend le client à sa montée, puis repart', () {
    const path = [LatLng(34, -6.85), LatLng(33.99, -6.85)];
    var waiting = const [LatLng(33.997, -6.8495)]; // à 333 m du départ, un peu à côté de la ligne
    final drive = SimulatedDrive(path, waiting: () => waiting);
    for (var i = 0; i < 20; i++) {
      drive.latest();
    }
    expect(const Distance()(drive.latest().at, waiting.first), lessThan(100));
    waiting = const [];
    for (var i = 0; i < 30; i++) {
      drive.latest();
    }
    expect(drive.latest().at, path.last);
  });
}
