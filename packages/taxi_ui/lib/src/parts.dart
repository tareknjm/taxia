import 'package:flutter/material.dart';

import 'colors.dart';
import 'feedback.dart';
import 'tokens.dart';

/// Avatar rond violet avec les initiales.
class Avatar extends StatelessWidget {
  const Avatar(this.initial, {super.key, this.size = 52});
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: c.violet),
      child: Text(initial, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: c.onViolet, fontSize: size * 0.36)),
    );
  }
}

/// Le montant : toujours le texte le plus gros de l'écran quand il apparaît, avec « prix fixe ».
class HeroAmount extends StatelessWidget {
  const HeroAmount(this.amount, {super.key, this.caption, this.color, this.captionColor, this.size = 56});

  /// « 16 MAD ».
  final String amount;

  /// « Prix fixe, affiché avant ta demande ».
  final String? caption;
  final Color? color, captionColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(amount, style: text.displayLarge?.copyWith(fontSize: size, color: color ?? c.text)),
      if (caption != null) Text(caption!, style: text.bodyMedium?.copyWith(color: captionColor ?? c.muted)),
    ]);
  }
}

/// Bandeau « espèces » : revient aux moments clés pour rappeler qu'on paie à bord.
class CashBanner extends StatelessWidget {
  const CashBanner(this.message, {super.key, this.icon = Icons.payments_outlined});
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(BlasaRadii.l)),
      child: Row(spacing: 10, children: [
        Icon(icon, size: 22, color: c.warning),
        Expanded(child: Text(message, style: Theme.of(context).textTheme.labelMedium)),
      ]),
    );
  }
}

/// Bouton de sécurité : rond rouge, cerclé de la couleur du panneau, posé à portée de pouce.
class ShieldButton extends StatelessWidget {
  const ShieldButton({super.key, required this.tooltip, this.onPressed});
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Container(
          width: BlasaTouch.shield,
          height: BlasaTouch.shield,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.danger,
            border: Border.all(color: c.surface, width: 4),
            boxShadow: [BoxShadow(color: c.danger.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Icon(Icons.shield_outlined, color: c.onDanger, size: 28),
            ),
          ),
        ),
      ),
    );
  }
}

/// Étiquette de section : 12 px, majuscules, interlettrage large.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(text.toUpperCase(), style: Theme.of(context).textTheme.labelSmall),
      );
}

/// Bandeau d'état foncé : coupure de réseau, direction de navigation.
class DarkBanner extends StatelessWidget {
  const DarkBanner(this.message, {super.key, this.detail, this.icon, this.iconBox = false, this.tone});

  final String message;
  final String? detail;
  final IconData? icon;

  /// Icône dans une case safran (consigne de navigation).
  final bool iconBox;

  /// Teinte de l'icône (par défaut claire).
  final BlasaTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;
    final bg = light ? BlasaPalette.encre : c.raised;
    const fg = Color(0xFFF4F0E8);
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(BlasaRadii.l)),
        child: Row(spacing: 12, children: [
          if (icon != null)
            iconBox
                ? Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(BlasaRadii.m)),
                    child: Icon(icon, color: c.onAccent),
                  )
                : Icon(icon, color: tone == BlasaTone.warning ? c.accent : fg),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(message, style: text.titleMedium?.copyWith(color: fg)),
              if (detail != null) Text(detail!, style: text.bodySmall?.copyWith(color: const Color(0xFFC9C5D6))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Écran de résultat ou de panne : un pictogramme dans un grand cercle, un titre qui dit ce qui s'est
/// passé, une phrase qui rassure, puis l'action suivante. Toujours construit pareil.
class OutcomeView extends StatelessWidget {
  const OutcomeView({super.key, required this.icon, required this.title, this.message, this.tone = BlasaTone.neutral});

  final IconData icon;
  final String title;
  final String? message;
  final BlasaTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final (fg, bg) = switch (tone) {
      BlasaTone.success => (c.successInk, c.successBg),
      BlasaTone.warning => (c.warning, c.accentSoft),
      BlasaTone.danger => (c.dangerInk, c.dangerBg),
      BlasaTone.info => (c.violet, c.violetSoft),
      BlasaTone.neutral => (c.text, c.raised),
    };
    return Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
      Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
        child: Icon(icon, size: 52, color: fg),
      ),
      Text(title, style: text.headlineSmall, textAlign: TextAlign.center),
      if (message != null) Text(message!, style: text.bodyLarge?.copyWith(color: c.muted), textAlign: TextAlign.center),
    ]);
  }
}

/// Choix parmi quelques options (places, période) : la sélection est en fond foncé et texte clair,
/// jamais en safran, pour ne pas concurrencer l'action principale.
class SegmentChoice extends StatelessWidget {
  const SegmentChoice({super.key, required this.labels, required this.selected, required this.onChanged});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;
    final onSel = light ? c.background : c.background;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.raised, borderRadius: BorderRadius.circular(BlasaRadii.l)),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Semantics(
              button: true,
              selected: i == selected,
              child: GestureDetector(
                onTap: () => onChanged(i),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: BlasaMotion.of(context, BlasaMotion.fast),
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected ? c.text : Colors.transparent,
                    borderRadius: BorderRadius.circular(BlasaRadii.m),
                  ),
                  child: Text(labels[i],
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(color: i == selected ? onSel : c.text)),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Indicateur d'étapes : « Étape 2 sur 4 ».
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.step, required this.total});
  final int step, total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(spacing: 6, children: [
      for (var i = 1; i <= total; i++)
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(color: i <= step ? c.text : c.border, borderRadius: BorderRadius.circular(3)),
          ),
        ),
    ]);
  }
}

/// Texte de rappel en bas d'un formulaire.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.icon = Icons.info_outline_rounded});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
      Icon(icon, size: 18, color: c.muted),
      Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.muted))),
    ]);
  }
}
