import 'package:latlong2/latlong.dart';

import 'models.dart';

/// Modèles du back-office (comptes admin et support). Les dates arrivent en ISO 8601 et sont gardées en heure locale.
DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();
/// Résultat enregistré d'une commande : l'état obtenu, ou le code d'erreur.
String? _outcome(dynamic r) => r is Map ? (r['error'] ?? r['message'] ?? r['state'])?.toString() : r?.toString();
List<Json> _maps(dynamic v) => [for (final e in (v as List? ?? const [])) e as Json];

/// Dossier chauffeur vu par l'administration (BF1).
class AdminDossier {
  AdminDossier.fromJson(Json j)
      : id = j['id'],
        driverId = j['driverId'],
        driverName = j['driverName'],
        state = j['state'],
        licenseNumber = j['licenseNumber'],
        reason = j['decisionReason'],
        decidedAt = _date(j['decidedAt']),
        plate = j['vehicle']['plate'],
        model = j['vehicle']['model'],
        maxSeats = j['vehicle']['maxSeats'],
        documents = {for (final d in j['documents'] as List) d['type'] as String: d['ref'] as String},
        history = [
          for (final h in _maps(j['history'])) (decision: h['decision'] as String, reason: h['reason'] as String?, at: _date(h['decidedAt'])),
        ];
  final String id, driverId, driverName, state, licenseNumber, plate, model;
  final String? reason;
  final DateTime? decidedAt;
  final int maxSeats;
  final Map<String, String> documents;
  final List<({String decision, String? reason, DateTime? at})> history;

  /// Pièces obligatoires absentes, dans l'ordre du formulaire.
  List<String> get missing => [for (final t in dossierDocuments.keys) if (!documents.containsKey(t)) t];
}

/// Signalement dans la file du support (BF5).
class ReportSummary {
  ReportSummary.fromJson(Json j)
      : id = j['id'],
        reference = j['reference'],
        bookingReference = j['bookingReference'],
        reason = j['reason'],
        state = j['state'],
        agentName = j['agentName'],
        createdAt = _date(j['createdAt'])!;
  final String id, reference, bookingReference, reason, state;
  final String? agentName;
  final DateTime createdAt;
}

/// Une personne liée à un signalement : le client ou le chauffeur, avec l'état de son compte.
class ReportParty {
  ReportParty.fromJson(Json j)
      : id = j['id'],
        name = j['name'],
        state = j['state'],
        plate = j['plate'];
  final String id, name, state;
  final String? plate;
  bool get suspended => state == 'suspended';
}

/// Dossier complet d'un signalement : réservation, chronologie, actions du support et décisions sur les comptes.
class ReportDetail {
  ReportDetail.fromJson(Json j)
      : id = j['id'],
        reference = j['reference'],
        reason = j['reason'],
        state = j['state'],
        decision = j['decision'],
        createdAt = _date(j['createdAt'])!,
        decidedAt = _date(j['decidedAt']),
        decidedBy = j['decidedBy'],
        agentId = j['agentId'],
        agentName = j['agentName'],
        bookingReference = j['booking']['reference'],
        bookingState = j['booking']['state'],
        partySize = j['booking']['partySize'],
        line = j['booking']['label'],
        direction = j['booking']['direction'],
        bookedAt = _date(j['booking']['createdAt'])!,
        client = ReportParty.fromJson(j['client']),
        driver = ReportParty.fromJson(j['driver']),
        timeline = [
          for (final t in _maps(j['timeline'])) (kind: t['kind'] as String, by: t['by'] as String, result: _outcome(t['result']), at: _date(t['at'])!),
        ],
        actions = [
          for (final a in _maps(j['actions'])) (kind: a['kind'] as String, agent: a['agent'] as String, note: a['note'] as String?, at: _date(a['at'])!),
        ],
        accountDecisions = [
          for (final d in _maps(j['accountDecisions']))
            (userId: d['userId'] as String, decision: d['decision'] as String, reason: d['reason'] as String?, agent: d['agent'] as String, at: _date(d['at'])!),
        ];
  final String id, reference, reason, state, bookingReference, bookingState, line, direction;
  final String? decision, decidedBy, agentId, agentName;
  final DateTime createdAt, bookedAt;
  final DateTime? decidedAt;
  final int partySize;
  final ReportParty client, driver;
  /// Commandes de la réservation, dans l'ordre ; [result] : état obtenu, ou code d'erreur.
  final List<({String kind, String by, String? result, DateTime at})> timeline;
  final List<({String kind, String agent, String? note, DateTime at})> actions;
  final List<({String userId, String decision, String? reason, String agent, DateTime at})> accountDecisions;
}

