import 'package:flutter/material.dart';
import 'package:taxi_ui/taxi_ui.dart';

/// Hauteur masquée en bas de la carte (par le panneau) : la ligne et les repères restent visibles.
class MapInset extends InheritedWidget {
  const MapInset(this.px, {super.key, required super.child});
  final double px;

  static double of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MapInset>()?.px ?? 0;

  @override
  bool updateShouldNotify(MapInset old) => px != old.px;
}

enum MarkKind { me, pickup, dropoff, taxi, stop }

class MapMark {
  const MapMark(this.kind, this.at, {this.label});

  /// Sur la ligne, à la position [t] (0 = départ, 1 = arrivée).
  MapMark.onLine(this.kind, double t, {this.label}) : at = MockMap.linePoint(t);

  final MarkKind kind;
  final Offset at; // fractions de la carte, de 0 à 1
  final String? label;
}

/// Carte dessinée : elle montre le style cible (fond sable ou nuit, rues discrètes, ligne du taxi
/// en trait épais, arrêts en points blancs) sans dépendre d'un fournisseur de tuiles.
class MockMap extends StatelessWidget {
  const MockMap({super.key, this.marks = const [], this.showLine = true, this.zoomed = false, this.traveled, this.stale = false});

  final List<MapMark> marks;
  final bool showLine;

  /// Plus proche : la ligne s'étire, pour les écrans de suivi.
  final bool zoomed;

  /// Partie déjà parcourue du trajet (de, à), dessinée à 25 % d'opacité.
  final (double from, double to)? traveled;

  /// Position du taxi trop ancienne : toute la carte passe en gris à 55 %.
  final bool stale;

  static const _line = [Offset(0.88, 0.14), Offset(0.70, 0.35), Offset(0.55, 0.55), Offset(0.38, 0.76), Offset(0.14, 0.97)];

  static Offset linePoint(double t) {
    final scaled = t.clamp(0.0, 1.0) * (_line.length - 1);
    final i = scaled.floor().clamp(0, _line.length - 2);
    return Offset.lerp(_line[i], _line[i + 1], scaled - i)!;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth, inset = MapInset.of(context).clamp(0.0, box.maxHeight * 0.7);
      final h = box.maxHeight - inset;
      final map = Stack(fit: StackFit.expand, children: [
        CustomPaint(painter: _MapPainter(dark: dark, showLine: showLine, zoomed: zoomed, inset: inset, traveled: traveled)),
        for (final m in marks) _pin(context, m, w, h),
      ]);
      return ClipRect(
        child: stale
            ? Opacity(
                opacity: 0.55,
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix(<double>[0.33, 0.33, 0.33, 0, 0, 0.33, 0.33, 0.33, 0, 0, 0.33, 0.33, 0.33, 0, 0, 0, 0, 0, 1, 0]),
                  child: map,
                ),
              )
            : map,
      );
    });
  }

  Widget _pin(BuildContext context, MapMark m, double w, double h) {
    final c = context.colors;
    final (double size, Widget child) = switch (m.kind) {
      MarkKind.me => (36.0, _Pulse(color: c.violet, child: Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: c.violet, border: Border.all(color: c.surface, width: 2.5))))),
      MarkKind.pickup => (
          20.0,
          Container(decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface, border: Border.all(color: c.text, width: 4))),
        ),
      MarkKind.dropoff => (
          30.0,
          Container(
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.violet, border: Border.all(color: c.surface, width: 3), boxShadow: const [BoxShadow(color: Color(0x330D0E18), blurRadius: 6, offset: Offset(0, 2))]),
            child: Center(child: Container(width: 9, height: 9, decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent))),
          ),
        ),
      MarkKind.taxi => (
          34.0,
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.accent,
              border: Border.all(color: BlasaPalette.encre, width: 2.5),
              boxShadow: const [BoxShadow(color: Color(0x330D0E18), blurRadius: 8, offset: Offset(0, 3))],
            ),
            child: const Icon(Icons.local_taxi_outlined, color: BlasaPalette.encre, size: 19),
          ),
        ),
      MarkKind.stop => (
          12.0,
          Container(decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: BlasaPalette.encre, width: 3))),
        ),
    };
    return Positioned(
      left: m.at.dx * w - size / 2,
      top: m.at.dy * h - size / 2,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (m.label != null)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(BlasaRadii.pill),
              boxShadow: const [BoxShadow(color: Color(0x290E2A47), blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: Text(m.label!, style: Theme.of(context).textTheme.labelMedium),
          ),
        SizedBox.square(dimension: size, child: child),
      ]),
    );
  }
}

