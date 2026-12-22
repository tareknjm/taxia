import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'widgets.dart';

/// BF1 : validation des dossiers chauffeurs. Un chauffeur ne peut ouvrir de course qu'avec un dossier approuvé.
class DossiersPage extends StatefulWidget {
  const DossiersPage({super.key, required this.api});
  final TaxiApi api;

  @override
  State<DossiersPage> createState() => _DossiersPageState();
}

const _states = ['submitted', 'approved', 'rejected', 'draft'];

String dossierStateText(BuildContext context, String state) => switch (state) {
  'submitted' => context.t('À examiner', 'للمراجعة'),
  'approved' => context.t('Approuvé', 'مقبول'),
  'rejected' => context.t('Refusé', 'مرفوض'),
  _ => context.t('Brouillon', 'مسودة'),
};

BlasaTone dossierTone(String state) => switch (state) {
  'submitted' => BlasaTone.warning,
  'approved' => BlasaTone.success,
  'rejected' => BlasaTone.danger,
  _ => BlasaTone.neutral,
};

class _DossiersPageState extends State<DossiersPage> {
  var _filter = 0;
  Future<List<AdminDossier>>? _future;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => setState(() {
    _future = widget.api.adminDossiers(_states[_filter]);
  });

  Future<void> _decide(AdminDossier d, {required bool approve}) async {
    String? reason;
    if (approve) {
      final ok = await confirmAction(
        context,
        title: context.t('Approuver le dossier de ${d.driverName} ?', 'قبول ملف ${d.driverName}؟'),
        message: context.t('Le chauffeur pourra ouvrir des courses avec le véhicule ${d.plate}.', 'سيتمكن السائق من فتح رحلات بالسيارة ${d.plate}.'),
        confirm: context.t('Approuver', 'قبول'),
      );
      if (!ok) return;
    } else {
      reason = await askText(
        context,
        title: context.t('Refuser le dossier de ${d.driverName}', 'رفض ملف ${d.driverName}'),
        message: context.t('Le motif est montré au chauffeur : dis-lui quoi corriger.', 'يُعرض السبب على السائق: قل له ما يجب تصحيحه.'),
        label: context.t('Motif du refus', 'سبب الرفض'),
        confirm: context.t('Refuser', 'رفض'),
        danger: true,
      );
      if (reason == null) return;
    }
    if (!mounted) return;
    final ok = await attempt(context, () => widget.api.decideDossier(d.id, approve: approve, reason: reason));
    if (!ok || !mounted) return;
    done(context, approve ? context.t('Dossier approuvé.', 'تم قبول الملف.') : context.t('Dossier refusé.', 'تم رفض الملف.'));
    _selected = null;
    _load();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        context.t('Dossiers chauffeurs', 'ملفات السائقين'),
        subtitle: context.t('Vérifie les pièces, puis approuve ou refuse avec un motif.', 'تحقق من الوثائق، ثم اقبل أو ارفض مع ذكر السبب.'),
        actions: [BlasaIconButton(icon: Icons.refresh_rounded, tooltip: context.t('Actualiser', 'تحديث'), onPressed: _load)],
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: BlasaSpace.xl),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
            width: 560,
            child: SegmentChoice(
              labels: [for (final s in _states) dossierStateText(context, s)],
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
        child: AsyncView<List<AdminDossier>>(
          future: _future,
          onRetry: _load,
          builder: (context, list) {
            final current = list.where((d) => d.id == _selected).firstOrNull;
            return MasterDetail(
              emptyDetail: list.isEmpty
                  ? context.t('Aucun dossier dans cet état.', 'لا يوجد ملف في هذه الحالة.')
                  : context.t('Choisis un dossier dans la liste.', 'اختر ملفًا من القائمة.'),
              list: list.isEmpty
                  ? Center(
                      child: EmptyState(icon: Icons.folder_open_outlined, title: context.t('Rien ici', 'لا شيء هنا')),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(BlasaSpace.l),
                      children: [
                        for (final d in list)
                          SelectRow(
                            title: d.driverName,
                            subtitle: '${d.plate} · ${d.model}',
                            meta: d.decidedAt == null ? null : context.t('Décidé le ${shortDate(d.decidedAt!)}', 'تقرر في ${shortDate(d.decidedAt!)}'),
                            chip: StateChip(dossierStateText(context, d.state), tone: dossierTone(d.state)),
                            selected: d.id == _selected,
                            onTap: () => setState(() => _selected = d.id),
                          ),
                      ],
                    ),
              detail: current == null ? null : _DossierDetail(dossier: current, onDecide: _decide),
            );
          },
        ),
      ),
    ],
  );
}