/// Ligne telle que l'administration la voit : brouillons compris, avec version et longueur.
class AdminLine {
  AdminLine.fromJson(Json j)
      : line = TaxiLine.fromJson(j),
        version = j['version'],
        published = j['published'],
        lengthM = (j['lengthM'] as num).round();
  final TaxiLine line;
  final int version, lengthM;
  final bool published;
}

/// Une case du tableau de demande : une ligne, un jour, une heure (BF6-US01).
class DemandRow {
  DemandRow.fromJson(Json j)
      : lineId = j['lineId'],
        label = j['label'],
        direction = j['direction'],
        date = j['date'],
        hour = j['hour'],
        requests = j['requests'],
        passengersRequested = j['passengersRequested'],
        seatsAccepted = j['seatsAccepted'],
        passengersTransported = j['passengersTransported'];
  final String lineId, label, direction, date;
  final int hour, requests, passengersRequested, seatsAccepted, passengersTransported;
}

class DemandStats {
  DemandStats.fromJson(Json j)
      : source = j['source'],
        rows = [for (final r in _maps(j['rows'])) DemandRow.fromJson(r)],
        requests = j['total']['requests'],
        passengersRequested = j['total']['passengersRequested'],
        seatsAccepted = j['total']['seatsAccepted'],
        passengersTransported = j['total']['passengersTransported'];
  final String source;
  final List<DemandRow> rows;
  final int requests, passengersRequested, seatsAccepted, passengersTransported;

  /// Passagers demandés par heure de la journée, toutes lignes et tous jours confondus.
  List<int> get byHour {
    final h = List.filled(24, 0);
    for (final r in rows) {
      h[r.hour] += r.passengersRequested;
    }
    return h;
  }
}

/// Une case du tableau observé / prévu (BF6-US03). `null` : pas de valeur pour ce créneau.
class ForecastRow {
  ForecastRow.fromJson(Json j)
      : lineId = j['lineId'],
        label = j['label'],
        direction = j['direction'],
        date = j['date'],
        hour = j['hour'],
        observed = (j['observed'] as num?)?.toDouble(),
        forecast = (j['forecast'] as num?)?.toDouble(),
        origin = j['forecastOrigin'];
  final String lineId, label, direction, date;
  final int hour;
  final double? observed, forecast;
  final String? origin;
}

class ForecastTable {
  ForecastTable.fromJson(Json j)
      : available = j['available'],
        origin = j['origin'],
        modelVersion = j['modelVersion'],
        rows = [for (final r in _maps(j['rows'])) ForecastRow.fromJson(r)];
  final bool available;
  final String? origin;
  final String modelVersion;
  final List<ForecastRow> rows;
}

/// Résultat d'un calcul de prévision : lignes calculées, et celles écartées faute d'historique.
class ForecastRun {
  ForecastRun.fromJson(Json j)
      : linesComputed = j['linesComputed'],
        minEvents = j['minEvents'],
        skipped = [for (final s in _maps(j['skipped'])) (label: s['label'] as String, observations: s['observations'] as int)];
  final int linesComputed, minEvents;
  final List<({String label, int observations})> skipped;
}

/// Brouillon de ligne saisi sur la carte : un tracé, et parmi ses points ceux qui sont des arrêts.
class LineDraft {
  final List<LatLng> path = [];

  /// Nom de l'arrêt (français, puis arabe facultatif) par indice de point du tracé.
  final Map<int, ({String name, String? nameAr})> stops = {};

  Json toJson({required int cityId, required String label, required String direction, String? labelAr, String? directionAr}) => {
        'cityId': cityId,
        'label': label,
        'direction': direction,
        if (labelAr != null && labelAr.isNotEmpty) 'labelAr': labelAr,
        if (directionAr != null && directionAr.isNotEmpty) 'directionAr': directionAr,
        'coordinates': [for (final p in path) [p.longitude, p.latitude]],
        'stops': [
          for (final i in (stops.keys.toList()..sort()))
            {
              'name': stops[i]!.name,
              if (stops[i]!.nameAr != null && stops[i]!.nameAr!.isNotEmpty) 'nameAr': stops[i]!.nameAr,
              'lon': path[i].longitude,
              'lat': path[i].latitude,
            },
        ],
      };
}
