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
              if (lines.isEmpty) Text(context.t('Aucune ligne n’est publiée pour le moment. Reviens dans quelques minutes.', 'لا يوجد خط منشور حاليًا. عد بعد دقائق.'), style: text.bodyLarge),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ChoiceRow(
                    title: line.direction,
                    subtitle: line.label,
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
