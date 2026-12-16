import 'package:flutter/material.dart';

import 'colors.dart';

/// Le symbole Blasa dessiné en code : même tracé que `docs/brand/logo/symbole.svg`.
class BlasaMark extends StatelessWidget {
  const BlasaMark({super.key, this.height = 32, this.color, this.dotColor});

  final double height;

  /// Couleur du trait ; par défaut la couleur du texte du thème.
  final Color? color;

  /// Couleur du point ; par défaut le safran.
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      image: true,
      label: 'Blasa',
      child: CustomPaint(
        size: Size(height * 56 / 52, height),
        painter: _MarkPainter(color ?? c.text, dotColor ?? c.accent),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.ink, this.dot);
  final Color ink, dot;

  @override
  void paint(Canvas canvas, Size size) {
    // Le dessin est défini dans une boîte de 56 × 52 dont l'origine est en (4, 12).
    canvas.scale(size.width / 56);
    canvas.translate(-4, -12);
    final bowl = Path()
      ..moveTo(10, 20)
      ..cubicTo(10, 34, 19, 40, 32, 40)
      ..cubicTo(45, 40, 54, 34, 54, 20);
    canvas.drawPath(
      bowl,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(32, 54), 6, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.ink != ink || old.dot != dot;
}
