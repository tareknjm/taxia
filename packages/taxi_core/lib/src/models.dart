import 'package:latlong2/latlong.dart';

typedef Json = Map<String, dynamic>;

LatLng _point(dynamic json) => LatLng((json['lat'] as num).toDouble(), (json['lon'] as num).toDouble());

class User {
  User.fromJson(Json j)
      : id = j['id'],
        email = j['email'],
        name = j['displayName'],
        role = j['role'],
        suspended = j['state'] == 'suspended';
  final String id, email, name, role;
  final bool suspended;
}

class City {
  City.fromJson(Json j)
      : id = j['id'],
        name = j['name'];
  final int id;
  final String name;
}

class Stop {
  Stop.fromJson(Json j)
      : name = j['name'],
        nameAr = j['nameAr'],
        at = _point(j);
  final String name;
  final String? nameAr;
  final LatLng at;

  /// Le nom arabe s'il existe, sinon le français.
  String nameFor(bool ar) => ar ? (nameAr ?? name) : name;
}

class TaxiLine {
  TaxiLine.fromJson(Json j)
      : id = j['id'],
        cityId = j['cityId'],
        label = j['label'],
        labelAr = j['labelAr'],
        direction = j['direction'],
        directionAr = j['directionAr'],
        path = [
          for (final c in j['coordinates'] as List)
            LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
        ],
        stops = [for (final s in j['stops'] as List) Stop.fromJson(s)];
  final String id, label, direction;
  final String? directionAr, labelAr;

  /// Le nom arabe s'il a été saisi, sinon le français.
  String directionFor(bool ar) => ar ? (directionAr ?? direction) : direction;
  String labelFor(bool ar) => ar ? (labelAr ?? label) : label;
  final int cityId;
  final List<LatLng> path;
  final List<Stop> stops;
}

const dossierDocuments = {
  'permis': 'Permis de conduire',
  'carte_grise': 'Carte grise',
  'agrement': 'Agrément',
  'assurance': 'Assurance',
};

class Dossier {
  Dossier.fromJson(Json j)
      : state = j['state'],
        licenseNumber = j['licenseNumber'],
        reason = j['decisionReason'],
        plate = j['vehicle']['plate'],
        model = j['vehicle']['model'],
        maxSeats = j['vehicle']['maxSeats'],
        documents = {for (final d in j['documents'] as List) d['type'] as String: d['ref'] as String};
  final String state, licenseNumber, plate, model;
  final String? reason;
  final int maxSeats;
  final Map<String, String> documents;
}

class Ride {
  Ride.fromJson(Json j)
      : id = j['id'],
        lineId = j['lineId'],
        label = j['label'],
        labelAr = j['labelAr'],
        direction = j['direction'],
        directionAr = j['directionAr'],
        capacity = j['capacity'],
        committed = j['committedSeats'],
        onboard = j['onboardSeats'],
        walkIns = j['walkInSeats'] ?? 0,
        returnDirection = j['returnDirection'],
        returnDirectionAr = j['returnDirectionAr'],
        free = j['freeSeats'],
        lastSeq = (j['lastSeq'] as num).toInt();
  final String id, lineId, label, direction;
  final String? directionAr, labelAr;

  /// Le nom arabe s'il a été saisi, sinon le français.
  String directionFor(bool ar) => ar ? (directionAr ?? direction) : direction;
  String labelFor(bool ar) => ar ? (labelAr ?? label) : label;
  /// Sens inverse publié, où l'on peut repartir au terminus ; `null` s'il n'y en a pas.
  final String? returnDirection, returnDirectionAr;
  String? returnDirectionFor(bool ar) => ar ? (returnDirectionAr ?? returnDirection) : returnDirection;

  /// [walkIns] : passagers pris dans la rue, sans l'application.
  final int capacity, committed, onboard, walkIns, free, lastSeq;
}

class TaxiOption {
  TaxiOption.fromJson(Json j)
      : rideId = j['rideId'],
        direction = j['direction'],
        directionAr = j['directionAr'],
        driverName = j['driverName'],
        vehicleModel = j['vehicleModel'],
        freeSeats = j['freeSeats'],
        direct = j['kind'] == 'direct',
        etaSec = j['etaSec'],
        detourSec = j['detourSec'],
        rating = (j['rating'] as num?)?.toDouble(),
        ratingCount = j['ratingCount'],
        position = _point(j['position']);
  final String rideId, direction, driverName, vehicleModel;
  final String? directionAr;

  /// Le nom arabe s'il a été saisi, sinon le français.
  String directionFor(bool ar) => ar ? (directionAr ?? direction) : direction;
  final int freeSeats, etaSec, detourSec, ratingCount;
  final bool direct;
  final double? rating;

  /// Approchée à 100 m environ : la position exacte arrive après l'acceptation.
  final LatLng position;
}

