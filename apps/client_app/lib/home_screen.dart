import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

import 'booking_panel.dart';
import 'client_controller.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.session});
  final Session session;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _client = ClientController(widget.session);

  @override
  void dispose() {
    _client.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _client,
        builder: (context, _) {
          final booking = _client.booking;
          final pickup = booking?.pickup ?? _client.pickup;
          final dropoff = booking?.dropoff ?? _client.dropoff;
          return Scaffold(
            appBar: AppBar(
              title: Text(_client.city?.name ?? 'Grand Taxi'),
              actions: [
                if (_client.cities.length > 1 && booking == null)
                  PopupMenuButton<City>(
                    tooltip: 'Changer de ville',
                    icon: const Icon(Icons.location_city),
                    onSelected: (c) => attempt(context, () => _client.chooseCity(c)),
                    itemBuilder: (_) => [for (final c in _client.cities) PopupMenuItem(value: c, child: Text(c.name))],
                  ),
                IconButton(
                  tooltip: 'Mes trajets',
                  icon: const Icon(Icons.history),
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute<void>(builder: (_) => HistoryScreen(api: _client.api))),
                ),
                IconButton(
                    tooltip: 'Se déconnecter', icon: const Icon(Icons.logout), onPressed: widget.session.logout),
              ],
            ),
            body: Column(children: [
              if (!_client.online) const NoticeBar('Hors ligne. Reconnexion en cours…'),
              if (widget.session.user!.suspended)
                NoticeBar(errorText(ApiException(403, 'account_suspended')), color: TaxiColors.red),
              if (_client.loadError != null)
                ListTile(
                  title: Text(errorText(_client.loadError!)),
                  trailing: TextButton(onPressed: _client.loadCities, child: const Text('Réessayer')),
                ),
              Expanded(
                child: TaxiMap(
                  lines: _client.lines,
                  onTap: booking == null ? _client.tapMap : null,
                  markers: [
                    if (booking == null)
                      for (final o in _client.options ?? const <TaxiOption>[])
                        mapPin(o.position, Icons.local_taxi, TaxiColors.yellow, 'Taxi de ${o.driverName}'),
                    if (pickup != null) mapPin(pickup, Icons.person, TaxiColors.blue, 'Départ'),
                    if (dropoff != null) mapPin(dropoff, Icons.flag, TaxiColors.green, 'Arrivée'),
                    if (_client.taxi?.at != null)
                      mapPin(_client.taxi!.at!, Icons.local_taxi, TaxiColors.yellow, 'Votre taxi'),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.55),
                child: SafeArea(
                  top: false,
                  child: booking != null ? BookingPanel(client: _client) : TripPanel(client: _client),
                ),
              ),
            ]),
          );
        },
      );
}

class TripPanel extends StatelessWidget {
  const TripPanel({super.key, required this.client});
  final ClientController client;

  Future<void> _useMyPosition() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw _NoPosition();
    }
    final p = await Geolocator.getCurrentPosition();
    client.setPickup(LatLng(p.latitude, p.longitude));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final options = client.options;
    final prompt = client.pickup == null
        ? 'Touchez la carte à votre point de départ'
        : client.dropoff == null
            ? 'Touchez la carte à votre destination'
            : 'Combien de passagers ?';
    return ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
      Text(prompt, style: text.titleLarge),
      const SizedBox(height: 12),
      if (client.pickup == null)
        OutlinedButton.icon(
          onPressed: () async {
            try {
              await _useMyPosition();
            } catch (_) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Position indisponible. Touchez la carte à votre point de départ.')));
            }
          },
          icon: const Icon(Icons.my_location),
          label: const Text('Partir de ma position'),
        ),
      if (client.canSearch)
        Row(spacing: 12, children: [
          IconButton.outlined(
              tooltip: 'Un passager de moins',
              onPressed: client.partySize == 1 ? null : () => client.setPartySize(client.partySize - 1),
              icon: const Icon(Icons.remove)),
          Text('${client.partySize}', style: text.headlineMedium),
          IconButton.outlined(
              tooltip: 'Un passager de plus',
              onPressed: client.partySize == 6 ? null : () => client.setPartySize(client.partySize + 1),
              icon: const Icon(Icons.add)),
          Expanded(
              child: ActionButton(options == null ? 'Chercher un taxi' : 'Actualiser', onPressed: client.search)),
        ]),
      if (client.pickup != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: client.clearTrip, child: const Text('Recommencer le trajet')),
        ),
      if (options != null && options.isEmpty)
        const Text('Aucun taxi pour ce trajet en ce moment. Vérifiez que vos points sont proches de la ligne '
            'et dans son sens, ou réessayez dans quelques minutes.'),
      for (final o in options ?? const <TaxiOption>[]) OptionTile(option: o, onRequest: () => client.request(o)),
    ]);
  }
}

class _NoPosition implements Exception {}

class OptionTile extends StatelessWidget {
  const OptionTile({super.key, required this.option, required this.onRequest});
  final TaxiOption option;
  final Future<void> Function() onRequest;

  @override
  Widget build(BuildContext context) {
    final o = option;
    final rating = o.rating == null ? 'Nouveau' : '★ ${o.rating!.toStringAsFixed(1).replaceAll('.', ',')} (${o.ratingCount})';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(spacing: 12, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Arrive dans ${durationText(o.etaSec)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('${o.driverName} · $rating · ${o.vehicleModel}'),
            Text(
              o.direct
                  ? 'Trajet direct · ${seatsText(o.freeSeats)}'
                  : 'Trajet croisé, détour de ${durationText(o.detourSec)} · ${seatsText(o.freeSeats)}',
              style: const TextStyle(color: TaxiColors.muted),
            ),
          ]),
        ),
        ActionButton('Demander', onPressed: onRequest),
      ]),
    );
  }
}
