import 'dart:convert';

import 'package:blasa_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:taxi_core/taxi_core.dart';

Map<String, dynamic> user(String role) =>
    {'id': 'u-$role', 'email': '$role@x.ma', 'displayName': 'Salma', 'role': role, 'state': 'active'};

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('une seule application : à l’inscription, on choisit « Je voyage » ou « Je conduis »', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? sent;
    final api = TaxiApi(
      baseUrl: 'http://test',
      client: MockClient((r) async {
        sent = jsonDecode(r.body) as Map<String, dynamic>;
        return http.Response.bytes(utf8.encode(jsonEncode({'token': 't', 'user': user('driver')})), 201);
      }),
    );
    final session = Session(api);
    await tester.pumpWidget(TaxiApp(title: 'test', home: LoginScreen(session: session, title: 'Blasa')));
    expect(find.text('Je conduis'), findsNothing, reason: 'la connexion ne demande pas de rôle');

    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();
    expect(find.text('Je voyage'), findsOneWidget);
    await tester.tap(find.text('Je conduis'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).at(0), 'Salma');
    await tester.enterText(find.byType(TextFormField).at(1), 'salma@x.ma');
    await tester.enterText(find.byType(TextFormField).at(2), 'motdepasse');
    await tester.tap(find.text('Créer mon compte'));
    await tester.pumpAndSettle();
    expect(sent?['role'], 'driver');
    expect(session.user?.role, 'driver', reason: 'aucun compte n’est refusé : l’application sert tous les rôles');
  });

  testWidgets('un compte d’administration est renvoyé vers l’espace web, et peut se déconnecter', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'session_token': 't'});
    final session = Session(TaxiApi(
      baseUrl: 'http://test',
      client: MockClient((r) async => http.Response.bytes(utf8.encode(jsonEncode(user('admin'))), 200)),
    ));
    await tester.pumpWidget(BlasaApp(session: session));
    await tester.pumpAndSettle();
    expect(find.text('Compte d’administration'), findsOneWidget);
    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
  });
}
