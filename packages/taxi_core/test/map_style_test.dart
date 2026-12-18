import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taxi_core/taxi_core.dart';

/// Couleurs typiques d'une tuile OpenStreetMap : sol, eau, parc, route, bâtiment, route principale, libellé.
const _osm = [
  Color(0xFFF2EFE9), Color(0xFFAAD3DF), Color(0xFFC8FACC), Color(0xFFFFFFFF),
  Color(0xFFD9D0C9), Color(0xFFF9B29C), Color(0xFF333333),
];

Widget _strip(bool dark) => ColorFiltered(
      colorFilter: blasaTileFilter(dark: dark),
      child: Row(children: [for (final c in _osm) Expanded(child: ColoredBox(color: c, child: const SizedBox(height: 90)))]),
    );

void main() {
  testWidgets('tuiles de carte aux couleurs Blasa, clair et sombre', (tester) async {
    tester.view.physicalSize = const Size(560, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Column(children: [
        Expanded(child: ColoredBox(color: Colors.white, child: Row(children: [for (final c in _osm) Expanded(child: ColoredBox(color: c, child: const SizedBox.expand()))]))),
        const SizedBox(height: 4),
        Expanded(child: _strip(false)),
        const SizedBox(height: 4),
        Expanded(child: _strip(true)),
      ]),
    ));
    await expectLater(find.byType(Column).first, matchesGoldenFile('goldens/tuiles_blasa.png'));
  });

  testWidgets('carte : les requêtes de tuiles ne sont pas annulées et les tuiles en erreur sont redemandées', (tester) async {
    // La carte est recréée quand les lignes arrivent : des requêtes annulées laissaient des tuiles vides pour de bon.
    await tester.pumpWidget(MaterialApp(theme: taxiTheme(), home: const TaxiMap(lines: [], markers: [])));
    final layer = tester.widget<TileLayer>(find.byType(TileLayer));
    expect((layer.tileProvider as NetworkTileProvider).abortObsoleteRequests, isFalse);
    expect(layer.evictErrorTileStrategy, EvictErrorTileStrategy.notVisibleRespectMargin);
  });
}