class Booking {
  Booking.fromJson(Json j, {DateTime? receivedAt})
      : id = j['id'],
        reference = j['reference'],
        state = j['state'],
        version = j['version'],
        partySize = j['partySize'],
        refusalReason = j['refusalReason'],
        direction = j['direction'],
        directionAr = j['directionAr'],
        driverName = j['driverName'],
        clientName = j['clientName'],
        reviewed = j['reviewed'],
        createdAt = DateTime.parse(j['createdAt']).toLocal(),
        pickup = _point(j['pickup']),
        dropoff = _point(j['dropoff']),
        _secondsLeft = j['secondsLeft'],
        _waitLeft = j['waitLeft'],
        _receivedAt = receivedAt ?? DateTime.now();

  final String id, reference, state, direction, driverName, clientName;
  final String? directionAr;

  /// Le nom arabe s'il a été saisi, sinon le français.
  String directionFor(bool ar) => ar ? (directionAr ?? direction) : direction;
  final String? refusalReason;
  final int version, partySize;
  final bool reviewed;
  final DateTime createdAt, _receivedAt;
  final LatLng pickup, dropoff;
  final int? _secondsLeft, _waitLeft;

  bool get pending => state == 'pending';
  bool get active => const {'pending', 'accepted', 'approaching', 'on_board'}.contains(state);

  /// Le chauffeur a renoncé à ce groupe après l'avoir accepté.
  bool get cancelledByDriver => state == 'cancelled' && refusalReason != null;

  /// Taxi sur place : secondes d'attente encore dues au client. `null` tant qu'il n'est pas arrivé.
  int? waitLeft([DateTime? now]) {
    if (_waitLeft == null) return null;
    final left = _waitLeft - (now ?? DateTime.now()).difference(_receivedAt).inSeconds;
    return left < 0 ? 0 : left;
  }

  /// Calculé depuis la réception : une horloge de téléphone déréglée ne fausse pas le décompte.
  int secondsLeft([DateTime? now]) {
    final left = (_secondsLeft ?? 0) - (now ?? DateTime.now()).difference(_receivedAt).inSeconds;
    return left < 0 ? 0 : left;
  }
}

/// Taxi suivi en direct, entre l'acceptation et la montée.
class TaxiView {
  TaxiView.fromJson(Json j, {DateTime? receivedAt})
      : bookingId = j['bookingId'],
        rideId = j['rideId'],
        driverName = j['driverName'],
        vehicleModel = j['vehicleModel'],
        plate = j['plate'],
        seq = (j['seq'] as num).toInt(),
        etaSec = j['etaSec'],
        at = j['lon'] == null ? null : _point(j),
        _ageSec = j['ageSec'],
        _receivedAt = receivedAt ?? DateTime.now();

  static const staleAfterSec = 20;

  final String bookingId, rideId, driverName, vehicleModel, plate;
  final int seq;
  final int? etaSec, _ageSec;
  final LatLng? at;
  final DateTime _receivedAt;

  int? ageSec([DateTime? now]) =>
      _ageSec == null ? null : _ageSec + (now ?? DateTime.now()).difference(_receivedAt).inSeconds;
  bool stale([DateTime? now]) => (ageSec(now) ?? staleAfterSec + 1) > staleAfterSec;

  /// Une mesure en retard ne fait jamais reculer le taxi (BF4-RG02).
  bool supersedes(TaxiView? shown) => shown == null || shown.bookingId != bookingId || seq > shown.seq;
}

class Report {
  Report.fromJson(Json j)
      : reference = j['reference'],
        bookingReference = j['bookingReference'],
        reason = j['reason'],
        state = j['state'],
        decision = j['decision'];
  final String reference, bookingReference, reason, state;
  final String? decision;
}

/// Un créneau conseillé : où davantage de passagers sont attendus (BF6-US04).
class Hotspot {
  Hotspot.fromJson(Json j)
      : lineId = j['lineId'],
        label = j['label'],
        labelAr = j['labelAr'],
        direction = j['direction'],
        directionAr = j['directionAr'],
        hour = j['hour'],
        expectedPax = (j['expectedPax'] as num).toDouble();
  final String lineId, label, direction;
  final String? directionAr, labelAr;

  /// Le nom arabe s'il a été saisi, sinon le français.
  String directionFor(bool ar) => ar ? (directionAr ?? direction) : direction;
  String labelFor(bool ar) => ar ? (labelAr ?? label) : label;
  final int hour;
  final double expectedPax;
}

/// Créneaux conseillés, ou « prévision indisponible » : l'app ne dépend jamais de ce module (BF6-RG03).
class Hotspots {
  const Hotspots.unavailable()
      : available = false,
        origin = null,
        slots = const [];
  Hotspots.fromJson(Json j)
      : available = j['available'] == true,
        origin = j['origin'],
        slots = [for (final s in (j['slots'] as List? ?? const [])) Hotspot.fromJson(s)];
  final bool available;

  /// `real`, `simulated` ou `mixed` : une estimation simulée est dite comme telle.
  final String? origin;
  final List<Hotspot> slots;
}
