import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'widgets.dart';

/// BF5 : traitement des signalements. Prendre en charge, noter, suspendre un compte, clore avec une décision.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.api, required this.me});
  final TaxiApi api;

  /// Identifiant de l'agent connecté : seul l'agent qui a pris le signalement peut agir dessus.
  final String me;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

const _states = ['open', 'in_review', 'closed'];

String reportStateText(BuildContext context, String state) => switch (state) {
  'open' => context.t('Nouveau', 'جديد'),
  'in_review' => context.t('En cours', 'قيد المعالجة'),
  _ => context.t('Clos', 'مغلق'),
};

/// État d'une réservation, en mots.
String bookingStateText(BuildContext context, String state) => switch (state) {
      'pending' => context.t('en attente', 'في الانتظار'),
      'accepted' => context.t('acceptée', 'مقبول'),
      'approaching' => context.t('taxi en approche', 'السيارة تقترب'),
      'on_board' => context.t('à bord', 'على متن السيارة'),
      'dropped' => context.t('déposé', 'تم الإنزال'),
      'refused' => context.t('refusée', 'مرفوض'),
      'expired' => context.t('expirée', 'منتهي'),
      'cancelled' => context.t('annulée', 'ملغى'),
      'no_show' => context.t('passager absent', 'راكب غائب'),
      _ => context.error(ApiException(409, state)),
    };

/// Commande de la chronologie, en mots.
String commandText(BuildContext context, String kind) => switch (kind) {
      'request' => context.t('demande', 'طلب'),
      'accept' => context.t('acceptation', 'قبول'),
      'refuse' => context.t('refus', 'رفض'),
      'approach' => context.t('approche', 'اقتراب'),
      'board' => context.t('embarquement', 'صعود'),
      'drop' => context.t('dépose', 'إنزال'),
      'cancel' => context.t('annulation', 'إلغاء'),
      'no_show' => context.t('passager absent', 'راكب غائب'),
      'abandon' => context.t('annulation par le chauffeur', 'إلغاء من السائق'),
      _ => kind,
    };

BlasaTone reportTone(String state) => switch (state) {
  'open' => BlasaTone.warning,
  'in_review' => BlasaTone.info,
  _ => BlasaTone.success,
};

class _ReportsPageState extends State<ReportsPage> {
  var _filter = 0;
  Future<List<ReportSummary>>? _future;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
    _future = widget.api.supportReports(_states[_filter]);
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        context.t('Signalements', 'البلاغات'),
        subtitle: context.t(
          'Prends un signalement en charge, consulte le trajet, puis clos-le avec ta décision.',
          'تكفّل ببلاغ، راجع الرحلة، ثم أغلقه بقرارك.',
        ),
        actions: [BlasaIconButton(icon: Icons.refresh_rounded, tooltip: context.t('Actualiser', 'تحديث'), onPressed: _load)],
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: BlasaSpace.xl),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
            width: 420,
            child: SegmentChoice(
              labels: [for (final s in _states) reportStateText(context, s)],
              selected: _filter,
              onChanged: (i) {
                _filter = i;
                _selected = null;
                _load();
              },
            ),
          ),
        ),
      ),
      const SizedBox(height: BlasaSpace.l),
      Divider(height: 1, color: context.colors.border),
      Expanded(
        child: AsyncView<List<ReportSummary>>(
          future: _future,
          onRetry: _load,
          builder: (context, list) => MasterDetail(
            emptyDetail: list.isEmpty
                ? context.t('Aucun signalement dans cet état.', 'لا يوجد بلاغ في هذه الحالة.')
                : context.t('Choisis un signalement dans la liste.', 'اختر بلاغًا من القائمة.'),
            list: list.isEmpty
                ? Center(
                    child: EmptyState(icon: Icons.verified_outlined, title: context.t('Rien ici', 'لا شيء هنا')),
                  )
                : ListView(
                    padding: const EdgeInsets.all(BlasaSpace.l),
                    children: [
                      for (final r in list)
                        SelectRow(
                          title: '${r.reference} · ${r.bookingReference}',
                          subtitle: r.reason,
                          meta: '${shortDate(r.createdAt)}${r.agentName == null ? '' : ' · ${r.agentName}'}',
                          chip: StateChip(reportStateText(context, r.state), tone: reportTone(r.state)),
                          selected: r.id == _selected,
                          onTap: () => setState(() => _selected = r.id),
                        ),
                    ],
                  ),
            detail: _selected == null
                ? null
                : _ReportDetailView(
                    key: ValueKey(_selected),
                    api: widget.api,
                    id: _selected!,
                    me: widget.me,
                    // Une action change l'état du signalement : la liste aussi est rechargée.
                    onChanged: () => setState(() {
                      _future = widget.api.supportReports(_states[_filter]);
                    }),
                  ),
          ),
        ),
      ),
    ],
  );
}

