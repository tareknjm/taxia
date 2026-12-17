import 'package:flutter/material.dart';
import 'package:taxi_ui/taxi_ui.dart';

import 'kit.dart';
import 'mock_map.dart';
import 'proto.dart';

const _gStart = ('Premiers pas', 'البداية');
const _gSearch = ('Chercher un taxi', 'البحث عن سيارة أجرة');
const _gTrip = ('Le trajet', 'الرحلة');
const _gEnd = ('Fin de trajet', 'نهاية الرحلة');
const _gAccount = ('Compte et aide', 'الحساب والمساعدة');

Widget _map(BuildContext c, {bool me = true, bool route = false, bool taxis = false, double? taxiAt, bool zoomed = false, bool stale = false, (double, double)? traveled}) => MockMap(
      zoomed: zoomed,
      stale: stale,
      traveled: traveled,
      marks: [
        if (route) ...[
          MapMark.onLine(MarkKind.pickup, 0.22, label: 'Agdal'),
          MapMark.onLine(MarkKind.dropoff, 0.88, label: 'Hay Riad'),
        ],
        if (me && !route) MapMark.onLine(MarkKind.me, 0.5),
        if (taxis) ...[MapMark.onLine(MarkKind.taxi, 0.3), MapMark.onLine(MarkKind.taxi, 0.72)],
        if (taxiAt != null) MapMark.onLine(MarkKind.taxi, taxiAt),
      ],
    );

Widget _bar(BuildContext c, {String? back}) => MapButton(icon: Icons.arrow_back_rounded, tooltip: c.t('Retour', 'رجوع'), to: back);

Widget _taxiCard(BuildContext c, {required String eta, required bool direct, required int seats, double? rating = 4.8}) => TaxiOptionCard(
      etaText: eta,
      driverName: 'Hassan',
      vehicle: 'Dacia Lodgy',
      rating: rating,
      ratingCount: 128,
      newLabel: c.t('Nouveau', 'جديد'),
      kindText: direct ? c.t('Trajet direct', 'رحلة مباشرة') : c.t('Avec arrêts', 'مع توقفات'),
      seatsText: seatsFree(c, seats),
      direct: direct,
      requestLabel: c.t('Demander ma place', 'اطلب مقعدي'),
      onRequest: () async => c.go('c.seats'),
    );

String _min(BuildContext c, int n) => c.arabic
    ? 'يصل خلال ${n == 1 ? 'دقيقة' : n == 2 ? 'دقيقتين' : n <= 10 ? '$n دقائق' : '$n دقيقة'}'
    : 'Arrive dans $n min';

Widget _otp(BuildContext c, {required bool error}) {
  final cc = c.colors;
  final text = Theme.of(c).textTheme;
  final digits = ['4', '8', '2', '', '', ''];
  return PScaffold(
    title: c.t('Vérification', 'التحقق'),
    body: PBody([
      Text(c.t('Entre le code reçu par SMS', 'أدخل الرمز الذي وصلك برسالة نصية'), style: text.headlineSmall),
      Text('+212 6 12 34 56 78', style: text.bodyLarge?.copyWith(color: cc.muted), textDirection: TextDirection.ltr),
      if (error) StatusBanner(c.t('Code incorrect. Il te reste 2 essais.', 'الرمز غير صحيح. بقيت لك محاولتان.'), tone: BlasaTone.danger),
      Directionality(
        textDirection: TextDirection.ltr,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [
          for (final d in digits)
            Container(
              width: 48,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: cc.surface,
                borderRadius: BorderRadius.circular(BlasaRadii.m),
                border: Border.all(color: error ? cc.danger : (d.isEmpty && digits.indexOf(d) == 3 ? cc.text : cc.border), width: error ? 2 : 1.5),
              ),
              child: Text(error ? '•' : d, style: text.headlineSmall),
            ),
        ]),
      ),
      Center(child: Text(c.t('Renvoyer le code dans 0:24', 'إعادة إرسال الرمز بعد 0:24'), style: text.bodyMedium?.copyWith(color: cc.muted))),
    ]),
    bottom: BlasaButton(c.t('Vérifier', 'تحقق'), onPressed: () => c.go('c.name')),
  );
}

Widget _requesting(BuildContext c) => MapSheet(
      map: _map(c, route: true),
      leading: _bar(c),
      sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        Row(spacing: 16, children: [
          const LoopRing(color: BlasaPalette.nuit),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.t('On prévient Hassan…', 'نُنبّه حسن…'), style: Theme.of(c).textTheme.titleLarge),
              Text(c.t('Il a 15 secondes pour répondre.', 'أمامه 15 ثانية للرد.'), style: Theme.of(c).textTheme.bodyMedium?.copyWith(color: c.colors.muted)),
            ]),
          ),
        ]),
        const DriverRow(),
        CashBanner(c.t('Tu paies 16 MAD en espèces, à bord.', 'تدفع 16 د.م. نقدًا داخل السيارة.')),
        BlasaButton(c.t('Annuler la demande', 'إلغاء الطلب'), kind: BlasaButtonKind.ghost, onPressed: () => c.go('c.cancel_request')),
      ]),
    );

