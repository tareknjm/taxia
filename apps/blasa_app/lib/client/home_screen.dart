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
          final stale = booking != null && (_client.taxi?.stale() ?? false);
          return Scaffold(
            appBar: AppBar(
              title: Text(_client.city?.name ?? 'Blasa'),
              actions: [
                if (_client.cities.length > 1 && booking == null)
                  PopupMenuButton<City>(
                    tooltip: context.t('Changer de ville', 'تغيير المدينة'),
                    icon: const Icon(Icons.location_city_outlined),
                    onSelected: (c) => attempt(context, () => _client.chooseCity(c)),
                    itemBuilder: (_) => [for (final c in _client.cities) PopupMenuItem(value: c, child: Text(c.name))],
                  ),
                IconButton(
                  tooltip: context.t('Mes trajets', 'رحلاتي'),
                  icon: const Icon(Icons.history_rounded),
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute<void>(builder: (_) => HistoryScreen(api: _client.api))),
                ),
                IconButton(
                    tooltip: context.t('Se déconnecter', 'تسجيل الخروج'), icon: context.directional(Icons.logout_rounded), onPressed: widget.session.logout),
              ],
            ),
            body: Column(children: [
              if (!_client.online) NoticeBar(context.t('Hors ligne. Ta place et ton prix restent les mêmes.', 'لا يوجد اتصال. مقعدك وسعرك لا يتغيران.')),
              if (widget.session.user!.suspended)
                NoticeBar(context.error(ApiException(403, 'account_suspended')), tone: BlasaTone.danger, icon: Icons.block_rounded),
              if (_client.loadError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(blasaEdge, 8, blasaEdge, 0),
                  child: StatusBanner(context.error(_client.loadError!),
                      tone: BlasaTone.warning, icon: Icons.cloud_off_rounded, actionLabel: context.t('Réessayer', 'إعادة المحاولة'), onAction: _client.loadCities),
                ),
              Expanded(
                child: TaxiMap(
                  stale: stale,
                  lines: _client.lines,
                  onTap: booking == null ? _client.tapMap : null,
                  markers: [
                    if (booking == null)
                      for (final o in _client.options ?? const <TaxiOption>[])
                        mapPin(o.position, TaxiPin.taxi, context.t('Taxi de ${o.driverName}', 'سيارة ${o.driverName}')),
                    if (pickup != null) mapPin(pickup, TaxiPin.me, context.t('Départ', 'الانطلاق')),
                    if (dropoff != null) mapPin(dropoff, TaxiPin.dropoff, context.t('Arrivée', 'الوصول')),
                    if (_client.taxi?.at != null) mapPin(_client.taxi!.at!, TaxiPin.taxi, context.t('Ton taxi', 'سيارتك')),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.55),
                child: booking != null ? BookingPanel(client: _client) : TripPanel(client: _client),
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
        ? context.t('Touche la carte à ton point de départ', 'المس الخريطة عند نقطة انطلاقك')
        : client.dropoff == null
            ? context.t('Touche la carte à ta destination', 'المس الخريطة عند وجهتك')
            : context.t('Combien de passagers ?', 'كم عدد الركاب؟');
    return BlasaSheet(
      child: ListView(shrinkWrap: true, children: [
        Text(prompt, style: text.titleLarge),
        const SizedBox(height: 12),
        if (client.pickup == null)
          BlasaButton(context.t('Partir de ma position', 'الانطلاق من موقعي'), kind: BlasaButtonKind.secondary, icon: Icons.my_location_rounded, onPressed: () async {
            try {
              await _useMyPosition();
            } catch (_) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.t('Position indisponible. Touche la carte à ton point de départ.', 'الموقع غير متاح. المس الخريطة عند نقطة انطلاقك.'))));
            }
          }),
        if (client.canSearch) ...[
          Center(
            child: SeatStepper(
              value: client.partySize,
              max: 6,
              onChanged: client.setPartySize,
              label: context.passengers(client.partySize),
              decrementLabel: context.t('Un passager de moins', 'راكب أقل'),
              incrementLabel: context.t('Un passager de plus', 'راكب أكثر'),
            ),
          ),
          const SizedBox(height: 12),
          ActionButton(options == null ? context.t('Chercher un taxi', 'البحث عن سيارة') : context.t('Actualiser', 'تحديث'), onPressed: client.search),
        ],
        if (client.pickup != null)
          BlasaButton(context.t('Recommencer le trajet', 'إعادة المسار'), kind: BlasaButtonKind.ghost, onPressed: client.clearTrip),
        if (options != null && options.isEmpty)
          EmptyState(
            icon: Icons.local_taxi_outlined,
            title: context.t('Aucun taxi pour l’instant', 'لا توجد سيارة حاليًا'),
            message: context.t('Vérifie que tes points sont proches de la ligne et dans son sens, ou réessaie dans quelques minutes.', 'تأكد أن نقطتيك قريبتان من الخط وفي اتجاهه، أو حاول بعد دقائق.'),
          ),
        for (final o in options ?? const <TaxiOption>[])
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OptionTile(option: o, onRequest: () => client.request(o)),
          ),
      ]),
    );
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
    return TaxiOptionCard(
      etaText: context.t('Arrive dans ${context.duration(o.etaSec)}', 'يصل خلال ${context.duration(o.etaSec)}'),
      driverName: o.driverName,
      vehicle: o.vehicleModel,
      rating: o.rating,
      ratingCount: o.ratingCount,
      newLabel: context.t('Nouveau', 'جديد'),
      direct: o.direct,
      kindText: o.direct ? context.t('Trajet direct', 'رحلة مباشرة') : context.t('Détour de ${context.duration(o.detourSec)}', 'مسار أطول بـ ${context.duration(o.detourSec)}'),
      seatsText: context.seats(o.freeSeats),
      requestLabel: context.t('Demander', 'اطلب'),
      onRequest: () => attempt(context, onRequest),
    );
  }
}