class _ReportDetailView extends StatefulWidget {
  const _ReportDetailView({super.key, required this.api, required this.id, required this.me, required this.onChanged});
  final TaxiApi api;
  final String id, me;
  final VoidCallback onChanged;

  @override
  State<_ReportDetailView> createState() => _ReportDetailViewState();
}

class _ReportDetailViewState extends State<_ReportDetailView> {
  late Future<ReportDetail> _future = widget.api.supportReport(widget.id);

  void _reload() => setState(() {
    _future = widget.api.supportReport(widget.id);
  });

  Future<void> _run(Future<void> Function() action, String message) async {
    final ok = await attempt(context, action);
    if (!ok || !mounted) return;
    done(context, message);
    _reload();
    widget.onChanged();
  }

  Future<void> _take(ReportDetail r) => _run(() => widget.api.takeReport(r.id), context.t('Signalement pris en charge.', 'تم التكفّل بالبلاغ.'));

  Future<void> _note(ReportDetail r) async {
    final note = await askText(
      context,
      title: context.t('Ajouter une note', 'إضافة ملاحظة'),
      label: context.t('Note interne', 'ملاحظة داخلية'),
      message: context.t('Visible par le support seulement.', 'يراها فريق الدعم فقط.'),
      confirm: context.t('Ajouter', 'إضافة'),
      minLength: 3,
    );
    if (note == null || !mounted) return;
    await _run(() => widget.api.noteReport(r.id, note), context.t('Note ajoutée.', 'أُضيفت الملاحظة.'));
  }

  Future<void> _suspend(ReportDetail r, String account) async {
    final who = account == 'client' ? r.client.name : r.driver.name;
    final reason = await askText(
      context,
      title: context.t('Suspendre $who', 'تعليق حساب $who'),
      message: context.t(
        'Le compte ne pourra plus réserver ni ouvrir de course. Ce qui est en cours peut se terminer.',
        'لن يتمكن الحساب من الحجز أو فتح رحلة. يمكن إنهاء ما هو جارٍ.',
      ),
      label: context.t('Motif', 'السبب'),
      confirm: context.t('Suspendre', 'تعليق'),
      danger: true,
    );
    if (reason == null || !mounted) return;
    await _run(() => widget.api.suspendFromReport(r.id, account: account, reason: reason), context.t('Compte suspendu.', 'تم تعليق الحساب.'));
  }

  Future<void> _reinstate(ReportParty p) async {
    final reason = await askText(
      context,
      title: context.t('Réactiver ${p.name}', 'إعادة تفعيل ${p.name}'),
      label: context.t('Motif', 'السبب'),
      confirm: context.t('Réactiver', 'إعادة التفعيل'),
    );
    if (reason == null || !mounted) return;
    await _run(() => widget.api.reinstateAccount(p.id, reason), context.t('Compte réactivé.', 'أُعيد تفعيل الحساب.'));
  }

  Future<void> _close(ReportDetail r) async {
    final decision = await askText(
      context,
      title: context.t('Clore ${r.reference}', 'إغلاق ${r.reference}'),
      message: context.t('La décision est envoyée au client qui a signalé.', 'يُرسل القرار إلى الزبون صاحب البلاغ.'),
      label: context.t('Décision', 'القرار'),
      confirm: context.t('Clore', 'إغلاق'),
    );
    if (decision == null || !mounted) return;
    await _run(() => widget.api.closeReport(r.id, decision), context.t('Signalement clos.', 'أُغلق البلاغ.'));
  }

  String _kind(BuildContext context, String kind) => switch (kind) {
    'take' => context.t('Prise en charge', 'تكفّل'),
    'note' => context.t('Note', 'ملاحظة'),
    'suspend' => context.t('Suspension', 'تعليق'),
    'close' => context.t('Clôture', 'إغلاق'),
    _ => kind,
  };

