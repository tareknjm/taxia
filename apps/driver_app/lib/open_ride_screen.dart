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
            child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
              Text(errorText(snapshot.error!), textAlign: TextAlign.center),
              FilledButton(onPressed: _reload, child: const Text('Réessayer')),
            ]),
          );
        }
        final lines = snapshot.data!;
        return Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(child: Text('Où allez-vous ?', style: text.headlineSmall)),
                if (_cities.length > 1)
                  PopupMenuButton<City>(
                    tooltip: 'Changer de ville',
                    onSelected: _reload,
                    itemBuilder: (_) => [for (final c in _cities) PopupMenuItem(value: c, child: Text(c.name))],
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [Text(_city!.name), const Icon(Icons.arrow_drop_down)]),
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              if (lines.isEmpty) const Text('Aucune ligne n’est publiée pour le moment.'),
              for (final line in lines)
                ListTile(
                  selected: line.id == _chosen?.id,
                  selectedTileColor: const Color(0xFFE7EDF4),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  minTileHeight: 68,
                  leading: Icon(line.id == _chosen?.id ? Icons.check_circle : Icons.circle_outlined),
                  title: Text(line.direction, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  subtitle: Text(line.label),
                  onTap: () => setState(() => _chosen = line),
                ),
            ]),
          ),
          SafeArea(
            minimum: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
              SeatPicker(
                label: 'Places libres au départ',
                value: _capacity,
                max: widget.driver.dossier!.maxSeats,
                onChanged: (v) => setState(() => _capacity = v),
              ),
              ActionButton('Ouvrir la course',
                  height: 64,
                  onPressed: _chosen == null ? null : () => widget.driver.open(_chosen!, _capacity)),
            ]),
          ),
        ]);
      },
    );
  }
}
