import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:taxi_ui/taxi_ui.dart';

import 'client_screens.dart';
import 'driver_screens.dart';
import 'proto.dart';

void main() => runApp(const PrototypeApp());

final allScreens = [...clientScreens, ...driverScreens];
final _byId = {for (final s in allScreens) s.id: s};

class PrototypeApp extends StatefulWidget {
  const PrototypeApp({super.key});

  @override
  State<PrototypeApp> createState() => _PrototypeAppState();
}

class _PrototypeAppState extends State<PrototypeApp> {
  bool arabic = false, dark = false, board = false, driver = false;

  /// Mode test : on ne voit que le téléphone, et chaque changement d'écran est daté dans un journal.
  bool testMode = false, facilitator = false;
  int _taps = 0;
  DateTime _lastTap = DateTime(2000);

  /// Trois touchers rapides dans le coin haut du cadre ouvrent le panneau de l'animateur.
  void cornerTap() {
    final now = DateTime.now();
    _taps = now.difference(_lastTap) < const Duration(milliseconds: 1200) ? _taps + 1 : 1;
    _lastTap = now;
    if (_taps >= 3) {
      _taps = 0;
      setState(() => facilitator = !facilitator);
    }
  }

  void closeFacilitator() => setState(() => facilitator = false);

  void copyLog() => Clipboard.setData(ClipboardData(text: 'secondes,evenement,ecran\n${log.join('\n')}'));

  final started = DateTime.now();
  final log = <String>[];

  void note(String what) => log.add('${DateTime.now().difference(started).inMilliseconds / 1000},$what');
  final stack = <String>['c.splash'];

  /// Lien direct : `#c.home?ar=1&dark=1` ouvre cet écran, en arabe et en sombre.
  @override
  void initState() {
    super.initState();
    final frag = Uri.base.fragment.replaceFirst('/', '');
    final q = frag.split('?');
    if (_byId.containsKey(q.first)) {
      stack
        ..clear()
        ..add(q.first);
      driver = q.first.startsWith('d.');
    }
    if (q.length > 1) {
      final p = Uri.splitQueryString(q[1]);
      arabic = p['ar'] == '1';
      dark = p['dark'] == '1';
      board = p['board'] == '1';
      testMode = p['test'] == '1';
    }
  }

  void go(String id) => setState(() {
        note('ecran,$id');
        final i = stack.indexOf(id);
        if (i >= 0) {
          stack.removeRange(i + 1, stack.length);
        } else {
          stack.add(id);
        }
      });

  void showBoard(bool v) => setState(() => board = v);

  void back() => setState(() {
        note('retour,${stack.last}');
        if (stack.length > 1) stack.removeLast();
      });

  void open(String id) => setState(() {
        note('ouvre,$id');
        driver = id.startsWith('d.');
        board = false;
        stack
          ..clear()
          ..add(id);
      });

  @override
  Widget build(BuildContext context) {
    final locale = Locale(arabic ? 'ar' : 'fr');
    return MaterialApp(
      title: 'Blasa · maquettes',
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: const [Locale('fr'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: blasaTheme(brightness: Brightness.light, locale: locale),
      darkTheme: blasaTheme(brightness: Brightness.dark, locale: locale),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: Proto(
        arabic: arabic,
        dark: dark,
        go: go,
        back: back,
        setArabic: (v) => setState(() => arabic = v),
        setDark: (v) => setState(() => dark = v),
        child: Builder(builder: (context) => _Shell(app: this)),
      ),
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.app});
  final _PrototypeAppState app;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final c = context.colors;
    if (app.testMode) {
      final current = _byId[app.stack.last]!;
      return Scaffold(
        backgroundColor: c.raised,
        body: SafeArea(
          child: Stack(children: [
            Padding(padding: const EdgeInsets.all(12), child: PhoneFrame(id: current.id, child: Builder(builder: current.build))),
            PositionedDirectional(top: 0, start: 0, width: 96, height: 48, child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: app.cornerTap)),
            if (app.facilitator) Center(child: _FacilitatorPanel(app: app, current: current)),
          ]),
        ),
      );
    }
    return Scaffold(
      backgroundColor: c.raised,
      body: SafeArea(
        child: Column(children: [
          _TopBar(app: app, wide: wide),
          Expanded(child: app.board ? _Board(app: app) : _Stage(app: app, wide: wide)),
        ]),
      ),
    );
  }
}

