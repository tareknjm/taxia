import 'dart:async';

import 'package:flutter/material.dart';

import 'colors.dart';
import 'tokens.dart';

enum BlasaButtonKind {
  /// L'action principale de l'écran : une seule par écran.
  primary,
  secondary,
  ghost,
  danger,
}

/// Bouton Blasa.
///
/// - Hauteur 56 (48 en [compact]), jamais moins : une main qui tremble ou un gant doivent suffire.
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
  });

  final String label;
  final FutureOr<void> Function()? onPressed;
  final BlasaButtonKind kind;
  final IconData? icon;
  final bool expand, compact;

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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = widget.onPressed != null;

    final (Color bg, Color fg, BorderSide side) = !enabled
        ? (c.raised, c.muted, BorderSide.none)
        : switch (widget.kind) {
            BlasaButtonKind.primary => (c.accent, c.onAccent, BorderSide.none),
            BlasaButtonKind.secondary => (c.brand, c.onBrand, dark ? BorderSide(color: c.border) : BorderSide.none),
            BlasaButtonKind.ghost => (Colors.transparent, c.text, BorderSide(color: c.border, width: 1.5)),
            BlasaButtonKind.danger => (c.danger, Theme.of(context).colorScheme.onError, BorderSide.none),
          };

    final radius = BorderRadius.circular(BlasaRadii.l);
    final height = widget.compact ? BlasaTouch.min : BlasaTouch.button;
    final style = Theme.of(context).textTheme.labelLarge!.copyWith(color: fg);

    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: BlasaMotion.of(context, BlasaMotion.fast),
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: radius, side: side),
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
      constraints: const BoxConstraints(minWidth: BlasaTouch.min, minHeight: BlasaTouch.min),
      style: IconButton.styleFrom(
        foregroundColor: c.text,
        backgroundColor: filled ? c.surface : Colors.transparent,
        side: filled ? BorderSide(color: c.border) : null,
      ),
    );
  }
}
