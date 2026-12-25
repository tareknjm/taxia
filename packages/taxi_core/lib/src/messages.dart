import 'api.dart';
import 'models.dart';

/// Textes de l'interface en français et en arabe. Le paramètre [ar] choisit la langue.
const _errors = {
  'bad_credentials': ('Adresse ou mot de passe incorrect.', 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'),
  'email_taken': ('Cette adresse a déjà un compte. Connecte-toi.', 'هذا البريد لديه حساب بالفعل. سجّل الدخول.'),
  'session_expired': ('Ta session a expiré. Reconnecte-toi.', 'انتهت جلستك. سجّل الدخول من جديد.'),
  'wrong_app_client': ('Ce compte est un compte chauffeur. Ouvre l’application chauffeur.', 'هذا حساب سائق. افتح تطبيق السائق.'),
  'wrong_app_driver': ('Ce compte n’est pas un compte chauffeur.', 'هذا الحساب ليس حساب سائق.'),
  'account_suspended': ('Ton compte est suspendu. Tu peux terminer ce qui est en cours.', 'حسابك معلّق. يمكنك إنهاء ما هو جارٍ.'),
  'validation': ('Vérifie les champs saisis.', 'تحقق من الحقول المُدخلة.'),
  'ride_not_available': ('Ce taxi n’est plus disponible. Relance la recherche.', 'هذه السيارة لم تعد متاحة. أعد البحث.'),
  'active_booking_exists': ('Tu as déjà une réservation en cours.', 'لديك حجز جارٍ بالفعل.'),
  'places_indisponibles': ('Il ne reste plus assez de places.', 'لم تعد هناك مقاعد كافية.'),
  'expired': ('La demande a expiré.', 'انتهى الطلب.'),
  'state_cancelled': ('Le client a annulé.', 'ألغى الزبون الطلب.'),
  'dossier_not_approved': ('Ton dossier doit être approuvé avant de partir.', 'يجب قبول ملفك قبل الانطلاق.'),
  'dossier_under_review': ('Le dossier est en cours d’examen.', 'الملف قيد المراجعة.'),
  'ride_open': ('Clôture la course avant de modifier le dossier.', 'أنهِ الرحلة قبل تعديل الملف.'),
  'capacity_exceeds_vehicle': ('Ce véhicule n’a pas autant de places.', 'هذه السيارة لا تتسع لهذا العدد.'),
  'vehicle_already_in_use': ('Ce véhicule est déjà en course avec un autre chauffeur.', 'هذه السيارة في رحلة مع سائق آخر.'),
  'ride_already_open': ('Une course est déjà ouverte.', 'هناك رحلة مفتوحة بالفعل.'),
  'line_not_published': ('Cette ligne n’est plus publiée.', 'هذا الخط لم يعد منشورًا.'),
  'state_no_show': ('Ce passager a déjà été déclaré absent.', 'تم تسجيل غياب هذا الراكب من قبل.'),
  'taxi_not_arrived': ('Rejoins d’abord le point de montée.', 'توجّه أولًا إلى نقطة الصعود.'),
  'wait_not_over': ('Attends encore un peu : le passager a 2 minutes pour te rejoindre.', 'انتظر قليلًا: لدى الراكب دقيقتان للالتحاق بك.'),
  'no_return_line': ('Le sens inverse de cette ligne n’est pas publié.', 'الاتجاه المعاكس لهذا الخط غير منشور.'),
  'ride_closed': ('Cette course est déjà clôturée.', 'هذه الرحلة منتهية بالفعل.'),
  'active_bookings': ('Dépose tous les groupes et réponds aux demandes avant de clôturer.', 'أنزل كل المجموعات وأجب عن الطلبات قبل الإنهاء.'),
  'already_reviewed': ('Tu as déjà noté ce trajet.', 'لقد قيّمت هذه الرحلة من قبل.'),
  'report_already_open': ('Un signalement est déjà en cours pour ce trajet.', 'هناك بلاغ جارٍ لهذه الرحلة.'),
  // Back-office
  'dossier_not_submitted': ('Ce dossier n’est plus en attente : il a déjà été traité.', 'هذا الملف لم يعد في الانتظار: تمت معالجته.'),
  'report_closed': ('Ce signalement est déjà clos.', 'هذا البلاغ مغلق بالفعل.'),
  'report_not_assigned_to_you': ('Prends d’abord ce signalement en charge.', 'تكفّل بهذا البلاغ أولًا.'),
  'account_not_active': ('Ce compte est déjà suspendu.', 'هذا الحساب معلّق بالفعل.'),
  'account_not_suspended': ('Ce compte n’est pas suspendu.', 'هذا الحساب غير معلّق.'),
  'line_not_found': ('Ligne introuvable.', 'الخط غير موجود.'),
  'concurrent_publication': ('Une autre version vient d’être publiée. Recharge la liste.', 'نُشرت نسخة أخرى للتو. أعد تحميل القائمة.'),
  'concurrent_version': ('Une autre version vient d’être créée. Recharge la liste.', 'أُنشئت نسخة أخرى للتو. أعد تحميل القائمة.'),
  'empty_line': ('Le tracé est trop court.', 'المسار قصير جدًا.'),
  'stop_off_line': ('Un arrêt est trop loin du tracé (plus de 200 m).', 'محطة بعيدة جدًا عن المسار (أكثر من 200 م).'),
  'stop_out_of_order': ('Les arrêts doivent suivre le sens du tracé.', 'يجب أن تتبع المحطات اتجاه المسار.'),
  'same_direction': ('Le sens inverse doit avoir un autre nom de sens.', 'يجب أن يحمل الاتجاه المعاكس اسمًا آخر.'),
  'city_exists': ('Cette ville existe déjà.', 'هذه المدينة موجودة بالفعل.'),
};

const dossierDocumentsAr = {
  'permis': 'رخصة السياقة',
  'carte_grise': 'البطاقة الرمادية',
  'agrement': 'رخصة الثقة',
  'assurance': 'التأمين',
};

String errorText(Object error, {bool ar = false}) {
  if (error is NetworkException) {
    return ar ? 'لا يوجد رد من الخادم. تحقق من اتصالك ثم حاول مجددًا.' : 'Pas de réponse du serveur. Vérifie ta connexion, puis réessaie.';
  }
  if (error is ApiException) {
    if (error.code == 'missing_documents') {
      final labels = ar ? dossierDocumentsAr : dossierDocuments;
      final missing = [for (final t in error.body['missing'] as List) labels[t] ?? t];
      return ar ? 'ينقص: ${missing.join('، ')}.' : 'Il manque : ${missing.join(', ')}.';
    }
    if (error.code == 'too_many_attempts') {
      final s = (error.body['retryAfterS'] as num?)?.ceil() ?? 60;
      final m = (s / 60).ceil();
      return ar
          ? 'محاولات كثيرة. حاول مجددًا بعد ${m <= 1 ? 'دقيقة' : '$m دقائق'}.'
          : 'Trop d’essais. Réessaie dans ${m <= 1 ? '1 minute' : '$m minutes'}.';
    }
    final known = _errors[error.code];
    if (known != null) return ar ? known.$2 : known.$1;
    return ar ? 'تعذّر تنفيذ الإجراء (${error.code}).' : 'Action impossible (${error.code}).';
  }
  return ar ? 'حدث خطأ. حاول مجددًا.' : 'Une erreur est survenue. Réessaie.';
}

String bookingStateText(Booking b, {bool ar = false}) {
  final (fr, a) = switch (b.state) {
    'pending' => ('En attente', 'في الانتظار'),
    'accepted' => ('Acceptée', 'مقبول'),
    'approaching' => ('Taxi en approche', 'السيارة في الطريق'),
    'on_board' => ('À bord', 'على متن السيارة'),
    'dropped' => ('Terminée', 'انتهت'),
    'cancelled' => b.cancelledByDriver ? ('Annulée par le chauffeur', 'ألغاها السائق') : ('Annulée', 'ملغاة'),
    'no_show' => ('Passager absent', 'راكب غائب'),
    'expired' => ('Sans réponse', 'بدون رد'),
    'refused' => b.refusalReason == 'places_indisponibles' ? ('Plus de places', 'لا مقاعد') : ('Refusée', 'مرفوض'),
    _ => (b.state, b.state),
  };
  return ar ? a : fr;
}

String durationText(int seconds, {bool ar = false}) {
  if (seconds < 60) return ar ? 'أقل من دقيقة' : 'moins de 1 min';
  final m = (seconds / 60).round();
  return ar ? '$m د' : '$m min';
}

String passengersText(int n, {bool ar = false}) {
  if (!ar) return n == 1 ? '1 passager' : '$n passagers';
  return switch (n) { 1 => 'راكب واحد', 2 => 'راكبان', <= 10 => '$n ركاب', _ => '$n راكبًا' };
}

String seatsText(int n, {bool ar = false}) {
  if (!ar) return n <= 1 ? '$n place libre' : '$n places libres';
  return switch (n) { 0 => 'لا مقاعد شاغرة', 1 => 'مقعد شاغر', 2 => 'مقعدان شاغران', <= 10 => '$n مقاعد شاغرة', _ => '$n مقعدًا شاغرًا' };
}
