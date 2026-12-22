import 'dart:convert';

import 'package:blasa_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:taxi_core/taxi_core.dart';

Map<String, dynamic> user(String role) => {'id': 'u-$role', 'email': '$role@x.ma', 'displayName': 'Salma', 'role': role, 'state': 'active'};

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
    await tester.pumpWidget(
      TaxiApp(
        title: 'test',
        home: LoginScreen(session: session, title: 'Blasa'),
      ),
    );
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

  http.Response json(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  Map<String, dynamic> dossier(String state) => {
    'id': 'd1',
    'driverId': 'u-d',
    'driverName': 'Hassan',
    'state': state,
    'licenseNumber': 'P-1234',
    'decisionReason': null,
    'decidedAt': null,
    'vehicle': {'plate': '12345-A-6', 'model': 'Dacia Lodgy', 'maxSeats': 6},
    'documents': [
      for (final t in ['permis', 'carte_grise', 'agrement', 'assurance']) {'type': t, 'ref': 'REF-$t'},
    ],
    'history': [],
  };

  // Un bouton Blasa tourne tant que son action dure (ici, tant qu'une fenêtre est ouverte) :
  // on avance le temps au lieu d'attendre que tout soit immobile.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> wide(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('admin : back-office en pleine largeur, dossier approuvé depuis la file, puis déconnexion', (tester) async {
    await wide(tester);
    FlutterSecureStorage.setMockInitialValues({'session_token': 't'});
    final calls = <String>[];
    var decided = false;
    final session = Session(
      TaxiApi(
        baseUrl: 'http://test',
        client: MockClient((r) async {
          calls.add('${r.method} ${r.url.path}${r.url.hasQuery ? '?${r.url.query}' : ''}');
          if (r.url.path == '/auth/me') return json(user('admin'));
          if (r.url.path == '/dossiers') return json(decided ? [] : [dossier('submitted')]);
          if (r.url.path == '/dossiers/d1/decision') {
            decided = true;
            expect(jsonDecode(r.body), {'decision': 'approved'});
            return json({'id': 'd1', 'state': 'approved'});
          }
          return json({});
        }),
      ),
    );
    await tester.pumpWidget(BlasaApp(session: session));
    await settle(tester);

    expect(find.byType(PhoneFrame), findsNothing, reason: 'le back-office n’est pas dans le cadre téléphone');
    for (final rubrique in ['Dossiers', 'Lignes', 'Demande', 'Prévision']) {
      expect(find.text(rubrique), findsWidgets);
    }
    expect(find.text('Signalements'), findsNothing, reason: 'les signalements sont au support');
    expect(calls, contains('GET /dossiers?state=submitted'));

    await tester.tap(find.text('Hassan'));
    await settle(tester);
    expect(find.text('REF-permis'), findsOneWidget);
    await tester.tap(find.text('Approuver').last);
    await settle(tester);
    await tester.tap(find.text('Approuver').last); // confirmation
    await settle(tester);
    expect(decided, isTrue);
    expect(find.text('Dossier approuvé.'), findsOneWidget);
    expect(find.text('Hassan'), findsNothing, reason: 'la file est rechargée');

    await tester.tap(find.byTooltip('Se déconnecter'));
    await settle(tester);
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.byType(PhoneFrame), findsOneWidget, reason: 'déconnecté : retour au format téléphone');
  });

  testWidgets('admin : refuser un dossier exige un motif, envoyé au serveur', (tester) async {
    await wide(tester);
    FlutterSecureStorage.setMockInitialValues({'session_token': 't'});
    Object? body;
    final session = Session(
      TaxiApi(
        baseUrl: 'http://test',
        client: MockClient((r) async {
          if (r.url.path == '/auth/me') return json(user('admin'));
          if (r.url.path == '/dossiers') return json([dossier('submitted')]);
          if (r.url.path == '/dossiers/d1/decision') body = jsonDecode(r.body);
          return json({});
        }),
      ),
    );
    await tester.pumpWidget(BlasaApp(session: session));
    await settle(tester);
    await tester.tap(find.text('Hassan'));
    await settle(tester);
    await tester.tap(find.text('Refuser').last);
    await settle(tester);
    await tester.tap(find.text('Refuser').last);
    await settle(tester);
    expect(find.text('Au moins 5 caractères.'), findsOneWidget);
    expect(body, isNull, reason: 'sans motif, rien n’est envoyé');
    await tester.enterText(find.byType(TextFormField).last, 'Assurance expirée');
    await tester.tap(find.text('Refuser').last);
    await settle(tester);
    expect(body, {'decision': 'rejected', 'reason': 'Assurance expirée'});
  });

  testWidgets('support : seulement les signalements ; prise en charge puis clôture avec une décision', (tester) async {
    await wide(tester);
    FlutterSecureStorage.setMockInitialValues({'session_token': 't'});
    var state = 'open';
    final posted = <String, Object?>{};
    Map<String, dynamic> detail() => {
      'id': 'r1',
      'reference': 'SG-1',
      'reason': 'Le chauffeur roulait trop vite',
      'state': state,
      'decision': null,
      'createdAt': '2026-12-20T10:00:00Z',
      'decidedAt': null,
      'decidedBy': null,
      'agentId': state == 'open' ? null : 'u-support',
      'agentName': state == 'open' ? null : 'Salma',
      'booking': {
        'id': 'b1',
        'reference': 'GT-1',
        'state': 'dropped',
        'partySize': 2,
        'label': 'Agdal – Hay Riad',
        'direction': 'Agdal → Hay Riad',
        'createdAt': '2026-12-20T09:00:00Z',
      },
      'client': {'id': 'u-c', 'name': 'Amina', 'state': 'active'},
      'driver': {'id': 'u-d', 'name': 'Hassan', 'state': 'active', 'plate': '12345-A-6'},
      'timeline': [
        {
          'kind': 'request',
          'by': 'Amina',
          'result': {'state': 'pending'},
          'at': '2026-12-20T09:00:00Z',
        },
      ],
      'actions': [],
      'accountDecisions': [],
    };
    final session = Session(
      TaxiApi(
        baseUrl: 'http://test',
        client: MockClient((r) async {
          final p = r.url.path;
          if (p == '/auth/me') return json(user('support'));
          if (p == '/reports') {
            return json(
              r.url.queryParameters['state'] == state
                  ? [
                      {
                        'id': 'r1',
                        'reference': 'SG-1',
                        'bookingReference': 'GT-1',
                        'reason': 'Le chauffeur roulait trop vite',
                        'state': state,
                        'agentName': null,
                        'createdAt': '2026-12-20T10:00:00Z',
                      },
                    ]
                  : [],
            );
          }
          if (p == '/reports/r1') return json(detail());
          if (r.method == 'POST') {
            posted[p] = r.body.isEmpty ? null : jsonDecode(r.body);
            if (p.endsWith('/take')) state = 'in_review';
            if (p.endsWith('/close')) state = 'closed';
          }
          return json({});
        }),
      ),
    );
    await tester.pumpWidget(BlasaApp(session: session));
    await settle(tester);
    expect(find.text('Dossiers'), findsNothing);
    expect(find.text('Signalements'), findsWidgets);

    await tester.tap(find.text('SG-1 · GT-1'));
    await settle(tester);
    expect(find.text('Amina'), findsOneWidget);
    expect(find.text('Clore avec une décision'), findsNothing, reason: 'il faut d’abord prendre le signalement');
    await tester.tap(find.text('Prendre en charge'));
    await settle(tester);
    expect(posted.keys, contains('/reports/r1/take'));

    await tester.tap(find.text('Clore avec une décision'));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField).last, 'Avertissement envoyé au chauffeur');
    await tester.tap(find.text('Clore').last);
    await settle(tester);
    expect(posted['/reports/r1/close'], {'decision': 'Avertissement envoyé au chauffeur'});
  });
}
