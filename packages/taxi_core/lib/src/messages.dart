import 'api.dart';
import 'models.dart';

const _errors = {
  'bad_credentials': 'Adresse ou mot de passe incorrect.',
  'email_taken': 'Cette adresse a déjà un compte. Connecte-toi.',
  'session_expired': 'Ta session a expiré. Reconnecte-toi.',
  'wrong_app_client': 'Ce compte est un compte chauffeur. Ouvre l’application chauffeur.',
  'wrong_app_driver': 'Ce compte n’est pas un compte chauffeur.',
  'account_suspended': 'Ton compte est suspendu. Tu peux terminer ce qui est en cours.',
  'validation': 'Vérifie les champs saisis.',
  'ride_not_available': 'Ce taxi n’est plus disponible. Relance la recherche.',
  'active_booking_exists': 'Tu as déjà une réservation en cours.',
  'places_indisponibles': 'Il ne reste plus assez de places.',
  'expired': 'La demande a expiré.',
  'state_cancelled': 'Le client a annulé.',
  'dossier_not_approved': 'Ton dossier doit être approuvé avant de partir.',
  'dossier_under_review': 'Le dossier est en cours d’examen.',
  'ride_open': 'Clôture la course avant de modifier le dossier.',
  'capacity_exceeds_vehicle': 'Ce véhicule n’a pas autant de places.',
  'vehicle_already_in_use': 'Ce véhicule est déjà en course avec un autre chauffeur.',
  'ride_already_open': 'Une course est déjà ouverte.',
  'line_not_published': 'Cette ligne n’est plus publiée.',
  'active_bookings': 'Dépose tous les groupes et réponds aux demandes avant de clôturer.',
  'already_reviewed': 'Tu as déjà noté ce trajet.',
  'report_already_open': 'Un signalement est déjà en cours pour ce trajet.',
};

String errorText(Object error) {
  if (error is NetworkException) return 'Pas de réponse du serveur. Vérifie ta connexion, puis réessaie.';
  if (error is ApiException) {
    if (error.code == 'missing_documents') {
      final missing = [for (final t in error.body['missing'] as List) dossierDocuments[t] ?? t];
      return 'Il manque : ${missing.join(', ')}.';
    }
    return _errors[error.code] ?? 'Action impossible (${error.code}).';
  }
  return 'Une erreur est survenue. Réessaie.';
}

String bookingStateText(Booking b) => switch (b.state) {
      'pending' => 'En attente',
      'accepted' => 'Acceptée',
      'approaching' => 'Taxi en approche',
      'on_board' => 'À bord',
      'dropped' => 'Terminée',
      'cancelled' => 'Annulée',
      'expired' => 'Sans réponse',
      'refused' => b.refusalReason == 'places_indisponibles' ? 'Plus de places' : 'Refusée',
      _ => b.state,
    };

String durationText(int seconds) => seconds < 60 ? 'moins de 1 min' : '${(seconds / 60).round()} min';
String passengersText(int n) => n == 1 ? '1 passager' : '$n passagers';
String seatsText(int n) => n <= 1 ? '$n place libre' : '$n places libres';