  @override
  Widget build(BuildContext context) => AsyncView<ReportDetail>(
    future: _future,
    onRetry: _reload,
    builder: (context, r) {
      final c = context.colors;
      final text = Theme.of(context).textTheme;
      final mine = r.state == 'in_review' && r.agentId == widget.me;
      Widget party(String role, ReportParty p, String account) => Expanded(
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: BlasaSpace.s,
            children: [
              Text(role, style: text.bodySmall),
              Row(
                spacing: BlasaSpace.s,
                children: [
                  Expanded(child: Text(p.name, style: text.titleMedium)),
                  StateChip(p.suspended ? context.t('Suspendu', 'معلّق') : context.t('Actif', 'نشط'), tone: p.suspended ? BlasaTone.danger : BlasaTone.success),
                ],
              ),
              if (p.plate != null) PlateTag(p.plate!),
              if (mine && !p.suspended)
                BlasaButton(context.t('Suspendre', 'تعليق'), kind: BlasaButtonKind.dangerGhost, compact: true, onPressed: () => _suspend(r, account)),
              if (p.suspended)
                BlasaButton(context.t('Réactiver', 'إعادة التفعيل'), kind: BlasaButtonKind.secondary, compact: true, onPressed: () => _reinstate(p)),
            ],
          ),
        ),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(BlasaSpace.xl),
              children: [
                Row(
                  spacing: BlasaSpace.m,
                  children: [
                    Expanded(child: Text(r.reference, style: text.headlineSmall)),
                    StateChip(reportStateText(context, r.state), tone: reportTone(r.state)),
                  ],
                ),
                const SizedBox(height: BlasaSpace.xs),
                Text(
                  context.t('Reçu le ${shortDate(r.createdAt)}', 'ورد في ${shortDate(r.createdAt)}') +
                      (r.agentName == null ? '' : context.t(' · suivi par ${r.agentName}', ' · يتابعه ${r.agentName}')),
                  style: text.bodySmall,
                ),
                const SizedBox(height: BlasaSpace.l),
                SurfaceCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: BlasaSpace.m,
                    children: [
                      Icon(Icons.format_quote_rounded, color: c.muted),
                      Expanded(child: Text(r.reason, style: text.bodyLarge)),
                    ],
                  ),
                ),
                if (r.state == 'closed' && r.decision != null) ...[
                  const SizedBox(height: BlasaSpace.m),
                  StatusBanner(
                    '${context.t('Décision', 'القرار')}${r.decidedBy == null ? '' : ' (${r.decidedBy})'} : ${r.decision}',
                    tone: BlasaTone.success,
                    icon: Icons.gavel_rounded,
                  ),
                ],
                const SizedBox(height: BlasaSpace.l),
                DetailSection(
                  context.t('Trajet signalé', 'الرحلة المُبلّغ عنها'),
                  children: [
                    Wrap(
                      spacing: BlasaSpace.xxl,
                      runSpacing: BlasaSpace.l,
                      children: [
                        Fact(context.t('Réservation', 'الحجز'), Text(r.bookingReference)),
                        Fact(context.t('Ligne', 'الخط'), Text(r.direction)),
                        Fact(context.t('Passagers', 'الركاب'), Text('${r.partySize}')),
                        Fact(context.t('État', 'الحالة'), Text(bookingStateText(context, r.bookingState))),
                        Fact(context.t('Réservé le', 'حُجز في'), Text(shortDate(r.bookedAt))),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: BlasaSpace.l),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: BlasaSpace.l,
                  children: [party(context.t('Client', 'الزبون'), r.client, 'client'), party(context.t('Chauffeur', 'السائق'), r.driver, 'driver')],
                ),
                const SizedBox(height: BlasaSpace.l),
                DetailSection(
                  context.t('Chronologie de la réservation', 'تسلسل الحجز'),
                  children: [
                    if (r.timeline.isEmpty) Text(context.t('Aucune commande enregistrée.', 'لا أوامر مسجلة.'), style: text.bodyMedium),
                    for (final t in r.timeline)
                      Text('${shortDate(t.at)} · ${t.by} · ${commandText(context, t.kind)}${t.result == null ? '' : ' → ${bookingStateText(context, t.result!)}'}', style: text.bodyMedium),
                  ],
                ),
                if (r.actions.isNotEmpty || r.accountDecisions.isNotEmpty) ...[
                  const SizedBox(height: BlasaSpace.l),
                  DetailSection(
                    context.t('Suivi du support', 'متابعة الدعم'),
                    children: [
                      for (final a in r.actions)
                        Text('${shortDate(a.at)} · ${a.agent} · ${_kind(context, a.kind)}${a.note == null ? '' : ' — ${a.note}'}', style: text.bodyMedium),
                      for (final d in r.accountDecisions)
                        Text(
                          '${shortDate(d.at)} · ${d.agent} · '
                          '${d.decision == 'suspended' ? context.t('compte suspendu', 'حساب معلّق') : context.t('compte réactivé', 'حساب مُعاد تفعيله')}'
                          ' (${d.userId == r.client.id ? r.client.name : r.driver.name})${d.reason == null ? '' : ' — ${d.reason}'}',
                          style: text.bodyMedium,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (r.state != 'closed')
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.border)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(BlasaSpace.l),
                child: Row(
                  spacing: BlasaSpace.m,
                  children: [
                    if (r.state == 'in_review' && !mine)
                      Expanded(child: Text(context.t('Suivi par ${r.agentName ?? '—'}.', 'يتابعه ${r.agentName ?? '—'}.'), style: text.bodyMedium)),
                    const Spacer(),
                    if (r.state == 'open')
                      BlasaButton(context.t('Prendre en charge', 'التكفّل'), expand: false, icon: Icons.assignment_ind_outlined, onPressed: () => _take(r)),
                    if (mine) ...[
                      BlasaButton(context.t('Ajouter une note', 'إضافة ملاحظة'), kind: BlasaButtonKind.secondary, expand: false, onPressed: () => _note(r)),
                      BlasaButton(context.t('Clore avec une décision', 'الإغلاق بقرار'), expand: false, icon: Icons.gavel_rounded, onPressed: () => _close(r)),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
