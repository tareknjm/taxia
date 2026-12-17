import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'buttons.dart';
import 'colors.dart';
import 'tokens.dart';

enum BlasaTone { neutral, info, success, warning, danger }

(Color fg, Color bg, IconData icon) _tone(BlasaColors c, BlasaTone tone) => switch (tone) {
      BlasaTone.neutral => (c.muted, c.raised, Icons.circle),
      BlasaTone.info => (c.violet, c.violetSoft, Icons.info_outline_rounded),
      BlasaTone.success => (c.successInk, c.successBg, Icons.check_circle_outline_rounded),
      BlasaTone.warning => (c.warning, c.accentSoft, Icons.warning_amber_rounded),
      BlasaTone.danger => (c.dangerInk, c.dangerBg, Icons.error_outline_rounded),
    };

/// Message d'état en haut d'un écran : hors ligne, compte suspendu, taxi qui ne répond plus.
/// L'icône double la couleur : l'état se comprend sans la voir.
class StatusBanner extends StatelessWidget {
  const StatusBanner(
    this.message, {
    super.key,
    this.tone = BlasaTone.info,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final BlasaTone tone;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (fg, bg, defaultIcon) = _tone(c, tone);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(BlasaSpace.m),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(BlasaRadii.l)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: BlasaSpace.m, children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon ?? defaultIcon, color: fg)),
          // L'action passe sous le message : la ligne reste lisible quand le texte est agrandi.
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(message, style: Theme.of(context).textTheme.bodyMedium),
              if (actionLabel != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    foregroundColor: c.text,
                    minimumSize: const Size(BlasaTouch.min, BlasaTouch.min),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(actionLabel!,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(decoration: TextDecoration.underline)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Petite étiquette : sens du trajet, places libres, état d'une réservation.
class StateChip extends StatelessWidget {
  const StateChip(this.label, {super.key, this.tone = BlasaTone.neutral});
  final String label;
  final BlasaTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (fg, bg, _) = _tone(c, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(BlasaRadii.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, spacing: BlasaSpace.xs + 2, children: [
        if (tone != BlasaTone.neutral) Icon(Icons.circle, size: 8, color: fg),
        Flexible(child: Text(label, style: Theme.of(context).textTheme.labelMedium)),
      ]),
    );
  }
}

/// Zone grise qui pulse pendant un chargement ; immobile si les animations sont réduites.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 16, this.radius = BlasaRadii.s});
  final double? width;
  final double height, radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final box = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(color: context.colors.raised, borderRadius: BorderRadius.circular(widget.radius)),
    );
    return ExcludeSemantics(
      child: still ? box : FadeTransition(opacity: Tween(begin: 0.45, end: 1.0).animate(_controller), child: box),
    );
  }
}

/// Écran sans contenu : dit pourquoi et propose la suite.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.actionLabel, this.onAction});

  final IconData icon;
  final String title;
  final String? message, actionLabel;
  final Future<void> Function()? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(BlasaSpace.xl),
        child: Column(mainAxisSize: MainAxisSize.min, spacing: BlasaSpace.m, children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.raised),
            child: Icon(icon, size: 40, color: c.text),
          ),
          Text(title, style: text.titleLarge, textAlign: TextAlign.center),
          if (message != null) Text(message!, style: text.bodyLarge?.copyWith(color: c.muted), textAlign: TextAlign.center),
          if (actionLabel != null)
            Padding(
              padding: const EdgeInsets.only(top: BlasaSpace.s),
              child: BlasaButton(actionLabel!, expand: false, compact: true, onPressed: onAction),
            ),
        ]),
      ),
    );
  }
}

/// Compte à rebours d'une demande : un anneau qui se vide et le nombre de secondes en clair.
/// L'anneau avance en continu entre deux secondes, sauf si les animations sont réduites.
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.secondsLeft,
    required this.totalSeconds,
    required this.semanticLabel,
    this.size = 88,
    this.color,
    this.trackColor,
    this.secondsWord,
  });

  final int secondsLeft, totalSeconds;
  final String semanticLabel;
  final double size;
  final Color? color, trackColor;

  /// « secondes » : affiché sous le chiffre seulement si l'anneau fait au moins 120.
  final String? secondsWord;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final progress = (secondsLeft / totalSeconds).clamp(0.0, 1.0);
    final theme = Theme.of(context).textTheme;
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: progress),
            duration: BlasaMotion.of(context, const Duration(seconds: 1)),
            curve: Curves.linear,
            builder: (context, value, _) => CustomPaint(
              painter: _RingPainter(value, color ?? c.accent, trackColor ?? c.raised),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  // Le chiffre grandit avec l'anneau, pas avec la taille de texte du téléphone : il doit rester dans le cercle.
                  Text('$secondsLeft', textScaler: TextScaler.noScaling, style: theme.headlineSmall?.copyWith(fontSize: size * 0.3, height: 1)),
                  if (size >= 120 && secondsWord != null) Text(secondsWord!, style: theme.bodySmall),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress, this.color, this.track);
  final double progress;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc, 0, 2 * math.pi, false, paint..color = track);
    canvas.drawArc(arc, -math.pi / 2, 2 * math.pi * progress, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color || old.track != track;
}
