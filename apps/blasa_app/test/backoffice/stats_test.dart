import 'dart:convert';

import 'package:blasa_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:taxi_core/taxi_core.dart';

http.Response json(Object body) => http.Response.bytes(utf8.encode(jsonEncode(body)), 200);

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('admin : demande par source, prévision calculée et lignes sans historique signalées', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    FlutterSecureStorage.setMockInitialValues({'session_token': 't'});
    final calls = <String>[];
    Object? computeBody;
    final session = Session(TaxiApi(
      baseUrl: 'http://test',
      client: MockClient((r) async {
        final p = r.url.path;
        calls.add('${r.method} $p ${r.url.queryParameters['source'] ?? ''}');
        if (p == '/auth/me') return json({'id': 'u-a', 'email': 'a@x.ma', 'displayName': 'Nadia', 'role': 'admin', 'state': 'active'});
        if (p == '/dossiers') return json([]);
        if (p == '/stats/demand') {
          return json({
            'source': r.url.queryParameters['source'],
            'rows': [
              {'lineId': 'l1', 'label': 'L', 'direction': 'Agdal → Hay Riad', 'date': '2026-12-21', 'hour': 8, 'requests': 3,
                'passengersRequested': 5, 'seatsAccepted': 4, 'passengersTransported': 4},
            ],
            'total': {'requests': 3, 'passengersRequested': 5, 'seatsAccepted': 4, 'passengersTransported': 4},
          });
        }
        if (p == '/forecasts' && r.method == 'GET') return json({'available': false, 'origin': null, 'modelVersion': 'v1', 'rows': []});
        if (p == '/forecasts/compute') {
          computeBody = jsonDecode(r.body);
          return json({'linesComputed': 0, 'minEvents': 20, 'skipped': [{'lineId': 'l1', 'label': 'Agdal – Hay Riad', 'observations': 7}]});
        }
        return json({});
      }),
    ));
    await tester.pumpWidget(BlasaApp(session: session));
    await settle(tester);

    await tester.tap(find.text('Demande').first);
    await settle(tester);
    expect(calls, contains('GET /stats/demand real'), reason: 'par défaut, seules les vraies demandes');
    expect(find.text('80 % de la demande'), findsOneWidget);
    expect(find.textContaining('Données simulées'), findsNothing);

    await tester.tap(find.text('Simulé'));
    await settle(tester);
    expect(calls, contains('GET /stats/demand simulated'));
    expect(find.textContaining('Données simulées'), findsOneWidget, reason: 'le simulé est dit en clair');

    await tester.tap(find.text('Prévision').first);
    await settle(tester);
    expect(find.text('Prévision indisponible'), findsOneWidget);
    await tester.tap(find.text('Calculer les 24 prochaines heures'));
    await settle(tester);
    expect(computeBody, {'source': 'real', 'horizonHours': 24});
    expect(find.textContaining('Données insuffisantes pour : Agdal – Hay Riad (7 demandes, il en faut 20)'), findsOneWidget);
  });
}
