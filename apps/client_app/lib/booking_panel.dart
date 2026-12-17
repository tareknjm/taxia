import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'client_controller.dart';
import 'feedback.dart';

class BookingPanel extends StatelessWidget {
  const BookingPanel({super.key, required this.client});
  final ClientController client;

  Future<void> _confirmCancel(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler la réservation ?'),
        content: const Text('Tes places seront rendues aux autres clients.'),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          BlasaButton('Garder mes places', onPressed: () => Navigator.pop(context, false)),
          BlasaButton('Annuler la réservation', kind: BlasaButtonKind.dangerGhost, onPressed: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (yes == true) await client.cancel();
  }

  @override
  Widget build(BuildContext context) => EverySecond(builder: (context) {
        final b = client.booking;
        if (b == null) return const SizedBox.shrink();
        final text = Theme.of(context).textTheme;
        final (title, detail) = switch (b.state) {
          'pending' => ('Demande envoyée', '${b.driverName} a encore ${b.secondsLeft()} s pour répondre.'),
          'accepted' => ('Places réservées', 'Rejoins ton point de départ.'),
          'approaching' => ('Ton taxi arrive', 'Sois prêt à monter.'),
          'on_board' => ('Bon trajet', 'Tu règles en espèces, à bord.'),
          'dropped' => ('Trajet terminé', 'Comment s’est passé ton trajet avec ${b.driverName} ?'),
          'expired' => ('Pas de réponse', '${b.driverName} n’a pas répondu à temps. Tu peux choisir un autre taxi.'),
          'cancelled' => ('Réservation annulée', 'Tes places ont été rendues.'),
          _ when b.refusalReason == 'places_indisponibles' => ('Plus de places', 'Un autre groupe a pris les dernières places.'),
          _ => ('Demande refusée', '${b.driverName} ne peut pas te prendre. Tu peux choisir un autre taxi.'),
        };
        final cash = const {'accepted', 'approaching', 'on_board'}.contains(b.state);
        return BlasaSheet(
          child: ListView(shrinkWrap: true, children: [
            Text(title, style: text.headlineSmall),
            const SizedBox(height: 4),
            Text(detail, style: text.bodyLarge),
            if (client.taxi case final taxi?) _TaxiInfo(taxi),
            const SizedBox(height: 8),
            Text('${b.reference} · ${passengersText(b.partySize)} · ${b.direction}', style: text.bodySmall),
            if (cash) ...[
              const SizedBox(height: 12),
              const CashBanner('Tu paies en espèces au chauffeur, à bord.'),
            ],
            const SizedBox(height: 16),
            if (const {'pending', 'accepted', 'approaching'}.contains(b.state))
              ActionButton('Annuler la réservation', kind: BlasaButtonKind.dangerGhost, onPressed: () => _confirmCancel(context)),
            if (b.state == 'dropped') ...[
              ActionButton('Noter le trajet', onPressed: () async {
                if (await showReviewDialog(context, client.api, b.id)) client.dismissOutcome();
              }),
              BlasaButton('Plus tard', kind: BlasaButtonKind.ghost, onPressed: client.dismissOutcome),
            ] else if (!b.active)
              ActionButton('Choisir un autre taxi', onPressed: () async {
                client.dismissOutcome();
                if (client.canSearch) await client.search();
              }),
          ]),
        );
      });
}

class _TaxiInfo extends StatelessWidget {
  const _TaxiInfo(this.taxi);
  final TaxiView taxi;

  @override
  Widget build(BuildContext context) {
    final age = taxi.ageSec();
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(spacing: 16, children: [
        // La plaque, pour reconnaître le bon taxi au bord de la route.
        PlateTag(taxi.plate),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (taxi.etaSec != null && !taxi.stale()) Text('Arrive dans ${durationText(taxi.etaSec!)}', style: text.titleMedium),
            Text(taxi.vehicleModel, style: text.bodyMedium),
            Text(
              age == null ? 'Position inconnue' : 'Position d’il y a $age s${taxi.stale() ? ', ancienne' : ''}',
              style: text.bodySmall?.copyWith(color: taxi.stale() ? c.dangerInk : c.muted),
            ),
          ]),
        ),
      ]),
    );
  }
}
