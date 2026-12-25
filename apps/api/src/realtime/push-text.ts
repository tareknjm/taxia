export type Locale = 'fr' | 'ar';

const pax = (n: number, locale: Locale) =>
  locale === 'ar' ? (n === 1 ? 'راكب واحد' : n === 2 ? 'راكبان' : `${n} ركاب`) : `${n} passager${n > 1 ? 's' : ''}`;

/** Texte de la notification push, dans la langue du compte. Sans événement connu : un texte générique. */
export function pushText(event: string, payload: Record<string, unknown>, locale: Locale): { title: string; body: string } {
  const n = Number(payload.partySize ?? 1);
  const ref = String(payload.reference ?? '');
  const ar = locale === 'ar';
  const t = (fr: [string, string], a: [string, string]) => {
    const [title, body] = ar ? a : fr;
    return { title, body };
  };
  switch (event) {
    case 'booking.pending':
      return t(['Nouvelle demande', `${pax(n, locale)} · ${ref}. Réponds dans 30 s.`], ['طلب جديد', `${pax(n, locale)} · ${ref}. أجب خلال 30 ثانية.`]);
    case 'booking.accepted':
      return t(['Demande acceptée', 'Ton taxi arrive. Suis-le en direct.'], ['تم قبول الطلب', 'سيارتك في الطريق. تابعها مباشرة.']);
    case 'booking.refused':
      return t(['Demande refusée', 'Relance la recherche : un autre taxi est peut-être libre.'], ['تم رفض الطلب', 'أعد البحث: قد تتوفر سيارة أخرى.']);
    case 'booking.approaching':
      return t(['Ton taxi est en approche', 'Prépare-toi à l’embarquement.'], ['سيارتك تقترب', 'استعد للصعود.']);
    case 'booking.arrived':
      return t(['Ton taxi est là', 'Rejoins-le vite : il ne peut pas attendre longtemps.'], ['سيارتك وصلت', 'التحق بها بسرعة: لا يمكنها الانتظار طويلًا.']);
    case 'booking.no_show':
      return t(['Ton taxi est reparti', 'Le chauffeur t’a attendu sans te voir. Tu peux relancer la recherche.'], ['غادرت سيارتك', 'انتظرك السائق ولم يجدك. يمكنك إعادة البحث.']);
    case 'booking.on_board':
      return t(['Bon voyage', 'Tu es à bord.'], ['رحلة موفقة', 'أنت على متن السيارة.']);
    case 'booking.dropped':
      return t(['Trajet terminé', 'Note ton trajet en un geste.'], ['انتهت الرحلة', 'قيّم رحلتك بلمسة.']);
    case 'booking.cancelled':
      // Avec un motif, c'est le chauffeur qui a annulé et le client qui lit.
      if (payload.reason)
        return t(['Le chauffeur a annulé', 'Relance la recherche : un autre taxi est peut-être libre.'], ['ألغى السائق', 'أعد البحث: قد تتوفر سيارة أخرى.']);
      return t(['Réservation annulée', `${pax(n, locale)} · ${ref}`], ['تم إلغاء الحجز', `${pax(n, locale)} · ${ref}`]);
    case 'booking.expired':
      return t(['Demande expirée', 'Sans réponse à temps. Tu peux relancer.'], ['انتهى الطلب', 'لم يُجَب في الوقت المناسب. يمكنك إعادة المحاولة.']);
    case 'report.closed':
      return t(['Signalement traité', `${ref} : une décision a été rendue.`], ['تمت معالجة البلاغ', `${ref}: صدر قرار بشأنه.`]);
    case 'account.suspended':
      return t(['Compte suspendu', 'Tu peux terminer ce qui est en cours.'], ['تم تعليق الحساب', 'يمكنك إنهاء ما هو جارٍ.']);
    case 'account.reinstated':
      return t(['Compte rétabli', 'Tu peux de nouveau utiliser Blasa.'], ['تمت إعادة تفعيل الحساب', 'يمكنك استخدام بلاصة من جديد.']);
    default:
      return t(['Blasa', 'Du nouveau dans ton compte.'], ['بلاصة', 'جديد في حسابك.']);
  }
}
