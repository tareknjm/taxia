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
  const MockMap({super.key, this.marks = const [], this.showLine = true, this.zoomed = false});

  final List<MapMark> marks;
  final bool showLine;

  /// Plus proche : la ligne s'étire, pour les écrans de suivi.
  final bool zoomed;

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
      return ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(painter: _MapPainter(dark: dark, showLine: showLine, zoomed: zoomed, inset: inset)),
          for (final m in marks) _pin(context, m, w, h),
        ]),
      );
    });
  }

  Widget _pin(BuildContext context, MapMark m, double w, double h) {
    final c = context.colors;
    final (double size, Widget child) = switch (m.kind) {
      MarkKind.me => (
          28.0,
          Container(
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.info.withValues(alpha: 0.25)),
            child: Center(
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(shape: BoxShape.circle, color: c.info, border: Border.all(color: Colors.white, width: 3)),
              ),
            ),
          ),
        ),
      MarkKind.pickup => (
          22.0,
          Container(decoration: BoxDecoration(shape: BoxShape.circle, color: c.surface, border: Border.all(color: c.text, width: 4))),
        ),
      MarkKind.dropoff => (
          24.0,
          Container(decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent, border: Border.all(color: c.text, width: 3))),
        ),
      MarkKind.taxi => (
          44.0,
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.accent,
              border: Border.all(color: BlasaPalette.nuit, width: 2.5),
              boxShadow: const [BoxShadow(color: Color(0x330E2A47), blurRadius: 8, offset: Offset(0, 3))],
            ),
            child: const Icon(Icons.local_taxi_rounded, color: BlasaPalette.nuit, size: 24),
          ),
        ),
      MarkKind.stop => (
          12.0,
          Container(decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: BlasaPalette.nuit, width: 3))),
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

class _MapPainter extends CustomPainter {
  _MapPainter({required this.dark, required this.showLine, required this.zoomed, required this.inset});
  final bool dark, showLine, zoomed;
  final double inset;

  @override
  void paint(Canvas canvas, Size s) {
    final bg = dark ? const Color(0xFF0D2033) : const Color(0xFFEFEBE1);
    final road = dark ? const Color(0xFF1A3550) : Colors.white;
    final park = dark ? const Color(0xFF12301F) : const Color(0xFFE0EAD7);
    final water = dark ? const Color(0xFF0F3047) : const Color(0xFFD3E3EE);
    final lineInk = dark ? const Color(0xFFF3F6F9) : BlasaPalette.nuit;
    final casing = dark ? const Color(0xFF0A1B2E) : Colors.white;

    Offset p(Offset f) => Offset(f.dx * s.width, f.dy * (s.height - inset));
    canvas.drawRect(Offset.zero & s, Paint()..color = bg);

    // Océan en haut à gauche, parc au milieu droit.
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(s.width * 0.42, 0)
        ..quadraticBezierTo(s.width * 0.28, s.height * 0.12, 0, s.height * 0.2)
        ..close(),
      Paint()..color = water,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s.width * 0.62, s.height * 0.52, s.width * 0.3, s.height * 0.16), const Radius.circular(24)),
      Paint()..color = park,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(s.width * 0.04, s.height * 0.58, s.width * 0.2, s.height * 0.12), const Radius.circular(20)),
      Paint()..color = park,
    );

    final minor = Paint()
      ..color = road
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final major = Paint()
      ..color = road
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    // Rues secondaires : une grille légèrement inclinée.
    for (var i = 0; i < 9; i++) {
      final x = s.width * (0.04 + i * 0.12);
      canvas.drawLine(Offset(x, 0), Offset(x - s.width * 0.1, s.height), minor);
    }
    for (var j = 0; j < 12; j++) {
      final y = s.height * (0.03 + j * 0.085);
      canvas.drawLine(Offset(0, y), Offset(s.width, y + s.height * 0.03), minor);
    }
    // Grands axes.
    canvas.drawLine(p(const Offset(0, 0.40)), p(const Offset(1, 0.46)), major);
    canvas.drawLine(p(const Offset(0.46, 0)), p(const Offset(0.30, 1)), major);
    canvas.drawPath(
      Path()
        ..moveTo(0, s.height * 0.86)
        ..quadraticBezierTo(s.width * 0.5, s.height * 0.72, s.width, s.height * 0.78),
      major..style = PaintingStyle.stroke,
    );

    if (!showLine) return;
    final path = Path()..moveTo(p(MockMap._line.first).dx, p(MockMap._line.first).dy);
    for (final f in MockMap._line.skip(1)) {
      path.lineTo(p(f).dx, p(f).dy);
    }
    final w = zoomed ? 9.0 : 6.0;
    canvas.drawPath(path, Paint()..color = casing..style = PaintingStyle.stroke..strokeWidth = w + 5..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round);
    canvas.drawPath(path, Paint()..color = lineInk..style = PaintingStyle.stroke..strokeWidth = w..strokeJoin = StrokeJoin.round..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.dark != dark || old.showLine != showLine || old.zoomed != zoomed || old.inset != inset;
}
