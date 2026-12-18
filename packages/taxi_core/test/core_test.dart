import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

Json booking({String state = 'pending', int? secondsLeft = 30}) => {
      'id': 'b1', 'reference': 'GT-1', 'state': state, 'version': 1, 'partySize': 2, 'refusalReason': null,
      'direction': 'A → B', 'driverName': 'Hassan', 'clientName': 'Salma', 'reviewed': false,
      'createdAt': '2026-12-16T10:00:00Z', 'secondsLeft': secondsLeft,
      'pickup': {'lon': -6.85, 'lat': 34}, 'dropoff': {'lon': -6.85, 'lat': 33.95},
    };
Json taxi(int seq, {String bookingId = 'b1', int age = 0}) => {
      'bookingId': bookingId, 'rideId': 'r1', 'driverName': 'Hassan', 'vehicleModel': 'Lodgy', 'plate': 'X',
      'seq': seq, 'etaSec': 60, 'lon': -6.85, 'lat': 33.99, 'ageSec': age,
    };
http.Response json(Object body, int status) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  const a = LatLng(34, -6.85), b = LatLng(33.95, -6.85);

  test('une réponse perdue est redemandée avec le même commandId', () async {
    final ids = <String>[];
    final api = TaxiApi(
      baseUrl: 'http://test',
      retryDelay: Duration.zero,
      client: MockClient((r) async {
        ids.add(jsonDecode(r.body)['commandId'] as String);
        if (ids.length < 3) throw http.ClientException('coupure');
        return json(booking(), 201);
      }),
    );
    expect((await api.requestSeats('r1', a, b, 2)).reference, 'GT-1');
    expect(ids, hasLength(3));
    expect(ids.toSet(), hasLength(1));
    await api.act('b1', 'cancel').catchError((_) {});
    expect(ids.last, isNot(ids.first), reason: 'une nouvelle intention a son propre identifiant');
  });

  test('un refus du serveur n’est jamais rejoué', () async {
    var calls = 0;
    final api = TaxiApi(
      baseUrl: 'http://test',
      client: MockClient((_) async {
        calls++;
        return json({'statusCode': 409, 'message': 'places_indisponibles', 'error': 'Conflict'}, 409);
      }),
    );
    await expectLater(api.act('b1', 'accept'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'places_indisponibles')));
    expect(calls, 1);
  });

  test('une session expirée est signalée, un mauvais mot de passe non', () async {
    var expired = 0;
    final api = TaxiApi(baseUrl: 'http://test', client: MockClient((_) async => json({'message': 'x'}, 401)))
      ..onSessionExpired = () => expired++;
    await expectLater(api.login('a@b.c', 'x'), throwsA(isA<ApiException>()));
    expect(expired, 0);
    api.token = 'ancien';
    await expectLater(api.me(), throwsA(isA<ApiException>()));
    expect(expired, 1);
  });

  test('les pièces manquantes sont nommées', () {
    final e = ApiException(422, 'missing_documents', {'missing': ['carte_grise', 'assurance']});
    expect(errorText(e), 'Il manque : Carte grise, Assurance.');
  });

  test('le décompte part de la réception et s’arrête à zéro', () {
    final t = DateTime(2026);
    final pending = Booking.fromJson(booking(), receivedAt: t);
    expect(pending.secondsLeft(t.add(const Duration(seconds: 12))), 18);
    expect(pending.secondsLeft(t.add(const Duration(minutes: 2))), 0);
  });

  test('une position en retard ne remplace pas la dernière, et l’âge avance', () {
    final t = DateTime(2026);
    final shown = TaxiView.fromJson(taxi(5, age: 3), receivedAt: t);
    expect(TaxiView.fromJson(taxi(4)).supersedes(shown), isFalse);
    expect(TaxiView.fromJson(taxi(5)).supersedes(shown), isFalse);
    expect(TaxiView.fromJson(taxi(6)).supersedes(shown), isTrue);
    expect(TaxiView.fromJson(taxi(1, bookingId: 'b2')).supersedes(shown), isTrue);
    expect(shown.stale(t.add(const Duration(seconds: 10))), isFalse);
    expect(shown.ageSec(t.add(const Duration(seconds: 20))), 23);
    expect(shown.stale(t.add(const Duration(seconds: 20))), isTrue);
  });

  test('créneaux conseillés : lus tels quels, et toute panne donne « indisponible »', () async {
    final ok = TaxiApi(
      baseUrl: 'http://test',
      client: MockClient((r) async => json({
            'available': true,
            'origin': 'simulated',
            'slots': [
              {'lineId': 'l1', 'label': 'A', 'direction': 'A → B', 'hour': 8, 'expectedPax': 7.5},
            ],
          }, 200)),
    );
    final h = await ok.hotspots();
    expect(h.available, true);
    expect(h.origin, 'simulated');
    expect(h.slots.single.hour, 8);
    expect(h.slots.single.expectedPax, 7.5);

    for (final response in [json({'available': false}, 200), json({'message': 'x'}, 500)]) {
      final api = TaxiApi(baseUrl: 'http://test', client: MockClient((r) async => response));
      final none = await api.hotspots();
      expect(none.available, false);
      expect(none.slots, isEmpty);
    }
    final down = TaxiApi(baseUrl: 'http://test', client: MockClient((r) async => throw http.ClientException('off')));
    expect((await down.hotspots()).available, false);
  });

  testWidgets('sur un grand écran, l’application garde la taille d’un téléphone', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Size? seen;
    await tester.pumpWidget(TaxiApp(title: 't', home: Builder(builder: (context) {
      seen = MediaQuery.sizeOf(context);
      return const Scaffold(body: Text('Blasa'));
    })));
    expect(seen, const Size(PhoneFrame.width, PhoneFrame.maxHeight));
    expect(tester.getSize(find.byType(Scaffold)).width, lessThanOrEqualTo(PhoneFrame.width));

    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    expect(seen, const Size(390, 844), reason: 'sur un vrai téléphone, plein écran');
  });

  test('trop d’essais de connexion : le délai est dit en minutes, en français et en arabe', () {
    final e = ApiException(429, 'too_many_attempts', {'retryAfterS': 700});
    expect(errorText(e), 'Trop d’essais. Réessaie dans 12 minutes.');
    expect(errorText(e, ar: true), 'محاولات كثيرة. حاول مجددًا بعد 12 دقائق.');
    expect(errorText(ApiException(429, 'too_many_attempts', {'retryAfterS': 20})), 'Trop d’essais. Réessaie dans 1 minute.');
  });

  test('noms arabes : préférés en arabe, repli sur le français', () {
    final line = TaxiLine.fromJson({
      'id': 'l', 'cityId': 1, 'label': 'Ligne 7', 'labelAr': 'الخط 7', 'direction': 'A → B', 'directionAr': 'أ ← ب',
      'coordinates': [[-6.85, 34.0], [-6.85, 33.95]],
      'stops': [
        {'ord': 1, 'name': 'Gare', 'nameAr': 'المحطة', 'lon': -6.85, 'lat': 34.0},
        {'ord': 2, 'name': 'Centre', 'lon': -6.85, 'lat': 33.95},
      ],
    });
    expect(line.directionFor(true), 'أ ← ب');
    expect(line.directionFor(false), 'A → B');
    expect(line.labelFor(true), 'الخط 7');
    expect(line.stops[0].nameFor(true), 'المحطة');
    expect(line.stops[1].nameFor(true), 'Centre');
    final b = Booking.fromJson({...booking(), 'directionAr': 'ب ← أ'});
    expect(b.directionFor(true), 'ب ← أ');
    expect(Booking.fromJson(booking()).directionFor(true), 'A → B');
  });

  test('style de carte : le blanc devient sable, le noir devient encre ; sombre : le fond devient nuit', () {
    Color apply(List<double> m, Color c) {
      final p = [c.r * 255, c.g * 255, c.b * 255];
      double row(int r) => (m[r * 5] * p[0] + m[r * 5 + 1] * p[1] + m[r * 5 + 2] * p[2] + m[r * 5 + 4]).clamp(0, 255);
      return Color.fromARGB(255, row(0).round(), row(1).round(), row(2).round());
    }

    int near(int a, int b) => (a - b).abs();
    final light = tintMatrix(dark: BlasaPalette.encre, light: BlasaPalette.sable, mix: 1);
    final white = apply(light, Colors.white), black = apply(light, Colors.black);
    expect(near((white.r * 255).round(), (BlasaPalette.sable.r * 255).round()), lessThanOrEqualTo(1));
    expect(near((black.b * 255).round(), (BlasaPalette.encre.b * 255).round()), lessThanOrEqualTo(1));

    const nuit = BlasaPalette.nuit;
    final dark = tintMatrix(dark: nuit, light: const Color(0xFF8B8FB5), invert: true, mix: 1);
    final bg = apply(dark, Colors.white), ink = apply(dark, Colors.black);
    expect(near((bg.r * 255).round(), (nuit.r * 255).round()), lessThanOrEqualTo(1), reason: 'un fond clair devient nuit');
    expect(ink.b, greaterThan(bg.b), reason: 'le texte noir ressort en clair sur la nuit');

    // Mélange partiel : la couleur d'origine reste en partie (l'eau reste un peu bleue).
    final water = apply(tintMatrix(dark: BlasaPalette.encre, light: BlasaPalette.sable, mix: 0.7), const Color(0xFFAAD3DF));
    expect(water.b, greaterThan(water.r));
    expect(light.length, 20);
  });
}
