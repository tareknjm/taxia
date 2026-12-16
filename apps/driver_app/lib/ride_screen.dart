import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'driver_controller.dart';

class RideScreen extends StatelessWidget {
  const RideScreen({super.key, required this.driver});
  final DriverController driver;

  Future<void> _confirmClose(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clôturer la course ?'),
        content: const Text('Les clients ne verront plus votre taxi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Continuer la course')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Clôturer')),
        ],
      ),
    );
    if (yes == true) await driver.close();
  }

  @override
  Widget build(BuildContext context) {
    // Relu chaque seconde : une demande disparaît dès que son délai est écoulé.
    return EverySecond(builder: (context) {
      // La course peut se fermer entre deux secondes.
      if (driver.ride == null) return const SizedBox.shrink();
      final requests = driver.requests;
      return Column(children: [
        _Seats(ride: driver.ride!),
        if (driver.gpsProblem != null)
          ListTile(
            tileColor: const Color(0xFFFBE9E7),
            title: Text(driver.gpsProblem!),
            trailing: TextButton(onPressed: driver.retryGps, child: const Text('Réessayer')),
          ),
        Expanded(
          child: TaxiMap(
            lines: [if (driver.line != null) driver.line!],
            markers: [
              for (final b in driver.bookings)
                if (b.state == 'on_board')
                  mapPin(b.dropoff, Icons.flag, TaxiColors.green, 'Dépose de ${b.clientName}')
                else
                  mapPin(b.pickup, Icons.person, TaxiColors.blue, 'Montée de ${b.clientName}'),
              if (driver.position != null)
                mapPin(driver.position!, Icons.local_taxi, TaxiColors.yellow, 'Votre taxi'),
            ],
          ),
        ),
        if (requests.isNotEmpty)
          RequestCard(
            booking: requests.first,
            waiting: requests.length - 1,
            onAnswer: (action) => driver.act(requests.first, action),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.45),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
              if (driver.groups.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Aucun groupe pour l’instant. Les demandes s’afficheront ici avec une alerte sonore.'),
                ),
              for (final b in driver.groups) GroupTile(booking: b, onAction: (a) => driver.act(b, a)),
              if (driver.groups.isEmpty)
                ActionButton('Clôturer la course', outlined: true, onPressed: () => _confirmClose(context)),
            ]),
          ),
      ]);
    });
  }
}

class _Seats extends StatelessWidget {
  const _Seats({required this.ride});
  final Ride ride;

  @override
  Widget build(BuildContext context) {
    Widget count(String label, int n) => Expanded(
          child: Column(children: [
            Text('$n', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.1)),
            Text(label, style: const TextStyle(color: TaxiColors.muted)),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        count('Libres', ride.free),
        count('Réservées', ride.committed),
        count('À bord', ride.onboard),
      ]),
    );
  }
}

/// Une demande à la fois, deux grands boutons distincts : décision en un geste.
class RequestCard extends StatelessWidget {
  const RequestCard({super.key, required this.booking, required this.waiting, required this.onAnswer});
  final Booking booking;
  final int waiting;
  final Future<void> Function(String action) onAnswer;

  @override
  Widget build(BuildContext context) {
    final left = booking.secondsLeft();
    return Material(
      color: TaxiColors.yellow,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, spacing: 12, children: [
          Row(children: [
            Expanded(
              child: Text(passengersText(booking.partySize),
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: TaxiColors.ink)),
            ),
            Text('$left s', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: TaxiColors.ink)),
          ]),
          LinearProgressIndicator(
              value: (left / 30).clamp(0, 1), minHeight: 8, color: TaxiColors.ink, backgroundColor: Colors.white54),
          Text(
            waiting == 0 ? booking.clientName : '${booking.clientName}, et $waiting autre${waiting > 1 ? 's' : ''} en attente',
            style: const TextStyle(fontSize: 18, color: TaxiColors.ink),
          ),
          Row(key: ValueKey(booking.id), spacing: 12, children: [
            Expanded(
                flex: 3,
                child: ActionButton('Refuser', color: TaxiColors.red, height: 76, onPressed: () => onAnswer('refuse'))),
            Expanded(
                flex: 4,
                child: ActionButton('Accepter', color: TaxiColors.green, height: 76, onPressed: () => onAnswer('accept'))),
          ]),
        ]),
      ),
    );
  }
}

class GroupTile extends StatelessWidget {
  const GroupTile({super.key, required this.booking, required this.onAction});
  final Booking booking;
  final Future<void> Function(String action) onAction;

  @override
  Widget build(BuildContext context) {
    final (action, label) = switch (booking.state) {
      'accepted' => ('approach', 'J’arrive'),
      'approaching' => ('board', 'Groupe à bord'),
      _ => ('drop', 'Groupe déposé'),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(spacing: 12, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${booking.clientName}, ${passengersText(booking.partySize)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('${bookingStateText(booking)} · ${booking.reference}', style: const TextStyle(color: TaxiColors.muted)),
          ]),
        ),
        ActionButton(label, key: ValueKey('${booking.id}-$action'), onPressed: () => onAction(action)),
      ]),
    );
  }
}