Widget _accepted(BuildContext c, {double at = 0.4, String? banner, BlasaTone tone = BlasaTone.success, String? eta, String? action, String? actionTo, bool stale = false}) {
  final text = Theme.of(c).textTheme;
  return MapSheet(
    map: _map(c, route: true, taxiAt: at, zoomed: true, stale: stale),
    leading: _bar(c),
    shield: ShieldButton(tooltip: c.t('Sécurité', 'الأمان'), onPressed: () => c.go('c.sos')),
    banner: banner == null ? null : StatusBanner(banner, tone: tone, actionLabel: action, onAction: actionTo == null ? null : () async => c.go(actionTo)),
    sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      Text(eta ?? c.t('Hassan arrive dans 4 min', 'حسن يصل خلال 4 دقائق'), style: text.titleLarge),
      const DriverRow(),
      CashBanner(c.t('Tu paies 16 MAD en espèces à Hassan, à bord.', 'تدفع 16 د.م. نقدًا لحسن داخل السيارة.')),
      Row(spacing: 12, children: [
        Expanded(child: BlasaButton(c.t('Appeler', 'اتصال'), kind: BlasaButtonKind.secondary, icon: Icons.call_rounded, onPressed: () {})),
        Expanded(child: BlasaButton(c.t('Annuler', 'إلغاء'), kind: BlasaButtonKind.dangerGhost, onPressed: () => c.go('c.cancel_trip'))),
      ]),
    ]),
  );
}

