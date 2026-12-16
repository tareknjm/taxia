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
        content: const Text('Vos places seront rendues aux autres clients.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Garder mes places')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Annuler la réservation')),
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
          'accepted' => ('Places réservées', 'Rejoignez votre point de départ.'),
          'approaching' => ('Votre taxi arrive', 'Soyez prêt à monter.'),
          'on_board' => ('Bon trajet', 'Le règlement se fait en espèces, à bord.'),
          'dropped' => ('Trajet terminé', 'Comment s’est passé votre trajet avec ${b.driverName} ?'),
          'expired' => ('Pas de réponse', '${b.driverName} n’a pas répondu à temps. Vous pouvez choisir un autre taxi.'),
          'cancelled' => ('Réservation annulée', 'Vos places ont été rendues.'),
          _ when b.refusalReason == 'places_indisponibles' => ('Plus de places', 'Un autre groupe a pris les dernières places.'),
          _ => ('Demande refusée', '${b.driverName} ne peut pas vous prendre. Vous pouvez choisir un autre taxi.'),
        };
        return ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
          Text(title, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(detail, style: text.bodyLarge),
          if (client.taxi case final taxi?) _TaxiInfo(taxi),
          const SizedBox(height: 8),
          Text('${b.reference} · ${passengersText(b.partySize)} · ${b.direction}',
              style: const TextStyle(color: TaxiColors.muted)),
          const SizedBox(height: 16),
          if (const {'pending', 'accepted', 'approaching'}.contains(b.state))
            ActionButton('Annuler la réservation',
                outlined: true, color: TaxiColors.red, onPressed: () => _confirmCancel(context)),
          if (b.state == 'dropped') ...[
            ActionButton('Noter le trajet', onPressed: () async {
              if (await showReviewDialog(context, client.api, b.id)) client.dismissOutcome();
            }),
            TextButton(onPressed: client.dismissOutcome, child: const Text('Plus tard')),
          ] else if (!b.active)
            ActionButton('Choisir un autre taxi', onPressed: () async {
              client.dismissOutcome();
              if (client.canSearch) await client.search();
            }),
        ]);
      });
}

class _TaxiInfo extends StatelessWidget {
  const _TaxiInfo(this.taxi);
  final TaxiView taxi;

  @override
  Widget build(BuildContext context) {
    final age = taxi.ageSec();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(spacing: 16, children: [
        // La plaque, pour reconnaître le bon taxi au bord de la route.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
              border: Border.all(color: TaxiColors.ink, width: 2), borderRadius: BorderRadius.circular(6)),
          child: Text(taxi.plate, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (taxi.etaSec != null && !taxi.stale())
              Text('Arrive dans ${durationText(taxi.etaSec!)}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(taxi.vehicleModel),
            Text(
              age == null ? 'Position inconnue' : 'Position d’il y a $age s${taxi.stale() ? ', ancienne' : ''}',
              style: TextStyle(color: taxi.stale() ? TaxiColors.red : TaxiColors.muted),
            ),
          ]),
        ),
      ]),
    );
  }
}
