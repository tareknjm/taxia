import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'widgets.dart';

const _sources = ['real', 'simulated', 'all'];

List<String> sourceLabels(BuildContext context) => [context.t('Réel', 'حقيقي'), context.t('Simulé', 'محاكى'), context.t('Tout', 'الكل')];

/// Barres par heure (0 à 23). Une seconde série, en contour, se superpose à la première.
class HourBars extends StatelessWidget {
  const HourBars({super.key, required this.values, this.overlay, required this.semanticLabel, this.height = 160});
  final List<double> values;
  final List<double?>? overlay;
  final String semanticLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    final top = [...values, ...?overlay?.whereType<double>()].fold<double>(0, math.max);
    double h(double v) => top == 0 ? 0 : (height - 4) * v / top;
    return Semantics(
      label: semanticLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: BlasaSpace.xs,
        children: [
          SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 3,
              children: [
                for (var i = 0; i < 24; i++)
                  Expanded(
                    child: Tooltip(
                      message:
                          '${i}h : ${values[i].toStringAsFixed(values[i] % 1 == 0 ? 0 : 1)}'
                          '${overlay?[i] == null ? '' : ' / ${overlay![i]!.toStringAsFixed(1)}'}',
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(
                            height: math.max(h(values[i]), values[i] > 0 ? 2 : 0),
                            decoration: BoxDecoration(
                              color: c.violet,
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                            ),
                          ),
                          if (overlay?[i] != null)
                            Container(
                              height: math.max(h(overlay![i]!), 2),
                              decoration: BoxDecoration(
                                border: Border.all(color: c.accent, width: 2),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < 24; i++)
                Expanded(
                  child: Text(i % 3 == 0 ? '$i' : '', textAlign: TextAlign.center, style: text.bodySmall),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// BF6-US01 : demande par ligne, jour et heure ; demandes, places acceptées, passagers transportés.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.api});
  final TaxiApi api;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  var _days = 7, _source = 0;
  Future<DemandStats>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final to = DateTime.now();
    setState(() {
      _future = widget.api.demandStats(
        from: to.subtract(Duration(days: _days)),
        to: to,
        source: _sources[_source],
      );
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        context.t('Demande', 'الطلب'),
        subtitle: context.t(
          'Une demande retransmise compte une seule fois. Heures de Casablanca.',
          'الطلب المُعاد إرساله يُحسب مرة واحدة. بتوقيت الدار البيضاء.',
        ),
        actions: [BlasaIconButton(icon: Icons.refresh_rounded, tooltip: context.t('Actualiser', 'تحديث'), onPressed: _load)],
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: BlasaSpace.xl),
        child: Wrap(
          spacing: BlasaSpace.l,
          runSpacing: BlasaSpace.m,
          children: [
            SizedBox(
              width: 300,
              child: SegmentChoice(
                labels: [context.t('7 jours', '7 أيام'), context.t('28 jours', '28 يومًا')],
                selected: _days == 7 ? 0 : 1,
                onChanged: (i) {
                  _days = i == 0 ? 7 : 28;
                  _load();
                },
              ),
            ),
            SizedBox(
              width: 360,
              child: SegmentChoice(
                labels: sourceLabels(context),
                selected: _source,
                onChanged: (i) {
                  _source = i;
                  _load();
                },
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: BlasaSpace.l),
      Expanded(
        child: AsyncView<DemandStats>(
          future: _future,
          onRetry: _load,
          builder: (context, s) {
            final text = Theme.of(context).textTheme;
            final rate = s.passengersRequested == 0 ? null : (100 * s.seatsAccepted / s.passengersRequested).round();
            final rows = s.rows.reversed.take(300).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(BlasaSpace.xl, 0, BlasaSpace.xl, BlasaSpace.xl),
              children: [
                if (s.source != 'real')
                  Padding(
                    padding: const EdgeInsets.only(bottom: BlasaSpace.l),
                    child: StatusBanner(
                      s.source == 'simulated'
                          ? context.t('Données simulées : elles ne reflètent pas l’activité réelle.', 'بيانات محاكاة: لا تعكس النشاط الحقيقي.')
                          : context.t('Réel et simulé mêlés.', 'بيانات حقيقية ومحاكاة معًا.'),
                      tone: BlasaTone.warning,
                      icon: Icons.science_outlined,
                    ),
                  ),
                LayoutBuilder(
                  builder: (context, box) {
                    final w = (box.maxWidth - 3 * BlasaSpace.l) / 4;
                    return Wrap(
                      spacing: BlasaSpace.l,
                      runSpacing: BlasaSpace.l,
                      children: [
                        for (final k in [
                          KpiCard(context.t('Demandes', 'الطلبات'), '${s.requests}'),
                          KpiCard(context.t('Passagers demandés', 'الركاب المطلوبون'), '${s.passengersRequested}'),
                          KpiCard(
                            context.t('Places acceptées', 'المقاعد المقبولة'),
                            '${s.seatsAccepted}',
                            hint: rate == null ? null : context.t('$rate % de la demande', '$rate % من الطلب'),
                          ),
                          KpiCard(context.t('Passagers transportés', 'الركاب المنقولون'), '${s.passengersTransported}'),
                        ])
                          SizedBox(width: math.max(w, 200), child: k),
                      ],
                    );
                  },
                ),
                const SizedBox(height: BlasaSpace.l),
                DetailSection(
                  context.t('Passagers demandés par heure', 'الركاب المطلوبون حسب الساعة'),
                  children: [
                    HourBars(
                      values: [for (final v in s.byHour) v.toDouble()],
                      semanticLabel: context.t('Graphique des passagers demandés par heure', 'رسم الركاب المطلوبين حسب الساعة'),
                    ),
                  ],
                ),
                const SizedBox(height: BlasaSpace.l),
                DetailSection(
                  context.t('Détail par ligne et par heure', 'التفاصيل حسب الخط والساعة'),
                  children: [
                    if (rows.isEmpty)
                      Text(context.t('Aucune demande sur la période.', 'لا طلبات في هذه الفترة.'), style: text.bodyMedium)
                    else
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingTextStyle: text.labelMedium,
                          columns: [
                            DataColumn(label: Text(context.t('Ligne', 'الخط'))),
                            DataColumn(label: Text(context.t('Jour', 'اليوم'))),
                            DataColumn(label: Text(context.t('Heure', 'الساعة')), numeric: true),
                            DataColumn(label: Text(context.t('Demandes', 'الطلبات')), numeric: true),
                            DataColumn(label: Text(context.t('Passagers', 'الركاب')), numeric: true),
                            DataColumn(label: Text(context.t('Acceptées', 'مقبولة')), numeric: true),
                            DataColumn(label: Text(context.t('Transportés', 'منقولون')), numeric: true),
                          ],
                          rows: [
                            for (final r in rows)
                              DataRow(
                                cells: [
                                  DataCell(Text(r.direction)),
                                  DataCell(Text(r.date)),
                                  DataCell(Text('${r.hour}h')),
                                  DataCell(Text('${r.requests}')),
                                  DataCell(Text('${r.passengersRequested}')),
                                  DataCell(Text('${r.seatsAccepted}')),
                                  DataCell(Text('${r.passengersTransported}')),
                                ],
                              ),
                          ],
                        ),
                      ),
                    if (s.rows.length > rows.length)
                      Text(context.t('Les ${rows.length} créneaux les plus récents sont affichés.', 'تُعرض أحدث ${rows.length} فترة.'), style: text.bodySmall),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

/// BF6-US03 : prévision des prochaines heures à côté de l'observé, avec l'origine des données dite en clair.
class ForecastPage extends StatefulWidget {
  const ForecastPage({super.key, required this.api});
  final TaxiApi api;

  @override
  State<ForecastPage> createState() => _ForecastPageState();
}

class _ForecastPageState extends State<ForecastPage> {
  var _source = 0;
  Future<ForecastTable>? _future;
  ForecastRun? _run;
  bool _computing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final now = DateTime.now();
    setState(() {
      _future = widget.api.forecastTable(from: now.subtract(const Duration(hours: 24)), to: now.add(const Duration(hours: 24)), source: _sources[_source]);
    });
  }

  Future<void> _compute() async {
    setState(() => _computing = true);
    ForecastRun? run;
    final ok = await attempt(context, () async => run = await widget.api.computeForecast(source: _sources[_source]));
    if (!mounted) return;
    setState(() {
      _computing = false;
      if (ok) _run = run;
    });
    if (ok) _load();
  }

  String _origin(BuildContext context, String? origin) => switch (origin) {
    'real' => context.t('réelles', 'حقيقية'),
    'simulated' => context.t('simulées', 'محاكاة'),
    'mixed' => context.t('réelles et simulées', 'حقيقية ومحاكاة'),
    _ => '—',
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        context.t('Prévision', 'التوقع'),
        subtitle: context.t(
          'Moyenne des 4 dernières semaines, par jour et par heure. Sans historique suffisant, rien n’est inventé.',
          'متوسط آخر 4 أسابيع حسب اليوم والساعة. دون سجل كافٍ لا يُختلق شيء.',
        ),
        actions: [
          BlasaButton(
            context.t('Calculer les 24 prochaines heures', 'حساب الـ24 ساعة القادمة'),
            expand: false,
            icon: Icons.auto_graph_rounded,
            onPressed: _computing ? null : _compute,
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: BlasaSpace.xl),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
            width: 360,
            child: SegmentChoice(
              labels: sourceLabels(context),
              selected: _source,
              onChanged: (i) {
                _source = i;
                _run = null;
                _load();
              },
            ),
          ),
        ),
      ),
      const SizedBox(height: BlasaSpace.l),
      Expanded(
        child: AsyncView<ForecastTable>(
          future: _future,
          onRetry: _load,
          builder: (context, f) {
            final text = Theme.of(context).textTheme;
            final upcoming = f.rows.where((r) => r.forecast != null).toList();
            final observedByHour = List<double>.filled(24, 0);
            final forecastByHour = List<double?>.filled(24, null);
            for (final r in f.rows) {
              if (r.observed != null) observedByHour[r.hour] += r.observed!;
              if (r.forecast != null) forecastByHour[r.hour] = (forecastByHour[r.hour] ?? 0) + r.forecast!;
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(BlasaSpace.xl, 0, BlasaSpace.xl, BlasaSpace.xl),
              children: [
                if (_run != null) ...[
                  StatusBanner(
                    context.t('${_run!.linesComputed} ligne(s) calculée(s).', 'حُسبت ${_run!.linesComputed} خط(وط).') +
                        (_run!.skipped.isEmpty
                            ? ''
                            : context.t(
                                ' Données insuffisantes pour : ${_run!.skipped.map((s) => '${s.label} (${s.observations} demandes, il en faut ${_run!.minEvents})').join(', ')}.',
                                ' بيانات غير كافية لـ: ${_run!.skipped.map((s) => '${s.label} (${s.observations} طلب، المطلوب ${_run!.minEvents})').join('، ')}.',
                              )),
                    tone: _run!.skipped.isEmpty ? BlasaTone.success : BlasaTone.warning,
                    icon: Icons.auto_graph_rounded,
                  ),
                  const SizedBox(height: BlasaSpace.l),
                ],
                if (!f.available)
                  EmptyState(
                    icon: Icons.insights_outlined,
                    title: context.t('Prévision indisponible', 'التوقع غير متاح'),
                    message: context.t(
                      'Lance le calcul. Il faut assez de demandes passées sur la ligne.',
                      'شغّل الحساب. يلزم عدد كافٍ من الطلبات السابقة على الخط.',
                    ),
                  )
                else ...[
                  if (f.origin != null && f.origin != 'real')
                    Padding(
                      padding: const EdgeInsets.only(bottom: BlasaSpace.l),
                      child: StatusBanner(
                        context.t('Prévision calculée sur des données ${_origin(context, f.origin)}.', 'توقع محسوب على بيانات ${_origin(context, f.origin)}.'),
                        tone: BlasaTone.warning,
                        icon: Icons.science_outlined,
                      ),
                    ),
                  DetailSection(
                    context.t('Passagers : observé (plein) et prévu (contour)', 'الركاب: المرصود (ممتلئ) والمتوقع (إطار)'),
                    children: [
                      HourBars(
                        values: observedByHour,
                        overlay: forecastByHour,
                        semanticLabel: context.t('Graphique observé et prévu par heure', 'رسم المرصود والمتوقع حسب الساعة'),
                      ),
                    ],
                  ),
                  const SizedBox(height: BlasaSpace.l),
                  DetailSection(
                    context.t('Créneaux prévus', 'الفترات المتوقعة'),
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingTextStyle: text.labelMedium,
                          columns: [
                            DataColumn(label: Text(context.t('Ligne', 'الخط'))),
                            DataColumn(label: Text(context.t('Jour', 'اليوم'))),
                            DataColumn(label: Text(context.t('Heure', 'الساعة')), numeric: true),
                            DataColumn(label: Text(context.t('Observé', 'المرصود')), numeric: true),
                            DataColumn(label: Text(context.t('Prévu', 'المتوقع')), numeric: true),
                            DataColumn(label: Text(context.t('Origine', 'المصدر'))),
                          ],
                          rows: [
                            for (final r in upcoming)
                              DataRow(
                                cells: [
                                  DataCell(Text(r.direction)),
                                  DataCell(Text(r.date)),
                                  DataCell(Text('${r.hour}h')),
                                  DataCell(Text(r.observed == null ? '—' : r.observed!.toStringAsFixed(0))),
                                  DataCell(Text(r.forecast!.toStringAsFixed(1))),
                                  DataCell(Text(_origin(context, r.origin))),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    ],
  );
}
