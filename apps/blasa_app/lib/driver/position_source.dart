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

/// [waiting] : points de montée où la conduite simulée s'arrête, comme un vrai chauffeur.
PositionSource defaultPositionSource(TaxiLine? line, {Iterable<LatLng> Function()? waiting}) =>
    simulateDriving && line != null ? SimulatedDrive(line.path, waiting: waiting) : GpsSource();

class GpsSource implements PositionSource {
  StreamSubscription<Position>? _subscription;
  Position? _last;

  @override
  Future<void> start() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw 'service_off';
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw 'denied';
    }
    final settings = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            intervalDuration: const Duration(seconds: 5),
            // Garde le suivi actif quand le chauffeur passe à une autre application.
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Course ouverte',
              notificationText: 'Ta position est partagée avec les clients.',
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

/// Avance de [metersPerFix] à chaque envoi, attend les clients à leur point de montée, puis au terminus.
class SimulatedDrive implements PositionSource {
  SimulatedDrive(this.path, {this.metersPerFix = 60, this.waiting});

  final List<LatLng> path;
  final double metersPerFix;
  final Iterable<LatLng> Function()? waiting;
  double _travelled = 0;

  @override
  Future<void> start() async {}

  @override
  Fix latest() {
    final at = pointAlong(path, _travelled);
    // À hauteur d'un client qui n'est pas encore monté : on reste sur place.
    final hold = (waiting?.call() ?? const []).any((p) {
      final ahead = metersTo(path, p) - _travelled;
      return ahead < metersPerFix && ahead > -metersPerFix;
    });
    if (!hold) _travelled += metersPerFix;
    return (at: at, measuredAt: DateTime.now());
  }

  @override
  Future<void> stop() async {}

  /// Distance à parcourir sur la ligne jusqu'au point le plus proche de [p], à 10 m près.
  static double metersTo(List<LatLng> path, LatLng p) {
    const distance = Distance(roundResult: false);
    var length = 0.0;
    for (var i = 1; i < path.length; i++) {
      length += distance(path[i - 1], path[i]);
    }
    var best = 0.0, gap = double.infinity;
    for (var m = 0.0; m <= length; m += 10) {
      final d = distance(pointAlong(path, m), p);
      if (d < gap) (best, gap) = (m, d);
    }
    return best;
  }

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
