import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:taxi_core/taxi_core.dart';

typedef Fix = ({LatLng at, DateTime measuredAt});

abstract class PositionSource {
  Future<void> start();
  Fix? latest();
  Future<void> stop();
}

/// Trajet simulé le long de la ligne, pour tester sans rouler. Absent des versions publiées.
const simulateDriving = bool.fromEnvironment('SIMULATE_DRIVING', defaultValue: kDebugMode);

PositionSource defaultPositionSource(TaxiLine? line) =>
    simulateDriving && line != null ? SimulatedDrive(line.path) : GpsSource();

class GpsSource implements PositionSource {
  StreamSubscription<Position>? _subscription;
  Position? _last;

  @override
  Future<void> start() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw 'Activez la localisation du téléphone.';
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw 'Autorisez la localisation : sans elle, aucun client ne voit votre taxi.';
    }
    final settings = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            intervalDuration: const Duration(seconds: 5),
            // Garde le suivi actif quand le chauffeur passe à une autre application.
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Course ouverte',
              notificationText: 'Votre position est partagée avec les clients.',
              enableWakeLock: true,
            ),
          )
        : const LocationSettings(accuracy: LocationAccuracy.high);
    _subscription = Geolocator.getPositionStream(locationSettings: settings)
        .listen((p) => _last = p, onError: (_) {});
  }

  @override
  Fix? latest() {
    final p = _last;
    return p == null ? null : (at: LatLng(p.latitude, p.longitude), measuredAt: p.timestamp);
  }

  @override
  Future<void> stop() async => _subscription?.cancel();
}

/// Avance de [metersPerFix] à chaque envoi, puis attend au terminus.
class SimulatedDrive implements PositionSource {
  SimulatedDrive(this.path, {this.metersPerFix = 60});

  final List<LatLng> path;
  final double metersPerFix;
  double _travelled = 0;

  @override
  Future<void> start() async {}

  @override
  Fix latest() {
    final at = pointAlong(path, _travelled);
    _travelled += metersPerFix;
    return (at: at, measuredAt: DateTime.now());
  }

  @override
  Future<void> stop() async {}

  static LatLng pointAlong(List<LatLng> path, double meters) {
    const distance = Distance(roundResult: false);
    var left = meters;
    for (var i = 1; i < path.length; i++) {
      final length = distance(path[i - 1], path[i]);
      if (left <= length) {
        final t = length == 0 ? 0.0 : left / length;
        return LatLng(
          path[i - 1].latitude + (path[i].latitude - path[i - 1].latitude) * t,
          path[i - 1].longitude + (path[i].longitude - path[i - 1].longitude) * t,
        );
      }
      left -= length;
    }
    return path.last;
  }
}