final List<ProtoScreen> clientScreens = <ProtoScreen>[
  // ── Premiers pas ───────────────────────────────────────────────
  ProtoScreen('c.splash', _gStart, ('Démarrage', 'الإقلاع'), (c) {
    final text = Theme.of(c).textTheme;
    return Scaffold(
      backgroundColor: BlasaPalette.nuit,
      body: GestureDetector(
        onTap: () => c.go('c.lang'),
        child: SizedBox.expand(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 20, children: [
            const BlasaMark(height: 96, color: Colors.white),
            Text('Blasa', style: text.displayMedium?.copyWith(color: Colors.white)),
            Text(c.t('Ta place, sur la ligne', 'مقعدك على الخط'), style: text.bodyLarge?.copyWith(color: const Color(0xFFC8D3DF))),
            const SizedBox(height: 28),
            SizedBox(width: 220, child: BlasaButton(c.t('Commencer', 'ابدأ'), onPressed: () async => c.go('c.lang'))),
          ]),
        ),
      ),
    );
  }),
  ProtoScreen('c.lang', _gStart, ('Choix de la langue', 'اختيار اللغة'), (c) {
    return Local<bool>(c.arabic, (c, ar, set) => PScaffold(
          back: false,
          body: PBody([
            const SizedBox(height: 24),
            const Center(child: BlasaMark(height: 56)),
            const SizedBox(height: 8),
            Text('Choisis ta langue\nاختر لغتك', style: Theme.of(c).textTheme.headlineSmall, textAlign: TextAlign.center),
            ChoiceTile(title: 'Français', selected: !ar, onTap: () { set(false); Proto.of(c).setArabic(false); }),
            ChoiceTile(title: 'العربية', selected: ar, onTap: () { set(true); Proto.of(c).setArabic(true); }),
            Note(c.t('Tu pourras la changer dans ton compte.', 'يمكنك تغييرها لاحقًا من الحساب.')),
          ]),
          bottom: BlasaButton(c.t('Continuer', 'متابعة'), onPressed: () => c.go('c.welcome')),
        ));
  }),
  ProtoScreen('c.welcome', _gStart, ('Présentation', 'التعريف'), (c) {
    final text = Theme.of(c).textTheme;
    Widget point(IconData i, String t, String d) => Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
          Container(width: 52, height: 52, decoration: BoxDecoration(shape: BoxShape.circle, color: c.colors.raised), child: Icon(i, color: c.colors.text)),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: text.titleMedium), Text(d, style: text.bodyMedium?.copyWith(color: c.colors.muted))])),
        ]);
    return PScaffold(
      back: false,
      body: PBody(spacing: 28, [
        const SizedBox(height: 16),
        Text(c.t('Un grand taxi pour tous', 'طاكسي كبير للجميع'), style: text.displayMedium),
        point(Icons.alt_route_rounded, c.t('Un taxi sur ta ligne', 'سيارة على خطّك'), c.t('Réserve une place, pas toute la voiture.', 'احجز مقعدًا لا السيارة كلها.')),
        point(Icons.payments_outlined, c.t('Paie à bord, en espèces', 'ادفع نقدًا داخل السيارة'), c.t('Le prix est affiché avant de demander.', 'السعر يظهر قبل الطلب.')),
        point(Icons.my_location_rounded, c.t('Suis-le en direct', 'تابعها مباشرة'), c.t('Tu vois le taxi arriver sur la carte.', 'ترى السيارة وهي تقترب على الخريطة.')),
      ]),
      bottom: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
        BlasaButton(c.t('Commencer', 'ابدأ'), onPressed: () => c.go('c.phone')),
        BlasaButton(c.t('J\'ai déjà un compte', 'لدي حساب'), kind: BlasaButtonKind.ghost, onPressed: () => c.go('c.phone')),
      ]),
    );
  }),
  ProtoScreen('c.phone', _gStart, ('Numéro de téléphone', 'رقم الهاتف'), (c) => PScaffold(
        title: c.t('Ton numéro', 'رقمك'),
        body: PBody([
          Text(c.t('Entre ton numéro de téléphone', 'أدخل رقم هاتفك'), style: Theme.of(c).textTheme.headlineSmall),
          BlasaField(label: c.t('Téléphone', 'الهاتف'), hint: '6 12 34 56 78', keyboardType: TextInputType.phone, prefixIcon: Icons.phone_outlined),
          Note(c.t('On t\'envoie un code par SMS. Ton numéro n\'est montré qu\'au chauffeur de ton trajet.', 'نرسل رمزًا برسالة نصية. لا يظهر رقمك إلا لسائق رحلتك.')),
        ]),
        bottom: BlasaButton(c.t('Recevoir le code', 'استلام الرمز'), onPressed: () => c.go('c.otp')),
      )),
  ProtoScreen('c.otp', _gStart, ('Code SMS', 'رمز الرسالة'), (c) => _otp(c, error: false), next: const [('Code faux', 'رمز خاطئ', 'c.otp_error')]),
  ProtoScreen('c.otp_error', _gStart, ('Code SMS faux', 'رمز خاطئ'), (c) => _otp(c, error: true)),
  ProtoScreen('c.name', _gStart, ('Ton prénom', 'اسمك'), (c) => PScaffold(
        title: c.t('Ton prénom', 'اسمك'),
        body: PBody([
          Text(c.t('Comment t\'appelles-tu ?', 'ما اسمك؟'), style: Theme.of(c).textTheme.headlineSmall),
          BlasaField(label: c.t('Prénom', 'الاسم'), hint: 'Salma', prefixIcon: Icons.person_outline_rounded),
          Note(c.t('Le chauffeur verra seulement ton prénom.', 'سيرى السائق اسمك الأول فقط.')),
        ]),
        bottom: BlasaButton(c.t('Continuer', 'متابعة'), onPressed: () => c.go('c.perm_loc')),
      )),
  ProtoScreen('c.perm_loc', _gStart, ('Autoriser la position', 'السماح بالموقع'), (c) => ResultScreen(
        icon: Icons.location_on_rounded,
        title: c.t('Où es-tu ?', 'أين أنت؟'),
        message: c.t('Blasa utilise ta position pour trouver les taxis proches. Le chauffeur ne la voit qu\'après ta réservation.', 'تستخدم بلاصة موقعك للعثور على السيارات القريبة. لا يراه السائق إلا بعد حجزك.'),
        tone: BlasaTone.info,
        primary: (c.t('Autoriser la position', 'السماح بالموقع'), 'c.perm_notif'),
        secondary: (c.t('Plus tard', 'لاحقًا'), 'c.perm_notif'),
      )),
  ProtoScreen('c.perm_notif', _gStart, ('Autoriser les notifications', 'السماح بالإشعارات'), (c) => ResultScreen(
        icon: Icons.notifications_active_rounded,
        title: c.t('Sache quand le taxi arrive', 'اعرف متى تصل السيارة'),
        message: c.t('Une notification te prévient quand le chauffeur accepte et quand il est devant toi.', 'يصلك إشعار عندما يقبل السائق وعندما يصبح أمامك.'),
        tone: BlasaTone.warning,
        primary: (c.t('Activer les notifications', 'تفعيل الإشعارات'), 'c.home'),
        secondary: (c.t('Plus tard', 'لاحقًا'), 'c.home'),
      )),

  // ── Chercher un taxi ───────────────────────────────────────────
  ProtoScreen('c.home', _gSearch, ('Accueil', 'الرئيسية'), (c) => MapSheet(
        map: _map(c, taxis: true),
        maxSheet: 0.5,
        leading: MapButton(icon: Icons.menu_rounded, tooltip: c.t('Menu', 'القائمة'), to: 'c.account'),
        trailing: MapButton(icon: Icons.my_location_rounded, tooltip: c.t('Ma position', 'موقعي')),
        sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          Text(c.t('Où vas-tu ?', 'إلى أين تذهب؟'), style: Theme.of(c).textTheme.headlineSmall),
          SurfaceCard(
            onTap: () => c.go('c.search'),
            child: Row(spacing: 12, children: [
              Icon(Icons.search_rounded, color: c.colors.text),
              Text(c.t('Choisir l\'arrivée', 'اختر وجهتك'), style: Theme.of(c).textTheme.bodyLarge?.copyWith(color: c.colors.muted)),
            ]),
          ),
          RowTile(icon: Icons.history_rounded, title: 'Hay Riad', subtitle: c.t('Depuis Agdal · hier', 'من أكدال · أمس'), to: 'c.options'),
          RowTile(icon: Icons.history_rounded, title: 'Souissi', subtitle: c.t('Depuis Agdal · lundi', 'من أكدال · الاثنين'), to: 'c.options'),
        ]),
      ), next: const [('Aucun taxi proche', 'لا سيارة قريبة', 'c.options_empty')]),
  ProtoScreen('c.search', _gSearch, ('Choisir l\'arrivée', 'اختيار الوجهة'), (c) => PScaffold(
        title: c.t('Ton trajet', 'رحلتك'),
        body: PBody([
          BlasaField(label: c.t('Départ', 'المغادرة'), hint: 'Agdal', prefixIcon: Icons.my_location_rounded),
          BlasaField(label: c.t('Arrivée', 'الوصول'), hint: c.t('Où vas-tu ?', 'إلى أين؟'), prefixIcon: Icons.search_rounded),
          Section(c.t('Arrêts sur ta ligne', 'محطات على خطّك')),
          RowTile(icon: Icons.place_outlined, title: 'Hay Riad', subtitle: c.t('Ligne 7 · direct', 'الخط 7 · مباشر'), to: 'c.options_loading'),
          RowTile(icon: Icons.place_outlined, title: 'Souissi', subtitle: c.t('Ligne 7 · avec arrêts', 'الخط 7 · مع توقفات'), to: 'c.options_loading'),
          RowTile(icon: Icons.place_outlined, title: 'Océan', subtitle: c.t('Ligne 3 · direct', 'الخط 3 · مباشر'), to: 'c.options_loading'),
        ]),
      )),
  ProtoScreen('c.options_loading', _gSearch, ('Recherche des taxis', 'البحث عن السيارات'), (c) => MapSheet(
        map: _map(c, route: true),
        leading: _bar(c, back: 'c.search'),
        sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          const TripRoute(from: 'Agdal', to: 'Hay Riad'),
          Text(c.t('Recherche des taxis…', 'جارٍ البحث عن السيارات…'), style: Theme.of(c).textTheme.titleMedium),
          for (var i = 0; i < 2; i++) const SurfaceCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [Skeleton(width: 160, height: 22), Skeleton(width: 220), Skeleton(height: 48, radius: BlasaRadii.l)])),
        ]),
      ), next: const [('Des taxis trouvés', 'تم العثور على سيارات', 'c.options')]),
  ProtoScreen('c.options', _gSearch, ('Taxis proposés', 'السيارات المقترحة'), (c) => MapSheet(
        map: _map(c, route: true, taxis: true),
        maxSheet: 0.7,
        leading: _bar(c, back: 'c.search'),
        sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
          const TripRoute(from: 'Agdal', to: 'Hay Riad'),
          _taxiCard(c, eta: _min(c, 5), direct: true, seats: 4),
          _taxiCard(c, eta: _min(c, 9), direct: false, seats: 2, rating: null),
        ]),
      )),
  ProtoScreen('c.options_empty', _gSearch, ('Aucun taxi', 'لا سيارات'), (c) => MapSheet(
        map: _map(c, route: true),
        leading: _bar(c, back: 'c.search'),
        sheet: EmptyState(
          icon: Icons.local_taxi_rounded,
          title: c.t('Aucun taxi pour l\'instant', 'لا توجد سيارة حاليًا'),
          message: c.t('Réessaie dans quelques minutes.', 'حاول مجددًا بعد دقائق.'),
          actionLabel: c.t('Réessayer', 'إعادة المحاولة'),
          onAction: () async => c.go('c.options_loading'),
        ),
      )),
  ProtoScreen('c.seats', _gSearch, ('Nombre de places', 'عدد المقاعد'), (c) => Local<int>(2, (c, n, set) => PScaffold(
        title: c.t('Combien de places ?', 'كم مقعدًا؟'),
        body: PBody([
          const TripRoute(from: 'Agdal', to: 'Hay Riad'),
          const SizedBox(height: 8),
          SeatStepper(value: n, onChanged: set, max: 4, label: pax(c, n), decrementLabel: c.t('Moins', 'أقل'), incrementLabel: c.t('Plus', 'أكثر')),
          HeroAmount(dh(c, 8 * n), caption: c.t('Prix fixe, affiché avant ta demande', 'سعر ثابت، معروض قبل طلبك')),
          Figure(c.t('Prix par place', 'سعر المقعد'), dh(c, 8)),
          CashBanner(c.t('Tu paies en espèces au chauffeur, à bord.', 'تدفع نقدًا للسائق داخل السيارة.')),
        ]),
        bottom: BlasaButton(c.t('Continuer', 'متابعة'), onPressed: () => c.go('c.confirm')),
      ))),
  ProtoScreen('c.confirm', _gSearch, ('Récapitulatif', 'الملخص'), (c) => PScaffold(
        title: c.t('Vérifie ta demande', 'راجع طلبك'),
        body: PBody([
          const SurfaceCard(child: TripRoute(from: 'Agdal', to: 'Hay Riad')),
          const SurfaceCard(child: DriverRow()),
          Figure(c.t('Places', 'المقاعد'), pax(c, 2)),
          Figure(c.t('Arrivée du taxi', 'وصول السيارة'), c.t('dans 5 min', 'خلال 5 دقائق')),
          HeroAmount(dh(c, 16), caption: c.t('Prix fixe, affiché avant ta demande', 'سعر ثابت، معروض قبل طلبك')),
          CashBanner(c.t('Tu paies en espèces au chauffeur, à bord.', 'تدفع نقدًا للسائق داخل السيارة.')),
        ]),
        bottom: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          BlasaButton(c.t('Demander ma place', 'اطلب مقعدي'), onPressed: () async => c.go('c.requesting')),
          BlasaButton(c.t('Modifier', 'تعديل'), kind: BlasaButtonKind.ghost, onPressed: () => c.back()),
        ]),
      )),

  // ── Le trajet ──────────────────────────────────────────────────
  ProtoScreen('c.requesting', _gTrip, ('En attente du chauffeur', 'بانتظار السائق'), _requesting, next: const [
    ('Hassan accepte', 'حسن يقبل', 'c.accepted'),
    ('Hassan refuse', 'حسن يرفض', 'c.refused'),
    ('Pas de réponse', 'لا رد', 'c.expired'),
  ]),
  ProtoScreen('c.cancel_request', _gTrip, ('Annuler la demande ?', 'إلغاء الطلب؟'), (c) => DialogScreen(
        under: _requesting(c),
        title: c.t('Annuler la demande ?', 'إلغاء الطلب؟'),
        message: c.t('Tu pourras en refaire une tout de suite.', 'يمكنك تقديم طلب آخر فورًا.'),
        confirm: (c.t('Oui, annuler', 'نعم، ألغِ'), 'c.cancelled'),
        cancel: (c.t('Non, continuer', 'لا، تابع'), 'c.requesting'),
      )),
  ProtoScreen('c.refused', _gTrip, ('Demande refusée', 'الطلب مرفوض'), (c) => ResultScreen(
        icon: Icons.person_off_outlined,
        tone: BlasaTone.warning,
        title: c.t('Hassan ne peut pas te prendre', 'حسن لا يستطيع أخذك'),
        message: c.t('Aucun souci : d\'autres taxis sont proches.', 'لا مشكلة، توجد سيارات أخرى قريبة.'),
        primary: (c.t('Voir d\'autres taxis', 'عرض سيارات أخرى'), 'c.options'),
        secondary: (c.t('Retour à l\'accueil', 'العودة للرئيسية'), 'c.home'),
      )),
  ProtoScreen('c.expired', _gTrip, ('Pas de réponse', 'لا رد'), (c) => ResultScreen(
        icon: Icons.timer_off_outlined,
        tone: BlasaTone.warning,
        title: c.t('Hassan n\'a pas répondu', 'حسن لم يرد'),
        message: c.t('Il était peut-être occupé. Essaie un autre taxi.', 'ربما كان مشغولًا. جرّب سيارة أخرى.'),
        primary: (c.t('Voir d\'autres taxis', 'عرض سيارات أخرى'), 'c.options'),
        secondary: (c.t('Retour à l\'accueil', 'العودة للرئيسية'), 'c.home'),
      )),
  ProtoScreen('c.cancelled', _gTrip, ('Demande annulée', 'تم الإلغاء'), (c) => ResultScreen(
        icon: Icons.close_rounded,
        title: c.t('Demande annulée', 'تم إلغاء الطلب'),
        message: c.t('Rien n\'est à payer.', 'لا شيء مستحق.'),
        primary: (c.t('Retour à l\'accueil', 'العودة للرئيسية'), 'c.home'),
      )),
  ProtoScreen('c.accepted', _gTrip, ('Demande acceptée', 'تم قبول الطلب'), (c) => _accepted(c, at: 0.4, banner: c.t('Hassan a accepté ta demande', 'حسن قبل طلبك')),
      next: const [('Le taxi approche', 'السيارة تقترب', 'c.approach')]),
  ProtoScreen('c.approach', _gTrip, ('Le taxi approche', 'السيارة تقترب'), (c) => _accepted(c, at: 0.14, eta: c.t('Hassan est à 1 min', 'حسن على بعد دقيقة')),
      next: const [
        ('Il est arrivé', 'وصلت السيارة', 'c.arrived'),
        ('Coupure réseau', 'انقطاع الشبكة', 'c.approach_offline'),
        ('Position ancienne', 'موقع قديم', 'c.approach_stale'),
        ('Panne en plein écran', 'انقطاع بشاشة كاملة', 'c.outage'),
      ]),
  ProtoScreen('c.approach_offline', _gTrip, ('Hors ligne', 'بلا اتصال'), (c) => _accepted(c,
      at: 0.14,
      eta: c.t('Hassan est à 1 min', 'حسن على بعد دقيقة'),
      banner: c.t('Hors ligne. Reconnexion en cours…', 'لا يوجد اتصال. جارٍ إعادة الاتصال…'),
      tone: BlasaTone.warning,
      action: c.t('Réessayer', 'إعادة المحاولة'),
      actionTo: 'c.approach')),
  ProtoScreen('c.approach_stale', _gTrip, ('Position ancienne', 'موقع قديم'), (c) => _accepted(c,
      at: 0.14,
      eta: c.t('Hassan est à 1 min', 'حسن على بعد دقيقة'),
      banner: c.t('Position ancienne : le taxi ne répond plus.', 'موقع قديم: السيارة لا تستجيب.'),
      tone: BlasaTone.danger,
      stale: true,
      action: c.t('Appeler Hassan', 'الاتصال بحسن'))),
  ProtoScreen('c.outage', _gTrip, ('Panne de réseau', 'انقطاع الشبكة'), (c) => ResultScreen(
        icon: Icons.wifi_off_rounded,
        tone: BlasaTone.warning,
        title: c.t('Tu es hors ligne', 'أنت غير متصل'),
        message: c.t('Ta place et ton prix restent les mêmes. On se reconnecte dès que possible.', 'مقعدك وسعرك لا يتغيران. نعيد الاتصال في أقرب وقت.'),
        primary: (c.t('Réessayer', 'إعادة المحاولة'), 'c.approach'),
        secondary: (c.t('Appeler Hassan', 'الاتصال بحسن'), 'c.approach'),
      )),
  ProtoScreen('c.cancel_trip', _gTrip, ('Annuler le trajet ?', 'إلغاء الرحلة؟'), (c) => DialogScreen(
        under: _accepted(c),
        title: c.t('Annuler le trajet ?', 'إلغاء الرحلة؟'),
        message: c.t('Hassan est déjà en route. Annuler souvent peut limiter tes réservations.', 'حسن في الطريق. كثرة الإلغاء قد تحدّ من حجوزاتك.'),
        confirm: (c.t('Oui, annuler', 'نعم، ألغِ'), 'c.cancelled'),
        cancel: (c.t('Non, continuer', 'لا، تابع'), 'c.accepted'),
      )),
  ProtoScreen('c.arrived', _gTrip, ('Le taxi est là', 'السيارة وصلت'), (c) {
    final text = Theme.of(c).textTheme;
    return MapSheet(
      map: _map(c, route: true, taxiAt: 0.22, zoomed: true),
      leading: _bar(c),
      banner: StatusBanner(c.t('Ton taxi est arrivé', 'وصلت سيارتك'), tone: BlasaTone.success),
      sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        Text(c.t('Vérifie la plaque avant de monter', 'تحقق من اللوحة قبل الصعود'), style: text.titleLarge),
        const DriverRow(),
        Center(child: Text('12345-A-1', style: text.displayMedium, textDirection: TextDirection.ltr)),
        Note(c.t('Le chauffeur confirme ta montée sur son téléphone.', 'يؤكد السائق صعودك على هاتفه.')),
      ]),
    );
  }, next: const [('Tu es à bord', 'أنت على متنها', 'c.onboard')]),
  ProtoScreen('c.onboard', _gTrip, ('À bord', 'على متن السيارة'), (c) => MapSheet(
        map: _map(c, route: true, taxiAt: 0.55, zoomed: true, traveled: (0.22, 0.55)),
        maxSheet: 0.5,
        shield: ShieldButton(tooltip: c.t('Sécurité', 'الأمان'), onPressed: () => c.go('c.sos')),
        trailing: MapButton(icon: Icons.ios_share_rounded, tooltip: c.t('Partager', 'مشاركة'), to: 'c.share'),
        sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          Text(c.t('Arrivée à Hay Riad dans 12 min', 'الوصول إلى حي الرياض خلال 12 دقيقة'), style: Theme.of(c).textTheme.titleLarge),
          const TripRoute(from: 'Agdal', to: 'Hay Riad'),
          CashBanner(c.t('À payer à bord : 16 MAD en espèces', 'المبلغ المستحق: 16 د.م. نقدًا')),
        ]),
      ), next: const [('Arrivée', 'الوصول', 'c.dropped')]),
  ProtoScreen('c.share', _gTrip, ('Partager le trajet', 'مشاركة الرحلة'), (c) => PScaffold(
        title: c.t('Partager mon trajet', 'مشاركة رحلتي'),
        body: PBody([
          Text(c.t('Tes proches suivent le taxi en direct, sans application.', 'يتابع أقاربك السيارة مباشرة دون تطبيق.'), style: Theme.of(c).textTheme.bodyLarge),
          ChoiceTile(title: 'Maman', subtitle: '+212 6 •• •• 21 09', selected: true, onTap: () {}, leading: const Avatar('M')),
          ChoiceTile(title: 'Yassine', subtitle: '+212 6 •• •• 80 14', selected: false, onTap: () {}, leading: const Avatar('Y')),
        ]),
        bottom: BlasaButton(c.t('Envoyer le lien', 'إرسال الرابط'), icon: Icons.send_rounded, onPressed: () => c.back()),
      )),
  ProtoScreen('c.sos', _gTrip, ('Alerte sécurité', 'تنبيه أمان'), (c) => PScaffold(
        title: c.t('Sécurité', 'الأمان'),
        body: PBody([
          StatusBanner(c.t('En cas de danger, appelle la police en premier.', 'عند الخطر اتصل بالشرطة أولًا.'), tone: BlasaTone.danger),
          BlasaButton(c.t('Appeler la police (19)', 'الاتصال بالشرطة (19)'), kind: BlasaButtonKind.danger, icon: Icons.call_rounded, onPressed: () {}),
          BlasaButton(c.t('Prévenir mes proches', 'تنبيه أقاربي'), kind: BlasaButtonKind.secondary, icon: Icons.group_outlined, onPressed: () => c.go('c.share')),
          BlasaButton(c.t('Prévenir le support Blasa', 'تنبيه دعم بلاصة'), kind: BlasaButtonKind.ghost, icon: Icons.support_agent_rounded, onPressed: () {}),
        ]),
      )),

  // ── Fin de trajet ──────────────────────────────────────────────
  ProtoScreen('c.dropped', _gEnd, ('Arrivée', 'الوصول'), (c) => ResultScreen(
        icon: Icons.check_rounded,
        tone: BlasaTone.success,
        title: c.t('Tu es arrivé', 'لقد وصلت'),
        message: c.t('À payer en espèces à Hassan : 16 MAD', 'المبلغ نقدًا لحسن: 16 درهمًا'),
        primary: (c.t('Noter le trajet', 'قيّم الرحلة'), 'c.rating'),
        secondary: (c.t('Plus tard', 'لاحقًا'), 'c.home'),
      )),
  ProtoScreen('c.rating', _gEnd, ('Note', 'التقييم'), (c) => Local<int>(0, (c, n, set) {
        final tags = [c.t('Ponctuel', 'في الموعد'), c.t('Conduite douce', 'قيادة هادئة'), c.t('Voiture propre', 'سيارة نظيفة'), c.t('Aimable', 'لطيف')];
        return PScaffold(
          title: c.t('Ton avis', 'رأيك'),
          body: PBody(spacing: 20, [
            const DriverRow(),
            Text(c.t('Comment s\'est passé le trajet ?', 'كيف كانت الرحلة؟'), style: Theme.of(c).textTheme.headlineSmall, textAlign: TextAlign.center),
            RatingStars(value: n, onChanged: set, starLabel: (i) => c.t('$i sur 5', '$i من 5')),
            Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [for (final t in tags) StateChip(t)]),
          ]),
          bottom: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
            BlasaButton(c.t('Envoyer', 'إرسال'), onPressed: n == 0 ? null : () async => c.go('c.thanks')),
            BlasaButton(c.t('Passer', 'تخطي'), kind: BlasaButtonKind.ghost, onPressed: () => c.go('c.home')),
          ]),
        );
      })),
  ProtoScreen('c.thanks', _gEnd, ('Merci', 'شكرًا'), (c) => ResultScreen(
        icon: Icons.favorite_rounded,
        tone: BlasaTone.success,
        title: c.t('Merci !', 'شكرًا!'),
        message: c.t('Ton avis aide Hassan et les autres passagers.', 'رأيك يساعد حسن والركاب الآخرين.'),
        primary: (c.t('Retour à l\'accueil', 'العودة للرئيسية'), 'c.home'),
        secondary: (c.t('Signaler un problème', 'الإبلاغ عن مشكلة'), 'c.report'),
      )),

  // ── Compte et aide ─────────────────────────────────────────────
  ProtoScreen('c.account', _gAccount, ('Compte', 'الحساب'), (c) => PScaffold(
        title: c.t('Mon compte', 'حسابي'),
        body: PBody([
          Row(spacing: 16, children: [
            const Avatar('S', size: 64),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Salma', style: Theme.of(c).textTheme.titleLarge),
              Text('+212 6 12 34 56 78', style: Theme.of(c).textTheme.bodyMedium?.copyWith(color: c.colors.muted), textDirection: TextDirection.ltr),
            ]),
          ]),
          const SizedBox(height: 8),
          RowTile(icon: Icons.history_rounded, title: c.t('Mes trajets', 'رحلاتي'), to: 'c.history'),
          RowTile(icon: Icons.language_rounded, title: c.t('Langue', 'اللغة'), subtitle: c.t('Français', 'العربية'), to: 'c.language'),
          RowTile(icon: Icons.settings_outlined, title: c.t('Réglages', 'الإعدادات'), to: 'c.settings'),
          RowTile(icon: Icons.help_outline_rounded, title: c.t('Aide', 'المساعدة'), to: 'c.help'),
          const Divider(),
          RowTile(icon: Icons.logout_rounded, title: c.t('Se déconnecter', 'تسجيل الخروج'), to: 'c.splash'),
        ]),
      )),
  ProtoScreen('c.history', _gAccount, ('Mes trajets', 'رحلاتي'), (c) => PScaffold(
        title: c.t('Mes trajets', 'رحلاتي'),
        body: PBody([
          TripCard(date: c.t('Hier, 18:20', 'أمس، 18:20'), price: dh(c, 16), state: c.t('Terminé', 'مكتملة'), to: 'c.trip_detail'),
          TripCard(date: c.t('Lundi, 08:05', 'الاثنين، 08:05'), price: dh(c, 8), state: c.t('Terminé', 'مكتملة'), dest: 'Souissi', to: 'c.trip_detail'),
          TripCard(date: c.t('12 déc., 19:40', '12 دجنبر، 19:40'), price: '—', state: c.t('Annulé', 'ملغاة'), tone: BlasaTone.warning, to: 'c.trip_detail'),
        ]),
      ), next: const [('Aucun trajet', 'لا رحلات', 'c.history_empty')]),
  ProtoScreen('c.history_empty', _gAccount, ('Historique vide', 'سجل فارغ'), (c) => PScaffold(
        title: c.t('Mes trajets', 'رحلاتي'),
        body: Center(
          child: EmptyState(
            icon: Icons.route_rounded,
            title: c.t('Pas encore de trajet', 'لا توجد رحلات بعد'),
            message: c.t('Tes trajets apparaîtront ici.', 'ستظهر رحلاتك هنا.'),
            actionLabel: c.t('Chercher un taxi', 'ابحث عن سيارة'),
            onAction: () async => c.go('c.home'),
          ),
        ),
      )),
  ProtoScreen('c.trip_detail', _gAccount, ('Détail d\'un trajet', 'تفاصيل رحلة'), (c) => PScaffold(
        title: c.t('Trajet', 'الرحلة'),
        body: PBody([
          const SizedBox(height: 180, child: ClipRRect(borderRadius: BorderRadius.all(Radius.circular(BlasaRadii.l)), child: MockMap())),
          const TripRoute(from: 'Agdal', to: 'Hay Riad'),
          const SurfaceCard(child: DriverRow()),
          SurfaceCard(child: Column(spacing: 8, children: [
            Figure(c.t('Date', 'التاريخ'), c.t('Hier, 18:20', 'أمس، 18:20')),
            Figure(c.t('Places', 'المقاعد'), pax(c, 2)),
            Figure(c.t('Payé en espèces', 'مدفوع نقدًا'), dh(c, 16), strong: true),
          ])),
        ]),
        bottom: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          BlasaButton(c.t('Refaire ce trajet', 'أعد هذه الرحلة'), onPressed: () => c.go('c.options')),
          BlasaButton(c.t('Signaler un problème', 'الإبلاغ عن مشكلة'), kind: BlasaButtonKind.ghost, onPressed: () => c.go('c.report')),
        ]),
      )),
  ProtoScreen('c.report', _gAccount, ('Signaler un problème', 'الإبلاغ عن مشكلة'), (c) => Local<int>(0, (c, i, set) {
        final reasons = [c.t('Prix différent de celui affiché', 'سعر مختلف عن المعروض'), c.t('Chauffeur en retard ou absent', 'السائق تأخر أو غاب'), c.t('Comportement', 'سلوك'), c.t('Autre', 'أخرى')];
        return PScaffold(
          title: c.t('Signaler', 'إبلاغ'),
          body: PBody([
            Text(c.t('Que s\'est-il passé ?', 'ماذا حدث؟'), style: Theme.of(c).textTheme.headlineSmall),
            for (var k = 0; k < reasons.length; k++) ChoiceTile(title: reasons[k], selected: i == k, onTap: () => set(k)),
            BlasaField(label: c.t('Détails (facultatif)', 'تفاصيل (اختياري)'), maxLines: 3),
          ]),
          bottom: BlasaButton(c.t('Envoyer', 'إرسال'), onPressed: () async => c.go('c.report_sent')),
        );
      })),
  ProtoScreen('c.report_sent', _gAccount, ('Signalement envoyé', 'تم الإرسال'), (c) => ResultScreen(
        icon: Icons.mark_email_read_outlined,
        tone: BlasaTone.success,
        title: c.t('Signalement reçu', 'وصلنا بلاغك'),
        message: c.t('L\'équipe te répond sous 24 h.', 'سيرد عليك الفريق خلال 24 ساعة.'),
        primary: (c.t('Retour à l\'accueil', 'العودة للرئيسية'), 'c.home'),
      )),
  ProtoScreen('c.language', _gAccount, ('Langue', 'اللغة'), (c) => Local<bool>(c.arabic, (c, ar, set) => PScaffold(
        title: c.t('Langue', 'اللغة'),
        body: PBody([
          ChoiceTile(title: 'Français', selected: !ar, onTap: () { set(false); Proto.of(c).setArabic(false); }),
          ChoiceTile(title: 'العربية', selected: ar, onTap: () { set(true); Proto.of(c).setArabic(true); }),
        ]),
      ))),
  ProtoScreen('c.settings', _gAccount, ('Réglages', 'الإعدادات'), (c) => Local<bool>(true, (c, on, set) => PScaffold(
        title: c.t('Réglages', 'الإعدادات'),
        body: PBody([
          RowTile(icon: Icons.notifications_outlined, title: c.t('Notifications', 'الإشعارات'), subtitle: c.t('Taxi accepté, taxi arrivé', 'قبول الطلب ووصول السيارة'), trailing: Switch(value: on, onChanged: set)),
          RowTile(icon: Icons.dark_mode_outlined, title: c.t('Apparence', 'المظهر'), subtitle: c.t('Suit le téléphone', 'يتبع الهاتف')),
          const Divider(),
          RowTile(icon: Icons.delete_outline_rounded, title: c.t('Supprimer mon compte', 'حذف حسابي'), to: 'c.delete_account'),
        ]),
      ))),
  ProtoScreen('c.delete_account', _gAccount, ('Supprimer le compte', 'حذف الحساب'), (c) => DialogScreen(
        under: clientScreens.firstWhere((s) => s.id == 'c.settings').build(c),
        title: c.t('Supprimer ton compte ?', 'حذف حسابك؟'),
        message: c.t('Tes trajets et ton numéro seront effacés. Cette action est définitive.', 'ستُمحى رحلاتك ورقمك. لا يمكن التراجع.'),
        confirm: (c.t('Supprimer définitivement', 'حذف نهائي'), 'c.splash'),
        cancel: (c.t('Garder mon compte', 'الاحتفاظ بحسابي'), 'c.settings'),
      )),
  ProtoScreen('c.help', _gAccount, ('Aide', 'المساعدة'), (c) => PScaffold(
        title: c.t('Aide', 'المساعدة'),
        body: PBody([
          RowTile(icon: Icons.payments_outlined, title: c.t('Comment je paie ?', 'كيف أدفع؟'), subtitle: c.t('En espèces, au chauffeur', 'نقدًا للسائق')),
          RowTile(icon: Icons.cancel_outlined, title: c.t('Puis-je annuler ?', 'هل يمكنني الإلغاء؟'), subtitle: c.t('Oui, avant de monter', 'نعم، قبل الصعود')),
          RowTile(icon: Icons.lock_outline_rounded, title: c.t('Mes données', 'بياناتي'), subtitle: c.t('Ce que Blasa conserve', 'ما تحتفظ به بلاصة')),
          const Divider(),
          BlasaButton(c.t('Contacter le support', 'اتصل بالدعم'), kind: BlasaButtonKind.secondary, icon: Icons.support_agent_rounded, onPressed: () {}),
        ]),
      )),
];
