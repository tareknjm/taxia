import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import 'backoffice.dart';
import 'models.dart';

/// Adresse de l'API : celle de la page sur le web ; `--dart-define=API_URL=http://192.168.1.10:3100` pour un vrai téléphone.
String get defaultApiUrl {
  const configured = String.fromEnvironment('API_URL');
  if (configured.isNotEmpty) return configured;
  // Sur le web, l'application est servie par l'API elle-même : même adresse.
  if (kIsWeb) return Uri.base.origin;
  // L'émulateur Android voit le PC à l'adresse 10.0.2.2.
  return !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:3100'
      : 'http://localhost:3100';
}

/// Erreur renvoyée par l'API ; [code] est stable (`places_indisponibles`, `expired`…).
class ApiException implements Exception {
  ApiException(this.status, this.code, [this.body = const {}]);
  final int status;
  final String code;
  final Map<String, dynamic> body;

  @override
  String toString() => 'ApiException($status, $code)';
}

/// Le serveur n'a pas répondu : l'action a peut-être abouti, peut-être pas.
class NetworkException implements Exception {}

class TaxiApi {
  TaxiApi({String? baseUrl, http.Client? client, this.retryDelay = const Duration(seconds: 1)})
      : baseUrl = baseUrl ?? defaultApiUrl,
        _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  final Duration retryDelay;
  String? token;
  VoidCallback? onSessionExpired;

  // ── Compte ──
  Future<(String, User)> login(String email, String password) async =>
      _session(await _send('POST', '/auth/login', {'email': email, 'password': password}));

  Future<(String, User)> register(String email, String password, String name, String role) async =>
      _session(await _send('POST', '/auth/register',
          {'email': email, 'password': password, 'displayName': name, 'role': role}));

  Future<User> me() async => User.fromJson(await _send('GET', '/auth/me'));

  /// Langue du compte : les notifications push sont écrites dans cette langue. Jamais bloquant.
  Future<void> setLocale(bool ar) async {
    try {
      await _send('PUT', '/auth/me/locale', {'locale': ar ? 'ar' : 'fr'});
    } catch (_) {}
  }

  (String, User) _session(dynamic json) => (json['token'] as String, User.fromJson(json['user']));

  // ── Lignes ──
  Future<List<City>> cities() async => _list(await _send('GET', '/cities'), City.fromJson);
  Future<List<TaxiLine>> lines(int cityId) async =>
      _list(await _send('GET', '/cities/$cityId/lines'), TaxiLine.fromJson);
  Future<TaxiLine> line(String id) async => TaxiLine.fromJson(await _send('GET', '/lines/$id'));

  // ── Dossier et course du chauffeur ──
  Future<Dossier?> dossier() => _orNull(() async => Dossier.fromJson(await _send('GET', '/dossiers/me')));
  Future<Dossier> saveDossier(Map<String, dynamic> body) async =>
      Dossier.fromJson(await _send('PUT', '/dossiers/me', body));
  Future<Dossier> submitDossier() async => Dossier.fromJson(await _send('POST', '/dossiers/me/submit', {}));

  Future<Ride?> currentRide() => _orNull(() async => Ride.fromJson(await _send('GET', '/rides/current')));
  Future<Ride> openRide(String lineId, int capacity) async =>
      Ride.fromJson(await _send('POST', '/rides', {'lineId': lineId, 'capacity': capacity}));
  Future<void> closeRide(String id) => _send('POST', '/rides/$id/close', {});

  /// Demi-tour : clôt la course et ouvre celle du sens inverse, avec autant de places.
  Future<Ride> turnBack(String rideId) async => Ride.fromJson(await _send('POST', '/rides/$rideId/turn-back', {}));

  /// Nombre total de passagers pris dans la rue, sans l'application.
  Future<Ride> setWalkIns(String rideId, int count) async =>
      Ride.fromJson(await _send('PUT', '/rides/$rideId/walk-ins', {'count': count}));

  /// Vrai si l'arrivée du taxi à un point de montée vient d'être constatée : les groupes sont à relire.
  Future<bool> sendPosition(String rideId, int seq, LatLng at, DateTime measuredAt) async {
    final json = await _send('POST', '/rides/$rideId/position', {
      'seq': seq,
      'lon': at.longitude,
      'lat': at.latitude,
      'measuredAt': measuredAt.toUtc().toIso8601String(),
    });
    return json is Map && json['bookingsChanged'] == true;
  }

  /// Créneaux conseillés ; toute erreur donne « indisponible », sans jamais bloquer l'écran.
  Future<Hotspots> hotspots() async {
    try {
      return Hotspots.fromJson(await _send('GET', '/hotspots'));
    } catch (_) {
      return const Hotspots.unavailable();
    }
  }

  // ── Recherche et réservations ──
  Future<List<TaxiOption>> search(int cityId, LatLng pickup, LatLng dropoff, int partySize) async => _list(
      await _send('POST', '/rides/search',
          {'cityId': cityId, 'pickup': _point(pickup), 'dropoff': _point(dropoff), 'partySize': partySize}),
      TaxiOption.fromJson);

  Future<Booking> requestSeats(String rideId, LatLng pickup, LatLng dropoff, int partySize) async =>
      Booking.fromJson(await _command('/bookings',
          {'rideId': rideId, 'pickup': _point(pickup), 'dropoff': _point(dropoff), 'partySize': partySize}));

  Future<Booking> booking(String id) async => Booking.fromJson(await _send('GET', '/bookings/$id'));
  Future<List<Booking>> incoming() async => _list(await _send('GET', '/bookings/incoming'), Booking.fromJson);