final _compact = SegmentedButton.styleFrom(visualDensity: VisualDensity.compact, textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600), padding: const EdgeInsets.symmetric(horizontal: 12));

class _TopBar extends StatelessWidget {
  const _TopBar({required this.app, required this.wide});
  final _PrototypeAppState app;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = Proto.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(spacing: 12, children: [
        const BlasaMark(height: 28),
        Text('Blasa · maquettes', style: Theme.of(context).textTheme.titleMedium),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: _compact,
          segments: [
            ButtonSegment(value: false, label: Text(context.t('Parcours', 'المسار'))),
            ButtonSegment(value: true, label: Text(context.t('Planche', 'اللوحة'))),
          ],
          selected: {app.board},
          onSelectionChanged: (v) => app.showBoard(v.first),
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: _compact,
          segments: [
            ButtonSegment(value: false, label: Text(context.t('Client', 'الزبون'))),
            ButtonSegment(value: true, label: Text(context.t('Chauffeur', 'السائق'))),
          ],
          selected: {app.driver},
          onSelectionChanged: (v) => app.open(v.first ? 'd.login' : 'c.splash'),
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: _compact,
          segments: const [ButtonSegment(value: false, label: Text('FR')), ButtonSegment(value: true, label: Text('عربي'))],
          selected: {p.arabic},
          onSelectionChanged: (v) => p.setArabic(v.first),
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: _compact,
          segments: [
            ButtonSegment(value: false, icon: const Icon(Icons.light_mode_outlined), tooltip: context.t('Clair', 'فاتح')),
            ButtonSegment(value: true, icon: const Icon(Icons.dark_mode_outlined), tooltip: context.t('Sombre', 'داكن')),
          ],
          selected: {p.dark},
          onSelectionChanged: (v) => p.setDark(v.first),
        ),
      ])),
    );
  }
}

/// Un téléphone de 390 × 844 qui se réduit pour tenir dans l'espace.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.id, required this.child, this.radius = 36});

  /// L'écran affiché : quand il change (ou la langue, ou le thème), le téléphone est reconstruit.
  final String id;
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) => FittedBox(
        child: Container(
          width: 390 + 16,
          height: 844 + 16,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(radius + 8)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(size: const Size(390, 844), padding: const EdgeInsets.only(top: 20, bottom: 12)),
              child: Navigator(
                key: ValueKey('$id|${Proto.of(context).arabic}|${Proto.of(context).dark}'),
                onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => child),
              ),
            ),
          ),
        ),
      );
}

class _Stage extends StatelessWidget {
  const _Stage({required this.app, required this.wide});
  final _PrototypeAppState app;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final current = _byId[app.stack.last]!;
    final list = app.driver ? driverScreens : clientScreens;
    final phone = Padding(
      padding: const EdgeInsets.all(12),
      child: PhoneFrame(id: current.id, child: Builder(builder: (context) => current.build(context))),
    );
    final side = _SidePanel(app: app, current: current, list: list);
    if (!wide) {
      return Column(children: [
        Expanded(child: phone),
        SizedBox(height: 56, child: _Events(app: app, current: current)),
      ]);
    }
    return Row(children: [
      SizedBox(width: 300, child: side),
      Expanded(child: phone),
      SizedBox(width: 300, child: _Events(app: app, current: current, vertical: true)),
    ]);
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({required this.app, required this.current, required this.list});
  final _PrototypeAppState app;
  final ProtoScreen current;
  final List<ProtoScreen> list;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final ar = context.arabic;
    String? group;
    final items = <Widget>[];
    for (final s in list) {
      final g = ar ? s.group.$2 : s.group.$1;
      if (g != group) {
        group = g;
        items.add(Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(g, style: text.labelMedium?.copyWith(color: c.muted))));
      }
      items.add(ListTile(
        dense: true,
        selected: s.id == current.id,
        selectedTileColor: c.surface,
        selectedColor: c.text,
        title: Text(ar ? s.title.$2 : s.title.$1),
        onTap: () => app.open(s.id),
      ));
    }
    return Material(color: c.background, child: ListView(children: items));
  }
}

