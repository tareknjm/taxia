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
        title: Text(context.t('Annuler la réservation ?', 'إلغاء الحجز؟')),
        content: Text(context.t('Tes places seront rendues aux autres clients.', 'ستُعاد مقاعدك إلى الزبائن الآخرين.')),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          BlasaButton(context.t('Garder mes places', 'الاحتفاظ بمقاعدي'), onPressed: () => Navigator.pop(context, false)),
          BlasaButton(context.t('Annuler la réservation', 'إلغاء الحجز'), kind: BlasaButtonKind.dangerGhost, onPressed: () => Navigator.pop(context, true)),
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
          'pending' => context.ar
              ? ('تم إرسال الطلب', 'أمام ${b.driverName} ${b.secondsLeft()} ثانية للرد.')
              : ('Demande envoyée', '${b.driverName} a encore ${b.secondsLeft()} s pour répondre.'),
          'accepted' => (context.t('Places réservées', 'تم حجز المقاعد'), context.t('Rejoins ton point de départ.', 'توجّه إلى نقطة الانطلاق.')),
          'approaching' => (context.t('Ton taxi arrive', 'سيارتك قادمة'), context.t('Sois prêt à monter.', 'كن مستعدًا للركوب.')),
          'on_board' => (context.t('Bon trajet', 'رحلة سعيدة'), context.t('Tu règles en espèces, à bord.', 'تدفع نقدًا داخل السيارة.')),
          'dropped' => (context.t('Trajet terminé', 'انتهت الرحلة'), context.t('Comment s’est passé ton trajet avec ${b.driverName} ?', 'كيف كانت رحلتك مع ${b.driverName}؟')),
          'expired' => (context.t('Pas de réponse', 'لا رد'), context.t('${b.driverName} n’a pas répondu à temps. Tu peux choisir un autre taxi.', '${b.driverName} لم يرد في الوقت المناسب. يمكنك اختيار سيارة أخرى.')),
          'cancelled' => (context.t('Réservation annulée', 'أُلغي الحجز'), context.t('Tes places ont été rendues.', 'أُعيدت مقاعدك.')),
          _ when b.refusalReason == 'places_indisponibles' => (context.t('Plus de places', 'لا مقاعد'), context.t('Un autre groupe a pris les dernières places.', 'أخذت مجموعة أخرى آخر المقاعد.')),
          _ => (context.t('Demande refusée', 'رُفض الطلب'), context.t('${b.driverName} ne peut pas te prendre. Tu peux choisir un autre taxi.', '${b.driverName} لا يستطيع نقلك. يمكنك اختيار سيارة أخرى.')),
        };
        final cash = const {'accepted', 'approaching', 'on_board'}.contains(b.state);
        // Flexible : au-delà de la hauteur permise, le panneau défile au lieu de couper ses dernières lignes.
        return BlasaSheet(
          child: Flexible(
              child: ListView(shrinkWrap: true, children: [
            Text(title, style: text.headlineSmall),
            const SizedBox(height: 4),
            Text(detail, style: text.bodyLarge),
            if (client.taxi case final taxi?) _TaxiInfo(taxi),
            const SizedBox(height: 8),
            Text('${b.reference} · ${context.passengers(b.partySize)} · ${b.directionFor(context.ar)}', style: text.bodySmall),
            if (cash) ...[
              const SizedBox(height: 12),
              CashBanner(context.t('Tu paies en espèces au chauffeur, à bord.', 'تدفع نقدًا للسائق داخل السيارة.')),
            ],
            const SizedBox(height: 16),
            if (const {'pending', 'accepted', 'approaching'}.contains(b.state))
              ActionButton(context.t('Annuler la réservation', 'إلغاء الحجز'), kind: BlasaButtonKind.dangerGhost, onPressed: () => _confirmCancel(context)),
            if (b.state == 'dropped') ...[
              ActionButton(context.t('Noter le trajet', 'قيّم الرحلة'), onPressed: () async {
                if (await showReviewDialog(context, client.api, b.id)) client.dismissOutcome();
              }),
              BlasaButton(context.t('Plus tard', 'لاحقًا'), kind: BlasaButtonKind.ghost, onPressed: client.dismissOutcome),
            ] else if (!b.active)
              ActionButton(context.t('Choisir un autre taxi', 'اختيار سيارة أخرى'), onPressed: () async {
                client.dismissOutcome();
                if (client.canSearch) await client.search();
              }),
          ])),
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
            if (taxi.etaSec != null && !taxi.stale()) Text(context.t('Arrive dans ${context.duration(taxi.etaSec!)}', 'يصل خلال ${context.duration(taxi.etaSec!)}'), style: text.titleMedium),
            Text(taxi.vehicleModel, style: text.bodyMedium),
            Text(
              age == null
                  ? context.t('Position inconnue', 'الموقع غير معروف')
                  : context.t('Position d’il y a $age s${taxi.stale() ? ', ancienne' : ''}', 'الموقع منذ $age ثانية${taxi.stale() ? '، قديم' : ''}'),
              style: text.bodySmall?.copyWith(color: taxi.stale() ? c.dangerInk : c.muted),
            ),
          ]),
        ),
      ]),
    );
  }
}
