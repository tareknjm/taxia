import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

import 'dossier_screen.dart';
import 'driver_controller.dart';

class OpenRideScreen extends StatefulWidget {
  const OpenRideScreen({super.key, required this.driver});
  final DriverController driver;

  @override
  State<OpenRideScreen> createState() => _OpenRideScreenState();
}

class _OpenRideScreenState extends State<OpenRideScreen> {
  late Future<List<TaxiLine>> _lines = _load();
  late final Future<Hotspots> _hotspots = widget.driver.api.hotspots();
  late int _capacity = widget.driver.dossier!.maxSeats;
  List<City> _cities = [];
  City? _city;
  TaxiLine? _chosen;

  Future<List<TaxiLine>> _load() async {
    final api = widget.driver.api;
    if (_cities.isEmpty) _cities = await api.cities();
    if (_cities.isEmpty) return [];
    final city = _city ??= _cities.first;
    return api.lines(city.id);
  }

  void _reload([City? city]) => setState(() {
        _city = city ?? _city;
        _chosen = null;
        _lines = _load();
      });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FutureBuilder(
      future: _lines,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(blasaEdge),
              child: Column(mainAxisSize: MainAxisSize.min, spacing: 20, children: [
                OutcomeView(icon: Icons.wifi_off_rounded, tone: BlasaTone.warning, title: context.t('Connexion perdue', 'فُقد الاتصال'), message: context.error(snapshot.error!)),
                BlasaButton(context.t('Réessayer', 'إعادة المحاولة'), onPressed: _reload),
              ]),
            ),
          );
        }
        final lines = snapshot.data!;
        return Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(blasaEdge), children: [
              Row(children: [
                Expanded(child: Text(context.t('Sur quelle ligne roules-tu ?', 'على أي خط تعمل؟'), style: text.displayMedium)),
                if (_cities.length > 1)
                  PopupMenuButton<City>(
                    tooltip: context.t('Changer de ville', 'تغيير المدينة'),
                    onSelected: _reload,
                    itemBuilder: (_) => [for (final c in _cities) PopupMenuItem(value: c, child: Text(c.name))],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [Text(_city!.name), const Icon(Icons.arrow_drop_down)]),
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              HotspotsCard(
                future: _hotspots,
                onPick: (lineId) => setState(() => _chosen = lines.where((l) => l.id == lineId).firstOrNull ?? _chosen),
              ),
              if (lines.isEmpty) Text(context.t('Aucune ligne n’est publiée pour le moment. Reviens dans quelques minutes.', 'لا يوجد خط منشور حاليًا. عد بعد دقائق.'), style: text.bodyLarge),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ChoiceRow(
                    title: line.directionFor(context.ar),
                    subtitle: line.labelFor(context.ar),
                    selected: line.id == _chosen?.id,
                    onTap: () => setState(() => _chosen = line),
                  ),
                ),
            ]),
          ),
          SafeArea(
            minimum: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
              SeatPicker(
                label: context.t('Places libres au départ', 'المقاعد الشاغرة عند الانطلاق'),
                value: _capacity,
                max: widget.driver.dossier!.maxSeats,
                onChanged: (v) => setState(() => _capacity = v),
              ),
              ActionButton(context.t('Passer en ligne', 'ابدأ العمل'),
                  height: BlasaTouch.goOnline,
                  onPressed: _chosen == null ? null : () => widget.driver.open(_chosen!, _capacity)),
            ]),
          ),
        ]);
      },
    );
  }
}

/// Créneaux conseillés : les lignes où davantage de passagers sont attendus dans les prochaines heures.
class HotspotsCard extends StatelessWidget {
  const HotspotsCard({super.key, required this.future, required this.onPick});
  final Future<Hotspots> future;
  final void Function(String lineId) onPick;

  @override
  Widget build(BuildContext context) => FutureBuilder<Hotspots>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const SizedBox.shrink();
          final text = Theme.of(context).textTheme;
          final h = snapshot.data ?? const Hotspots.unavailable();
          if (!h.available) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StatusBanner(context.t('Prévision indisponible', 'التوقعات غير متاحة'), icon: Icons.insights_outlined),
            );
          }
          if (h.slots.isEmpty) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StatusBanner(context.t('Pas d’affluence prévue dans les prochaines heures.', 'لا يُتوقع إقبال في الساعات القادمة.'), icon: Icons.insights_outlined),
            );
          }
          String hours(int hour) => context.ar ? '$hour:00' : '$hour h';
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SurfaceCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
                SectionLabel(context.t('Créneaux conseillés', 'فترات مقترحة')),
                for (final s in h.slots)
                  InkWell(
                    onTap: () => onPick(s.lineId),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Row(spacing: 12, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s.directionFor(context.ar), style: text.titleMedium),
                            Text(
                              context.t('${hours(s.hour)} · environ ${s.expectedPax.round()} passagers', '${hours(s.hour)} · نحو ${s.expectedPax.round()} ركاب'),
                              style: text.bodySmall,
                            ),
                          ]),
                        ),
                        Icon(Icons.trending_up_rounded, color: context.colors.successInk),
                      ]),
                    ),
                  ),
                if (h.origin != null && h.origin != 'real')
                  Text(
                    h.origin == 'simulated'
                        ? context.t('Estimation sur données simulées (démonstration).', 'تقدير مبني على بيانات محاكاة (للعرض).')
                        : context.t('Estimation sur données réelles et simulées.', 'تقدير مبني على بيانات حقيقية ومحاكاة.'),
                    style: text.bodySmall,
                  ),
              ]),
            ),
          );
        },
      );
}
