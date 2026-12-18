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
        title: Text(context.t('Clôturer la course ?', 'إنهاء الرحلة؟')),
        content: Text(context.t('Les clients ne verront plus ton taxi.', 'لن يرى الزبائن سيارتك بعد الآن.')),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          BlasaButton(context.t('Continuer la course', 'متابعة الرحلة'), onPressed: () => Navigator.pop(context, false)),
          BlasaButton(context.t('Clôturer', 'إنهاء'), kind: BlasaButtonKind.dangerGhost, onPressed: () => Navigator.pop(context, true)),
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
        if (driver.gpsProblem != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(blasaEdge, 8, blasaEdge, 0),
            child: StatusBanner(_gpsText(context, driver.gpsProblem!),
                tone: BlasaTone.danger, icon: Icons.location_off_rounded, actionLabel: context.t('Réessayer', 'إعادة المحاولة'), onAction: driver.retryGps),
          ),
        Expanded(
          child: Stack(children: [
            TaxiMap(
              lines: [if (driver.line != null) driver.line!],
              markers: [
                for (final b in driver.bookings)
                  if (b.state == 'on_board')
                    mapPin(b.dropoff, TaxiPin.dropoff, context.t('Dépose de ${b.clientName}', 'إنزال ${b.clientName}'))
                  else
                    mapPin(b.pickup, TaxiPin.pickup, context.t('Montée de ${b.clientName}', 'صعود ${b.clientName}')),
                if (driver.position != null) mapPin(driver.position!, TaxiPin.taxi, context.t('Ton taxi', 'سيارتك')),
              ],
            ),
            Positioned(left: blasaEdge, right: blasaEdge, top: 12, child: _Seats(ride: driver.ride!)),
          ]),
        ),
        if (requests.isNotEmpty)
          RequestCard(
            booking: requests.first,
            waiting: requests.length - 1,
            onAnswer: (action) => driver.act(requests.first, action),
          )
        else
          BlasaSheet(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.42),
              child: ListView(shrinkWrap: true, children: [
                if (driver.groups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(context.t('Aucun groupe pour l’instant. Les demandes s’afficheront ici avec une alerte sonore.', 'لا توجد مجموعات حاليًا. ستظهر الطلبات هنا مع تنبيه صوتي.'),
                        style: Theme.of(context).textTheme.bodyLarge),
                  ),
                for (final b in driver.groups) GroupTile(booking: b, onAction: (a) => driver.act(b, a)),
                if (driver.groups.isEmpty)
                  ActionButton(context.t('Clôturer la course', 'إنهاء الرحلة'), kind: BlasaButtonKind.dangerGhost, onPressed: () => _confirmClose(context)),
              ]),
            ),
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
    final text = Theme.of(context).textTheme;
    Widget count(String label, int n) => Expanded(
          child: Column(children: [
            Text('$n', style: text.headlineSmall),
            Text(label, style: text.bodySmall),
          ]),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(BlasaRadii.xl),
        boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Row(children: [count(context.t('Libres', 'شاغرة'), ride.free), count(context.t('Réservées', 'محجوزة'), ride.committed), count(context.t('À bord', 'على المتن'), ride.onboard)]),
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
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    return BlasaSheet(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, spacing: 14, children: [
        Row(spacing: 16, children: [
          CountdownRing(secondsLeft: left, totalSeconds: 30, size: 96, semanticLabel: context.t('Il reste $left secondes', 'بقيت $left ثانية')),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.passengers(booking.partySize), style: text.headlineSmall),
              Text(
                waiting == 0 ? booking.clientName : context.t('${booking.clientName}, et $waiting autre${waiting > 1 ? 's' : ''} en attente', '${booking.clientName}، و$waiting في الانتظار'),
                style: text.bodyLarge?.copyWith(color: c.muted),
              ),
            ]),
          ),
        ]),
        TripRoute(
          from: booking.directionFor(context.ar).split(RegExp(r'\s*[→←]\s*')).first,
          to: booking.directionFor(context.ar).split(RegExp(r'\s*[→←]\s*')).last,
        ),
        Row(key: ValueKey(booking.id), spacing: 12, children: [
          Expanded(
              flex: 3,
              child: ActionButton(context.t('Refuser', 'رفض'), kind: BlasaButtonKind.danger, height: BlasaTouch.accept, onPressed: () => onAnswer('refuse'))),
          Expanded(flex: 4, child: ActionButton(context.t('Accepter', 'قبول'), height: BlasaTouch.accept, onPressed: () => onAnswer('accept'))),
        ]),
      ]),
    );
  }
}

class GroupTile extends StatelessWidget {
  const GroupTile({super.key, required this.booking, required this.onAction});
  final Booking booking;
  final Future<void> Function(String action) onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (action, label) = switch (booking.state) {
      'accepted' => ('approach', context.t('J’arrive', 'أنا قادم')),
      'approaching' => ('board', context.t('Groupe à bord', 'المجموعة على المتن')),
      _ => ('drop', context.t('Groupe déposé', 'تم إنزال المجموعة')),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
        Row(spacing: 12, children: [
          Avatar(booking.clientName.isEmpty ? '?' : booking.clientName[0].toUpperCase(), size: 44),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${booking.clientName}, ${context.passengers(booking.partySize)}', style: text.titleMedium),
              Text('${context.stateOf(booking)} · ${booking.reference}', style: text.bodySmall),
            ]),
          ),
        ]),
        ActionButton(label, key: ValueKey('${booking.id}-$action'), onPressed: () => onAction(action)),
      ]),
    );
  }
}

/// Texte du problème de position : le code vient de la source GPS.
String _gpsText(BuildContext context, String code) => switch (code) {
      'service_off' => context.t('Active la localisation du téléphone.', 'فعّل تحديد الموقع في هاتفك.'),
      'denied' => context.t('Autorise la localisation : sans elle, aucun client ne voit ton taxi.', 'اسمح بالموقع: بدونه لن يرى أي زبون سيارتك.'),
      _ => context.t('Position indisponible.', 'الموقع غير متاح.'),
    };
