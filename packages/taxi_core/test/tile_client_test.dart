import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:taxi_core/taxi_core.dart';

/// Client HTTP qui compte ses fermetures.
class _CountingClient extends http.BaseClient {
  int closed = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async => http.StreamedResponse(const Stream.empty(), 404);

  @override
  void close() => closed++;
}

void main() {
  testWidgets('carte recréée : le client HTTP des tuiles reste ouvert', (tester) async {
    final client = _CountingClient();
    var created = 0;
    await http.runWithClient(() async {
      Widget app(Key key) => MaterialApp(theme: taxiTheme(), home: TaxiMap(key: key, lines: const [], markers: const []));
      await tester.pumpWidget(app(const ValueKey(1)));
      await tester.pumpWidget(app(const ValueKey(2)));
      await tester.pumpWidget(const SizedBox());
    }, () {
      created++;
      return client;
    });
    expect(created, 1, reason: 'un seul client pour toutes les cartes');
    expect(client.closed, 0, reason: "l'ancienne carte couperait les tuiles attendues par la nouvelle");
  });
}
