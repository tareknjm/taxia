import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'driver_controller.dart';

class RideScreen extends StatelessWidget {
  const RideScreen({super.key, required this.driver});
  final DriverController driver;

  /// Les passagers de la rue doivent être descendus : le compteur repart à zéro.
  Future<void> _turnBack(BuildContext context) async {
    if (driver.walkIns > 0) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.t('Tout le monde est descendu ?', 'هل نزل الجميع؟')),
          content: Text(context.t('Le compteur de la rue repartira à zéro.', 'سيعود عداد ركاب الشارع إلى الصفر.')),
          actionsOverflowDirection: VerticalDirection.down,
          actions: [
            BlasaButton(context.t('Oui, repartir', 'نعم، انطلاق'), onPressed: () => Navigator.pop(context, true)),
            BlasaButton(context.t('Pas encore', 'ليس بعد'), kind: BlasaButtonKind.ghost, onPressed: () => Navigator.pop(context, false)),
          ],
        ),
      );
      if (yes != true) return;
    }
    await driver.turnBack();
  }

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
              fitPadding: const EdgeInsets.fromLTRB(48, 170, 48, 48), // le compteur de places couvre le haut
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
            Positioned(left: blasaEdge, right: blasaEdge, top: 12, child: SeatsCard(
                ride: driver.ride!,
                walkIns: driver.walkIns,
                free: driver.freeSeats,
                onWalkIns: (delta) => attempt(context, () => driver.addWalkIns(delta)),
              )),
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
                for (final b in driver.groups) GroupTile(
                    booking: b,
                    onAction: (a) => driver.act(b, a),
                    onAbandon: (reason) => driver.act(b, 'abandon', reason: reason),
                  ),
                if (driver.groups.isEmpty && driver.ride!.returnDirection != null) ...[
                  ActionButton(context.t('Repartir : ${driver.ride!.returnDirectionFor(false)}', 'العودة: ${driver.ride!.returnDirectionFor(true)}'),
                      icon: Icons.u_turn_left_rounded, kind: BlasaButtonKind.secondary, onPressed: () => _turnBack(context)),
                  const SizedBox(height: 8),
                ],
                if (driver.groups.isEmpty)
                  ActionButton(context.t('Clôturer la course', 'إنهاء الرحلة'), kind: BlasaButtonKind.dangerGhost, onPressed: () => _confirmClose(context)),
              ]),
            ),
          ),
      ]);
    });
  }
}

/// Places de la course. Le chauffeur y compte aussi les passagers pris dans la rue, sans l'application.
class SeatsCard extends StatelessWidget {
  const SeatsCard({super.key, required this.ride, required this.walkIns, required this.free, required this.onWalkIns});
  final Ride ride;
  final int walkIns, free;

  /// Reçoit l'écart : +1 à la montée, −1 à la descente.
  final ValueChanged<int> onWalkIns;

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
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          count(context.t('Libres', 'شاغرة'), free),
          count(context.t('Réservées', 'محجوزة'), ride.committed),
          count(context.t('À bord', 'على المتن'), ride.onboard + walkIns),
        ]),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
          child: Row(children: [
            Expanded(child: Text(context.t('Pris dans la rue', 'ركاب من الشارع'), style: text.bodyMedium)),
            BlasaIconButton(
              icon: Icons.remove,
              tooltip: context.t('Un passager de la rue est descendu', 'نزل راكب من الشارع'),
              onPressed: walkIns > 0 ? () => onWalkIns(-1) : null,
            ),
            SizedBox(width: 28, child: Text('$walkIns', textAlign: TextAlign.center, style: text.titleLarge)),
            BlasaIconButton(
              icon: Icons.add,
              tooltip: context.t('Un passager de la rue est monté', 'صعد راكب من الشارع'),
              onPressed: free > 0 ? () => onWalkIns(1) : null,
            ),
          ]),
        ),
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
  const GroupTile({super.key, required this.booking, required this.onAction, this.onAbandon});
  final Booking booking;
  final Future<void> Function(String action) onAction;

  /// Renoncer à ce groupe, avec un motif montré au client.
  final Future<void> Function(String reason)? onAbandon;

  Future<void> _confirmNoShow(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('${booking.clientName} n’est pas là ?', '${booking.clientName} غير موجود؟')),
        content: Text(context.t('Ses places seront libérées et son trajet annulé.', 'ستُحرَّر مقاعده وتُلغى رحلته.')),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          BlasaButton(context.t('Attendre encore', 'الانتظار أكثر'), onPressed: () => Navigator.pop(context, false)),
          BlasaButton(context.t('Repartir maintenant', 'المغادرة الآن'), kind: BlasaButtonKind.dangerGhost, onPressed: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (yes == true) await onAction('no_show');
  }

  Future<void> _chooseReason(BuildContext context) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('Pourquoi annuler ?', 'لماذا الإلغاء؟')),
        content: Text(context.t('${booking.clientName} verra le motif et pourra choisir un autre taxi.', 'سيرى ${booking.clientName} السبب ويمكنه اختيار سيارة أخرى.')),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          for (final (code, label) in [
            ('chauffeur_panne', context.t('Taxi en panne', 'السيارة معطلة')),
            ('chauffeur_plein', context.t('Plus de place', 'لا مكان')),
            ('chauffeur_autre', context.t('Autre raison', 'سبب آخر')),
          ])
            BlasaButton(label, kind: BlasaButtonKind.secondary, onPressed: () => Navigator.pop(context, code)),
          BlasaButton(context.t('Garder ce groupe', 'الاحتفاظ بالمجموعة'), kind: BlasaButtonKind.ghost, onPressed: () => Navigator.pop(context)),
        ],
      ),
    );
    if (reason != null) await onAbandon!(reason);
  }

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
        if (booking.waitLeft() case final left? when left > 0)
          Text(context.t('Tu es sur place. Attends encore ${context.clock(left)} avant de déclarer une absence.', 'أنت في المكان. انتظر ${context.clock(left)} قبل تسجيل الغياب.'), style: text.bodySmall)
        else if (booking.waitLeft() == 0)
          ActionButton(context.t('Passager absent', 'الراكب غائب'), kind: BlasaButtonKind.dangerGhost, onPressed: () => _confirmNoShow(context)),
        if (onAbandon != null && booking.state != 'on_board')
          ActionButton(context.t('Annuler ce groupe', 'إلغاء هذه المجموعة'), kind: BlasaButtonKind.ghost, onPressed: () => _chooseReason(context)),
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
