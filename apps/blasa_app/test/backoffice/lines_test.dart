import 'dart:convert';

import 'package:blasa_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:taxi_core/taxi_core.dart';

http.Response json(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status);

Map<String, dynamic> line(String id, {required bool published, String direction = 'Agdal → Hay Riad'}) => {
      'id': id, 'cityId': 1, 'label': 'Agdal – Hay Riad', 'direction': direction, 'labelAr': null, 'directionAr': null,
      'version': 1, 'published': published, 'lengthM': 4875,
      'coordinates': [[-6.849, 33.9985], [-6.872, 33.959]],
      'stops': [
        {'ord': 1, 'name': 'Agdal', 'nameAr': null, 'lon': -6.849, 'lat': 33.9985, 'progress': 0},
        {'ord': 2, 'name': 'Hay Riad', 'nameAr': null, 'lon': -6.872, 'lat': 33.959, 'progress': 1},
      ],
    };

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'session_token': 't'});
    // Le cache de tuiles de la carte demande un dossier ; les tuiles elles-mêmes ne se chargent pas en test.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => '.');
  });

  Future<Map<String, Object?>> open(WidgetTester tester, List<Map<String, dynamic>> lines) async {
    // Assez haut pour que la colonne de l'éditeur tienne sans défiler.
    tester.view.physicalSize = const Size(1440, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final posted = <String, Object?>{};
    final session = Session(TaxiApi(
      baseUrl: 'http://test',
      client: MockClient((r) async {
        final p = r.url.path;
        if (p == '/auth/me') return json({'id': 'u-a', 'email': 'a@x.ma', 'displayName': 'Nadia', 'role': 'admin', 'state': 'active'});
        if (p == '/dossiers') return json([]);
        if (p == '/cities') return json([{'id': 1, 'name': 'Rabat'}]);
        if (p == '/cities/1/lines') return json(lines);
        if (r.method == 'POST') {
          posted[p] = r.body.isEmpty ? null : jsonDecode(r.body);
          if (p == '/lines') return json(line('l-new', published: false), 201);
          if (p.endsWith('/reverse')) return json(line('l-rev', published: false, direction: 'Hay Riad → Agdal'), 201);
        }
        return json({});
      }),
    ));
    await tester.pumpWidget(BlasaApp(session: session));
    await settle(tester);
    await tester.tap(find.text('Lignes'));
    await settle(tester);
    return posted;
  }

  testWidgets('admin : tracer une ligne sur la carte, choisir deux arrêts, l’enregistrer en brouillon', (tester) async {
    final posted = await open(tester, [line('l1', published: true)]);
    await tester.tap(find.text('Nouvelle ligne'));
    await settle(tester);

    await tester.tap(find.text('Enregistrer en brouillon'));
    await settle(tester);
    expect(posted, isEmpty, reason: 'sans tracé, rien n’est envoyé');
    expect(find.text('Trace au moins deux points sur la carte.'), findsOneWidget);

    final map = tester.getRect(find.byType(FlutterMap));
    for (final at in [map.center + const Offset(-100, -100), map.center, map.center + const Offset(100, 120)]) {
      await tester.tapAt(at);
      await settle(tester);
    }
    expect(find.text('Points du tracé (3)'.toUpperCase()), findsOneWidget);

    await tester.tap(find.text('Point 1 · arrêt'));
    await tester.pump();
    await tester.tap(find.text('Point 3 · arrêt'));
    await tester.pump();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Océan – Souissi');
    await tester.enterText(fields.at(1), 'Océan → Souissi');
    await tester.enterText(fields.at(4), 'Océan');
    await tester.enterText(fields.at(6), 'Souissi');
    await tester.tap(find.text('Enregistrer en brouillon'));
    await settle(tester);

    final body = posted['/lines'] as Map<String, dynamic>;
    expect(body['cityId'], 1);
    expect(body['direction'], 'Océan → Souissi');
    expect(body.containsKey('labelAr'), isFalse, reason: 'un nom arabe vide n’est pas envoyé');
    expect((body['coordinates'] as List).length, 3);
    expect([for (final s in body['stops'] as List) s['name']], ['Océan', 'Souissi']);
    expect((body['stops'] as List).first['lon'], (body['coordinates'] as List).first[0], reason: 'un arrêt est un point du tracé');
    expect(find.text('Ligne enregistrée en brouillon.'), findsOneWidget);
  });

  testWidgets('admin : sens inverse proposé à partir du sens existant, puis publication du brouillon', (tester) async {
    final posted = await open(tester, [line('l1', published: true), line('l2', published: false)]);
    await tester.tap(find.text('Publiée'));
    await settle(tester);
    await tester.tap(find.text('Créer le sens inverse'));
    await settle(tester);
    expect(find.text('Hay Riad → Agdal'), findsOneWidget, reason: 'le sens retourné est proposé');
    await tester.tap(find.text('Créer'));
    await settle(tester);
    expect(posted['/lines/l1/reverse'], {'direction': 'Hay Riad → Agdal'});

    await tester.tap(find.text('Brouillon'));
    await settle(tester);
    await tester.tap(find.text('Publier'));
    await settle(tester);
    await tester.tap(find.text('Publier').last); // confirmation
    await settle(tester);
    expect(posted.keys, contains('/lines/l2/publish'));
  });
}
