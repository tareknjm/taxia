import 'package:flutter/material.dart';

import 'buttons.dart';
import 'colors.dart';
import 'tokens.dart';

/// Champ de saisie : libellé toujours visible au-dessus (jamais seulement un texte indicatif
/// qui disparaît), erreur avec icône (jamais la couleur seule).
class BlasaField extends StatelessWidget {
  const BlasaField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.error,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscureText = false,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.onChanged,
    this.prefixIcon,
    this.validator,
    this.autofocus = false,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint, helper, error;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscureText, enabled;
  final int maxLines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final IconData? prefixIcon;

  /// Validation dans un `Form` : le message s'affiche sous le champ, en rouge foncé.
  final FormFieldValidator<String>? validator;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    OutlineInputBorder border(Color color, [double width = 1.5]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(BlasaRadii.l),
          borderSide: BorderSide(color: color, width: width),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: BlasaSpace.s,
      children: [
        Text(label, style: text.labelMedium),
        TextFormField(
          controller: controller,
          validator: validator,
          autofocus: autofocus,
          enabled: enabled,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          maxLines: maxLines,
          maxLength: maxLength,
          onChanged: onChanged,
          style: text.bodyLarge,
          cursorColor: c.text,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: text.bodyLarge?.copyWith(color: c.muted),
            counterText: '',
            filled: true,
            fillColor: c.surface,
            prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, color: c.muted),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            enabledBorder: border(c.border),
            disabledBorder: border(c.border),
            // Le contour épais et sombre du focus se voit même en plein soleil.
            focusedBorder: border(c.text, 2),
            errorBorder: border(c.dangerInk, 2),
            focusedErrorBorder: border(c.dangerInk, 2),
            errorStyle: text.bodyMedium?.copyWith(color: c.dangerInk),
            errorMaxLines: 2,
            error: error == null
                ? null
                : Row(spacing: BlasaSpace.xs, children: [
                    Icon(Icons.error_outline, size: 18, color: c.dangerInk),
                    Expanded(child: Text(error!, style: text.bodyMedium?.copyWith(color: c.dangerInk))),
                  ]),
          ),
        ),
        if (helper != null && error == null) Text(helper!, style: text.bodySmall),
      ],
    );
  }
}

/// Nombre de passagers : de gros boutons, le nombre en grand, et autant de points que de places.
class SeatStepper extends StatelessWidget {
  const SeatStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    required this.decrementLabel,
    required this.incrementLabel,
    this.min = 1,
    this.max = 6,
  });

  final int value, min, max;
  final ValueChanged<int> onChanged;

  /// « 2 passagers » : l'unité, déjà accordée par l'appelant (français, arabe).
  final String label;
  final String decrementLabel, incrementLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: label,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: BlasaSpace.s,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: BlasaSpace.xl,
            children: [
              BlasaIconButton(
                icon: Icons.remove,
                tooltip: decrementLabel,
                filled: true,
                onPressed: value > min ? () => onChanged(value - 1) : null,
              ),
              ExcludeSemantics(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedSwitcher(
                    duration: BlasaMotion.of(context, BlasaMotion.fast),
                    transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                    child: Text('$value', key: ValueKey(value), style: text.displayMedium),
                  ),
                  Text(label, style: text.bodyMedium?.copyWith(color: c.muted)),
                ]),
              ),
              BlasaIconButton(
                icon: Icons.add,
                tooltip: incrementLabel,
                filled: true,
                onPressed: value < max ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
          ExcludeSemantics(
            child: Row(mainAxisSize: MainAxisSize.min, spacing: BlasaSpace.xs, children: [
              for (var i = 1; i <= max; i++)
                AnimatedContainer(
                  duration: BlasaMotion.of(context, BlasaMotion.normal),
                  curve: BlasaMotion.curve,
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i <= value ? c.text : Colors.transparent,
                    border: Border.all(color: i <= value ? c.text : c.border, width: 2),
                  ),
                ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Note de 1 à 5 à saisir : cinq cibles de 48, annoncée « 3 sur 5 ».
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.value, required this.onChanged, required this.starLabel});

  final int value;
  final ValueChanged<int> onChanged;

  /// « 3 sur 5 », déjà accordé par l'appelant.
  final String Function(int n) starLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (var n = 1; n <= 5; n++)
        IconButton(
          tooltip: starLabel(n),
          constraints: const BoxConstraints(minWidth: BlasaTouch.min, minHeight: BlasaTouch.min),
          iconSize: 36,
          onPressed: () => onChanged(n),
          icon: Icon(n <= value ? Icons.star_rounded : Icons.star_outline_rounded, color: n <= value ? c.accent : c.muted),
        ),
    ]);
  }
}