class _DossierDetail extends StatelessWidget {
  const _DossierDetail({required this.dossier, required this.onDecide});
  final AdminDossier dossier;
  final Future<void> Function(AdminDossier, {required bool approve}) onDecide;

  @override
  Widget build(BuildContext context) {
    final d = dossier;
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final pending = d.state == 'submitted';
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
                  Avatar(d.driverName.isEmpty ? '?' : d.driverName[0].toUpperCase()),
                  Expanded(child: Text(d.driverName, style: text.headlineSmall)),
                  StateChip(dossierStateText(context, d.state), tone: dossierTone(d.state)),
                ],
              ),
              if (d.state == 'rejected' && d.reason != null) ...[
                const SizedBox(height: BlasaSpace.l),
                StatusBanner(context.t('Motif du refus : ${d.reason}', 'سبب الرفض: ${d.reason}'), tone: BlasaTone.danger, icon: Icons.block_rounded),
              ],
              const SizedBox(height: BlasaSpace.l),
              DetailSection(
                context.t('Chauffeur et véhicule', 'السائق والسيارة'),
                children: [
                  Wrap(
                    spacing: BlasaSpace.xxl,
                    runSpacing: BlasaSpace.l,
                    children: [
                      Fact(context.t('N° de permis', 'رقم الرخصة'), Text(d.licenseNumber)),
                      Fact(context.t('Plaque', 'اللوحة'), PlateTag(d.plate)),
                      Fact(context.t('Modèle', 'الطراز'), Text(d.model)),
                      Fact(context.t('Places', 'المقاعد'), Text('${d.maxSeats}')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: BlasaSpace.l),
              DetailSection(
                context.t('Pièces', 'الوثائق'),
                children: [
                  for (final type in dossierDocuments.keys)
                    Row(
                      spacing: BlasaSpace.m,
                      children: [
                        Icon(
                          d.documents.containsKey(type) ? Icons.check_circle_rounded : Icons.cancel_rounded,
                          color: d.documents.containsKey(type) ? c.success : c.danger,
                        ),
                        SizedBox(width: 180, child: Text(context.ar ? dossierDocumentsAr[type]! : dossierDocuments[type]!, style: text.titleMedium)),
                        Expanded(
                          child: d.documents.containsKey(type)
                              ? SelectableText(d.documents[type]!, style: text.bodyMedium)
                              : Text(context.t('Manquante', 'ناقصة'), style: text.bodyMedium?.copyWith(color: c.dangerInk)),
                        ),
                      ],
                    ),
                ],
              ),
              if (d.history.isNotEmpty) ...[
                const SizedBox(height: BlasaSpace.l),
                DetailSection(
                  context.t('Historique des décisions', 'سجل القرارات'),
                  children: [
                    for (final h in d.history)
                      Text(
                        '${h.at == null ? '' : '${shortDate(h.at!)} · '}${h.decision == 'approved' ? context.t('Approuvé', 'مقبول') : context.t('Refusé', 'مرفوض')}'
                        '${h.reason == null ? '' : ' — ${h.reason}'}',
                        style: text.bodyMedium,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (pending)
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.border)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(BlasaSpace.l),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: BlasaSpace.m,
                children: [
                  BlasaButton(context.t('Refuser', 'رفض'), kind: BlasaButtonKind.dangerGhost, expand: false, onPressed: () => onDecide(d, approve: false)),
                  BlasaButton(
                    context.t('Approuver', 'قبول'),
                    expand: false,
                    icon: Icons.check_rounded,
                    onPressed: d.missing.isEmpty ? () => onDecide(d, approve: true) : null,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
