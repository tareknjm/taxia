import 'dart:async';

import 'package:flutter/material.dart';

import 'colors.dart';
import 'tokens.dart';

enum BlasaButtonKind {
  /// L'action principale de l'écran : une seule par écran. Safran, texte foncé.
  primary,

  /// Fond neutre.
  secondary,

  /// Texte seul, en couleur secondaire.
  ghost,

  /// Annuler, signaler : rouge pâle, texte rouge.
  danger,

  /// Texte seul en rouge : annuler un trajet.
  dangerGhost,
}

/// Bouton Blasa.
///
/// - Hauteurs : principal 58, secondaire 52, discret 44 ; [height] pour « Accepter » (64) et
///   « Passer en ligne » (72). Jamais moins de 44.
/// - Pendant que [onPressed] s'exécute, le bouton affiche un indicateur et ignore les appuis suivants.
///   Les erreurs se traitent dans le rappel lui-même.
/// - `onPressed: null` désactive le bouton.
class BlasaButton extends StatefulWidget {
  const BlasaButton(
    this.label, {
    super.key,
    this.onPressed,
    this.kind = BlasaButtonKind.primary,
    this.icon,
    this.expand = true,
    this.compact = false,
    this.height,
  });

  final String label;
  final FutureOr<void> Function()? onPressed;
  final BlasaButtonKind kind;
  final IconData? icon;
  final bool expand, compact;

  /// Hauteur imposée (côté chauffeur : 64 et 72).
  final double? height;

  @override
  State<BlasaButton> createState() => _BlasaButtonState();
}

class _BlasaButtonState extends State<BlasaButton> {
  bool _busy = false, _pressed = false;

  Future<void> _tap() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null;

    final (Color bg, Color fg) = !enabled
        ? (c.raised, c.muted)
        : switch (widget.kind) {
            BlasaButtonKind.primary => (c.accent, c.onAccent),
            BlasaButtonKind.secondary => (c.raised, c.text),
            BlasaButtonKind.ghost => (Colors.transparent, c.muted),
            BlasaButtonKind.danger => (c.dangerBg, c.dangerInk),
            BlasaButtonKind.dangerGhost => (Colors.transparent, c.dangerInk),
          };

    final primary = widget.kind == BlasaButtonKind.primary;
    final ghosty = widget.kind == BlasaButtonKind.ghost || widget.kind == BlasaButtonKind.dangerGhost;
    final radius = BorderRadius.circular(primary ? BlasaRadii.button : BlasaRadii.l);
    final height = widget.height ??
        (ghosty
            ? BlasaTouch.ghost
            : primary
                ? (widget.compact ? BlasaTouch.secondary : BlasaTouch.primary)
                : BlasaTouch.secondary);
    final label = Theme.of(context).textTheme.labelLarge!;
    final style = primary ? label.copyWith(color: fg) : label.copyWith(color: fg, fontSize: 16, fontWeight: FontWeight.w600);

    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: BlasaMotion.of(context, BlasaMotion.fast),
      child: DecoratedBox(
        // Le bouton principal « flotte » : halo safran.
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: primary && enabled ? [BoxShadow(color: c.accent.withValues(alpha: 0.32), blurRadius: 22, offset: const Offset(0, 10))] : null,
        ),
        child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled && !_busy ? _tap : null,
          onHighlightChanged: (v) => setState(() => _pressed = v),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height, minWidth: BlasaTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: BlasaSpace.s,
                children: [
                  if (_busy)
                    SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
                  else if (widget.icon != null)
                    Icon(widget.icon, color: fg, size: 22),
                  Flexible(child: Text(widget.label, style: style, textAlign: TextAlign.center)),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Bouton rond à une icône. Le [tooltip] sert aussi de nom pour les lecteurs d'écran.
class BlasaIconButton extends StatelessWidget {
  const BlasaIconButton({super.key, required this.icon, required this.tooltip, this.onPressed, this.filled = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      constraints: const BoxConstraints(minWidth: BlasaTouch.round, minHeight: BlasaTouch.round),
      style: IconButton.styleFrom(
        foregroundColor: c.text,
        backgroundColor: filled ? c.surface : Colors.transparent,
        shadowColor: const Color(0x240D0E18),
        elevation: filled ? 3 : 0,
      ),
    );
  }
}