  /// `accept`, `refuse`, `approach`, `board`, `drop`, `no_show`, `cancel`, ou `abandon` avec son [reason].
  Future<void> act(String bookingId, String action, {String? reason}) =>
      _command('/bookings/$bookingId/$action', {'reason': ?reason});

  Future<(List<Booking>, String?)> history({String? before}) async {
    final json = await _send('GET', before == null ? '/bookings' : '/bookings?before=$before');
    return (_list(json['items'], Booking.fromJson), json['next'] as String?);
  }

  // ── Avis et signalements ──
  Future<void> review(String bookingId, int rating, String comment) => _send('POST', '/bookings/$bookingId/review',
      {'rating': rating, if (comment.trim().isNotEmpty) 'comment': comment.trim()});
  Future<Report> report(String bookingId, String reason) async =>
      Report.fromJson(await _send('POST', '/bookings/$bookingId/reports', {'reason': reason}));
  Future<List<Report>> reports() async => _list(await _send('GET', '/reports/mine'), Report.fromJson);

  // ── Back-office : administration ──
  Future<List<AdminDossier>> adminDossiers(String state) async =>
      _list(await _send('GET', '/dossiers?state=$state'), AdminDossier.fromJson);
  Future<void> decideDossier(String id, {required bool approve, String? reason}) =>
      _send('POST', '/dossiers/$id/decision', approve ? {'decision': 'approved'} : {'decision': 'rejected', 'reason': reason});
  Future<List<AdminLine>> adminLines(int cityId) async => _list(await _send('GET', '/cities/$cityId/lines'), AdminLine.fromJson);
  Future<AdminLine> createLine(Map<String, dynamic> body) async => AdminLine.fromJson(await _send('POST', '/lines', body));
  Future<AdminLine> reverseLine(String id, String direction, String? directionAr) async => AdminLine.fromJson(await _send(
      'POST', '/lines/$id/reverse', {'direction': direction, if (directionAr != null && directionAr.isNotEmpty) 'directionAr': directionAr}));
  Future<void> publishLine(String id) => _send('POST', '/lines/$id/publish', {});
  Future<DemandStats> demandStats({required DateTime from, required DateTime to, String source = 'real', String? lineId}) async =>
      DemandStats.fromJson(await _send('GET', '/stats/demand?${_query(from, to, source, lineId)}'));
  Future<ForecastTable> forecastTable({required DateTime from, required DateTime to, String source = 'real', String? lineId}) async =>
      ForecastTable.fromJson(await _send('GET', '/forecasts?${_query(from, to, source, lineId)}'));
  Future<ForecastRun> computeForecast({String source = 'real', int horizonHours = 24}) async =>
      ForecastRun.fromJson(await _send('POST', '/forecasts/compute', {'source': source, 'horizonHours': horizonHours}));

  static String _query(DateTime from, DateTime to, String source, String? lineId) => Uri(queryParameters: {
        'from': from.toUtc().toIso8601String(),
        'to': to.toUtc().toIso8601String(),
        'source': source,
        'lineId': ?lineId,
      }).query;

  // ── Back-office : support ──
  Future<List<ReportSummary>> supportReports(String state) async =>
      _list(await _send('GET', '/reports?state=$state'), ReportSummary.fromJson);
  Future<ReportDetail> supportReport(String id) async => ReportDetail.fromJson(await _send('GET', '/reports/$id'));
  Future<void> takeReport(String id) => _send('POST', '/reports/$id/take', {});
  Future<void> noteReport(String id, String note) => _send('POST', '/reports/$id/notes', {'note': note});
  Future<void> suspendFromReport(String id, {required String account, required String reason}) =>
      _send('POST', '/reports/$id/suspend', {'account': account, 'reason': reason});
  Future<void> closeReport(String id, String decision) => _send('POST', '/reports/$id/close', {'decision': decision});
  Future<void> reinstateAccount(String userId, String reason) => _send('POST', '/accounts/$userId/reinstate', {'reason': reason});

  static Map<String, double> _point(LatLng p) => {'lon': p.longitude, 'lat': p.latitude};
  static List<T> _list<T>(dynamic json, T Function(Map<String, dynamic>) parse) =>
      [for (final e in json as List) parse(e as Map<String, dynamic>)];

  static Future<T?> _orNull<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// Une commande garde le même `commandId` d'un essai à l'autre : si la réponse s'est perdue,
  /// le serveur renvoie le résultat déjà enregistré au lieu d'agir deux fois.
  Future<dynamic> _command(String path, Map<String, dynamic> body) async {
    final withId = {...body, 'commandId': const Uuid().v4()};
    for (var attempt = 1;; attempt++) {
      try {
        return await _send('POST', path, withId);
      } on NetworkException {
        if (attempt == 3) rethrow;
        await Future<void>.delayed(retryDelay);
      }
    }
  }

  Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final sentToken = token;
    final request = http.Request(method, Uri.parse('$baseUrl$path'));
    if (sentToken != null) request.headers['authorization'] = 'Bearer $sentToken';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request)).timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw NetworkException();
    } on http.ClientException {
      throw NetworkException();
    }
    final json = response.body.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode < 300) return json;

    final details = json is Map<String, dynamic> ? json : <String, dynamic>{};
    final message = details['message'];
    final code = message is String ? message : (details['error'] as String? ?? 'http_${response.statusCode}');
    if (response.statusCode == 401 && sentToken != null && sentToken == token) onSessionExpired?.call();
    throw ApiException(response.statusCode, code, details);
  }
}
