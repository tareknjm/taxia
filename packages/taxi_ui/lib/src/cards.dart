import 'package:flutter/material.dart';

import 'buttons.dart';
import 'colors.dart';
import 'feedback.dart';
import 'tokens.dart';

/// Surface de base : fond, bordure fine, coins arrondis. Touchable si [onTap] est fourni.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(BlasaSpace.l)});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(BlasaRadii.xl);
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Plaque d'immatriculation : le client la compare à celle du taxi qui arrive.
class PlateTag extends StatelessWidget {
  const PlateTag(this.plate, {super.key});
  final String plate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: plate,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(color: c.text, width: 2),
            borderRadius: BorderRadius.circular(BlasaRadii.s),
          ),
          child: Text(plate,
              textDirection: TextDirection.ltr, // une plaque se lit toujours de gauche à droite
              style: Theme.of(context).textTheme.labelLarge?.copyWith(letterSpacing: 1.2)),
        ),
      ),
    );
  }
}

/// « ★ 4,5 (12) » ou « Nouveau » : un chauffeur sans note n'est pas un chauffeur mal noté.
class RatingBadge extends StatelessWidget {
  const RatingBadge({super.key, required this.rating, required this.count, required this.newLabel});

  final double? rating;
  final int count;
  final String newLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    if (rating == null) return StateChip(newLabel);
    final value = rating!.toStringAsFixed(1).replaceAll('.', ',');
    return Row(mainAxisSize: MainAxisSize.min, spacing: BlasaSpace.xs, children: [
      Icon(Icons.star_rounded, size: 20, color: c.warning),
      Text(value, style: text.labelMedium),
      Text('($count)', style: text.bodySmall),
    ]);
  }
}

/// Départ et arrivée reliés par une ligne : le motif du logo (une ligne et son arrêt).
class TripRoute extends StatelessWidget {
  const TripRoute({super.key, required this.from, required this.to});
  final String from, to;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: BlasaSpace.m, children: [
        SizedBox(
          width: 16,
          child: Column(children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: c.surface, border: Border.all(color: c.text, width: 3)),
            ),
            Expanded(child: Container(width: 3, color: c.text)),
            Container(
              width: 14,
              height: 14,
              decoration:
                  BoxDecoration(shape: BoxShape.circle, color: c.accent, border: Border.all(color: c.text, width: 2)),
            ),
          ]),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: BlasaSpace.l,
            children: [
              Text(from, style: text.titleMedium),
              Text(to, style: text.titleMedium),
            ],
          ),
        ),
      ]),
    );
  }
}

/// Un taxi proposé pour le trajet. Toutes les phrases arrivent déjà écrites et accordées.
class TaxiOptionCard extends StatelessWidget {
  const TaxiOptionCard({
    super.key,
    required this.etaText,
    required this.driverName,
    required this.vehicle,
    required this.rating,
    required this.ratingCount,
    required this.newLabel,
    required this.kindText,
    required this.seatsText,
    required this.requestLabel,
    required this.onRequest,
    this.direct = true,
  });

  /// « Arrive dans 5 min ».
  final String etaText, driverName, vehicle, newLabel, kindText, seatsText, requestLabel;
  final double? rating;
  final int ratingCount;
  final bool direct;
  final Future<void> Function() onRequest;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    return SurfaceCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: BlasaSpace.m, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: BlasaSpace.m, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(etaText, style: text.titleLarge),
              Text('$driverName · $vehicle', style: text.bodyMedium?.copyWith(color: c.muted)),
            ]),
          ),
          RatingBadge(rating: rating, count: ratingCount, newLabel: newLabel),
        ]),
        Wrap(spacing: BlasaSpace.s, runSpacing: BlasaSpace.s, children: [
          StateChip(kindText, tone: direct ? BlasaTone.success : BlasaTone.info),
          StateChip(seatsText),
        ]),
        BlasaButton(requestLabel, compact: true, onPressed: onRequest),
      ]),
    );
  }
}

/// Panneau qui remonte du bas de l'écran, avec sa poignée.
class BlasaSheet extends StatelessWidget {
  const BlasaSheet({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(BlasaRadii.xl)),
        border: Border(top: BorderSide(color: c.border)),
        boxShadow: const [BoxShadow(color: Color(0x1F0E2A47), blurRadius: 24, offset: Offset(0, -6))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(BlasaSpace.l, BlasaSpace.s, BlasaSpace.l, BlasaSpace.l),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: BlasaSpace.m),
                decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(BlasaRadii.pill)),
              ),
            ),
            child,
          ]),
        ),
      ),
    );
  }
}