/// Halo qui pulse sur 2 s (immobile si les animations sont réduites).
class _Pulse extends StatefulWidget {
  const _Pulse({required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final v = still ? 0.4 : _c.value;
        return Stack(alignment: Alignment.center, children: [
          Container(width: 14 + 22 * v, height: 14 + 22 * v, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: 0.28 * (1 - v)))),
          child!,
        ]);
      },
      child: widget.child,
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({required this.dark, required this.showLine, required this.zoomed, required this.inset, this.traveled});
  final bool dark, showLine, zoomed;
  final double inset;
  final (double, double)? traveled;

  @override
  void paint(Canvas canvas, Size s) {
    // Palette de la carte (charte).
    final road = dark ? const Color(0xFF23263B) : Colors.white;
    final block = dark ? const Color(0xFF1A1C2D) : const Color(0xFFE2D5BD);
    final park = dark ? const Color(0xFF162A20) : const Color(0xFFCFE3B8);
    final water = dark ? const Color(0xFF11263A) : const Color(0xFFB5DBEA);
    final ink = dark ? const Color(0xFFF4F0E8) : BlasaPalette.encre;

    Offset p(Offset f) => Offset(f.dx * s.width, f.dy * (s.height - inset));
    // Rues : le fond de rue est blanc ; les îlots sont posés dessus, séparés par une rue de 9 px.
    const cw = 76.0, ch = 62.0, gap = 9.0;
    canvas.drawRect(Offset.zero & s, Paint()..color = road);
    final blockPaint = Paint()..color = block;
    for (var y = -ch / 2; y < s.height; y += ch) {
      for (var x = -cw / 2; x < s.width; x += cw) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + gap / 2, y + gap / 2, cw - gap, ch - gap), const Radius.circular(7)), blockPaint);
      }
    }
    // Quelques avenues plus larges, par-dessus.
    final avenue = Paint()
      ..color = road
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, s.height * 0.36), Offset(s.width, s.height * 0.31), avenue);
    canvas.drawLine(Offset(s.width * 0.3, 0), Offset(s.width * 0.22, s.height), avenue);

    // Eau (en haut à gauche) et parcs.
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(s.width * 0.42, 0)
        ..quadraticBezierTo(s.width * 0.28, s.height * 0.1, 0, s.height * 0.17)
        ..close(),
      Paint()..color = water,
    );
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.width * 0.62, (s.height - inset) * 0.58, s.width * 0.3, (s.height - inset) * 0.14), const Radius.circular(18)), Paint()..color = park);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.width * 0.05, (s.height - inset) * 0.66, s.width * 0.2, (s.height - inset) * 0.1), const Radius.circular(16)), Paint()..color = park);

    if (!showLine) return;
    final pts = [for (final f in MockMap._line) p(f)];
    final w = zoomed ? 9.0 : 7.0;
    final full = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final q in pts.skip(1)) {
      full.lineTo(q.dx, q.dy);
    }
    Paint stroke(Color c, double width) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(full, stroke(ink, w));
    final tr = traveled;
    if (tr != null) {
      // Déjà parcouru : trait à 25 % par-dessus, recouvert d'un voile de la couleur de la rue.
      final a = MockMap.linePoint(tr.$1), b = MockMap.linePoint(tr.$2);
      final seg = Path()
        ..moveTo(p(a).dx, p(a).dy)
        ..lineTo(p(b).dx, p(b).dy);
      canvas.drawPath(seg, stroke(block, w + 3));
      canvas.drawPath(seg, stroke(ink.withValues(alpha: 0.25), w));
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.dark != dark || old.showLine != showLine || old.zoomed != zoomed || old.inset != inset || old.traveled != traveled;
}