class _Events extends StatelessWidget {
  const _Events({required this.app, required this.current, this.vertical = false});
  final _PrototypeAppState app;
  final ProtoScreen current;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final ar = context.arabic;
    final chips = [
      for (final e in current.next)
        ActionChip(
          avatar: const Icon(Icons.bolt_rounded, size: 18),
          label: Text(ar ? e.$2 : e.$1),
          onPressed: () => app.go(e.$3),
        ),
    ];
    if (!vertical) {
      return ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), children: [
        for (final ch in chips) Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ch),
      ]);
    }
    return Material(
      color: c.background,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Text(ar ? current.title.$2 : current.title.$1, style: text.titleMedium),
          Text(current.id, style: text.bodySmall?.copyWith(color: c.muted)),
          const Divider(),
          Text(context.t('Simuler un événement', 'محاكاة حدث'), style: text.labelMedium?.copyWith(color: c.muted)),
          if (chips.isEmpty) Text(context.t('Aucun : touchez les boutons de l\'écran.', 'لا يوجد: المس أزرار الشاشة.'), style: text.bodyMedium),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
          const Spacer(),
          OutlinedButton.icon(
            onPressed: () => app.open(app.driver ? 'd.login' : 'c.splash'),
            icon: const Icon(Icons.restart_alt_rounded),
            label: Text(context.t('Recommencer', 'إعادة البدء')),
          ),
        ]),
      ),
    );
  }
}

/// Tous les écrans côte à côte, par parcours : sert à relire, comparer et critiquer.
class _Board extends StatelessWidget {
  const _Board({required this.app});
  final _PrototypeAppState app;

  @override
  Widget build(BuildContext context) {
    final list = app.driver ? driverScreens : clientScreens;
    final ar = context.arabic;
    final text = Theme.of(context).textTheme;
    final children = <Widget>[];
    String? group;
    var batch = <ProtoScreen>[];
    void flush() {
      if (batch.isEmpty) return;
      children.add(Wrap(spacing: 20, runSpacing: 28, children: [for (final s in batch) _Tile(app: app, s: s)]));
      batch = [];
    }

    for (final s in list) {
      final g = ar ? s.group.$2 : s.group.$1;
      if (g != group) {
        flush();
        group = g;
        children.add(Padding(padding: const EdgeInsets.only(top: 24, bottom: 12), child: Text(g, style: text.headlineSmall)));
      }
      batch.add(s);
    }
    flush();
    return ListView(padding: const EdgeInsets.all(24), children: children);
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.app, required this.s});
  final _PrototypeAppState app;
  final ProtoScreen s;

  @override
  Widget build(BuildContext context) {
    final ar = context.arabic;
    return SizedBox(
      width: 260,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
        SizedBox(
          width: 260,
          height: 260 * 860 / 406,
          child: PhoneFrame(id: s.id, radius: 36, child: Builder(builder: (context) => s.build(context))),
        ),
        TextButton(
          onPressed: () => app.open(s.id),
          child: Text(ar ? s.title.$2 : s.title.$1, style: Theme.of(context).textTheme.titleSmall),
        ),
      ]),
    );
  }
}

/// Panneau de l'animateur : invisible pour la personne qui teste.
class _FacilitatorPanel extends StatelessWidget {
  const _FacilitatorPanel({required this.app, required this.current});
  final _PrototypeAppState app;
  final ProtoScreen current;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      elevation: 12,
      borderRadius: BorderRadius.circular(20),
      color: context.colors.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: 300,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
            Text('Animateur · ${current.id}', style: text.titleMedium),
            for (final e in current.next) FilledButton.tonal(onPressed: () => app.go(e.$3), child: Text(e.$1)),
            OutlinedButton(onPressed: () => app.note('tache_suivante,${current.id}'), child: const Text('Tâche suivante (marque le journal)')),
            OutlinedButton(onPressed: app.copyLog, child: Text('Copier le journal (${app.log.length} lignes)')),
            OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface), onPressed: () => app.open(app.driver ? 'd.login' : 'c.splash'), child: const Text('Recommencer')),
            TextButton(onPressed: app.closeFacilitator, child: const Text('Fermer')),
          ]),
        ),
      ),
    );
  }
}
