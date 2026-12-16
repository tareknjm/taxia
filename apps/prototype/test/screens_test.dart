import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prototype/client_screens.dart';
import 'package:prototype/main.dart';
import 'package:prototype/driver_screens.dart';
import 'package:prototype/proto.dart';
import 'package:taxi_ui/taxi_ui.dart';

final all = [...clientScreens, ...driverScreens];
final ids = {for (final s in all) s.id};

Widget host(ProtoScreen s, {required bool ar, required bool dark, void Function(String)? onGo}) {
  final locale = Locale(ar ? 'ar' : 'fr');
  final brightness = dark ? Brightness.dark : Brightness.light;
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('fr'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: blasaTheme(brightness: brightness, locale: locale, webFonts: false),
    home: Proto(
      arabic: ar,
      dark: dark,
      go: (id) => onGo?.call(id),
      back: () {},
      setArabic: (_) {},
      setDark: (_) {},
      child: Builder(builder: s.build),
    ),
  );
}

void main() {
  test('identifiants uniques', () => expect(ids.length, all.length));

  test('chaque événement simulé et chaque écran cible existent', () {
    for (final s in all) {
      for (final e in s.next) {
        expect(ids, contains(e.$3), reason: '${s.id} → ${e.$3}');
      }
    }
  });

  for (final s in all) {
    for (final (ar, dark) in [(false, false), (true, true)]) {
      testWidgets('${s.id} ${ar ? 'ar' : 'fr'} ${dark ? 'sombre' : 'clair'} : s\'affiche sans débordement', (t) async {
        t.view.physicalSize = const Size(390 * 2, 844 * 2);
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        await t.pumpWidget(host(s, ar: ar, dark: dark));
        await t.pump(const Duration(milliseconds: 400));
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('chaque bouton principal mène à un écran qui existe', (t) async {
    t.view.physicalSize = const Size(390 * 2, 844 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    for (final s in all) {
      final targets = <String>[];
      await t.pumpWidget(host(s, ar: false, dark: false, onGo: targets.add));
      await t.pump(const Duration(milliseconds: 400));
      final n = find.byType(BlasaButton).evaluate().length;
      for (var i = 0; i < n; i++) {
        await t.pumpWidget(host(s, ar: false, dark: false, onGo: targets.add));
        await t.pump(const Duration(milliseconds: 400));
        final b = find.byType(BlasaButton).at(i);
        if (b.evaluate().isEmpty) continue;
        await t.ensureVisible(b);
        await t.tap(b, warnIfMissed: false);
        await t.pump(const Duration(milliseconds: 400));
      }
      for (final id in targets) {
        expect(ids, contains(id), reason: '${s.id} mène à « $id » qui n\'existe pas');
      }
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('la navigation change vraiment l\'écran du téléphone', (t) async {
    t.view.physicalSize = const Size(1400 * 2, 900 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(const PrototypeApp());
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Votre place, sur la ligne'), findsOneWidget);

    // Un toucher dans le téléphone fait avancer le parcours.
    await t.tap(find.text('Votre place, sur la ligne'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Choisissez votre langue\nاختر لغتك'), findsOneWidget);

    await t.tap(find.text('Accueil').first);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Choisir l\'arrivée'), findsWidgets);
    expect(find.text('Votre place, sur la ligne'), findsNothing);

    await t.tap(find.text('Taxis proposés').first);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Demander ma place'), findsWidgets);

    // Un événement simulé et la langue changent aussi l'écran.
    await t.tap(find.text('عربي'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('اطلب مقعدي'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });
}
