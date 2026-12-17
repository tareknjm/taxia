import 'package:flutter/material.dart';
import 'package:taxi_ui/taxi_ui.dart';

import 'kit.dart';
import 'mock_map.dart';
import 'proto.dart';

const _gStart = ('Connexion et dossier', 'الدخول والملف');
const _gOnline = ('En service', 'في الخدمة');
const _gTrip = ('Le trajet', 'الرحلة');
const _gMe = ('Gains et compte', 'الأرباح والحساب');

Widget _map(BuildContext c, {List<MapMark> marks = const [], bool zoomed = false}) =>
    MockMap(zoomed: zoomed, marks: [MapMark.onLine(MarkKind.taxi, 0.45), ...marks]);

Widget _status(BuildContext c, {required bool online, required int free}) {
  final text = Theme.of(c).textTheme;
  return Row(spacing: 12, children: [
    Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(online ? c.t('En ligne', 'متصل') : c.t('Hors ligne', 'غير متصل'), style: text.titleLarge),
        Text('${c.t('Ligne 7', 'الخط 7')} · ${seatsFree(c, free)}', style: text.bodyMedium?.copyWith(color: c.colors.muted)),
      ]),
    ),
    StateChip(online ? c.t('Visible', 'ظاهر') : c.t('Invisible', 'مخفي'), tone: online ? BlasaTone.success : BlasaTone.neutral),
  ]);
}

Widget _home(BuildContext c, {required bool online, String? banner, BlasaTone tone = BlasaTone.warning}) => MapSheet(
      map: _map(c),
      maxSheet: 0.46,
      leading: MapButton(icon: Icons.menu_rounded, tooltip: c.t('Menu', 'القائمة'), to: 'd.profile'),
      trailing: MapButton(icon: Icons.account_balance_wallet_outlined, tooltip: c.t('Gains', 'الأرباح'), to: 'd.earnings'),
      banner: banner == null ? null : StatusBanner(banner, tone: tone, actionLabel: c.t('Réessayer', 'إعادة المحاولة'), onAction: () async {}),
      sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
        _status(c, online: online, free: 4),
        if (online) Note(c.t('Une demande arrive ? Tu as 15 secondes pour répondre.', 'وصلك طلب؟ أمامك 15 ثانية للرد.'), icon: Icons.timer_outlined),
        online
            ? BlasaButton(c.t('Me mettre hors ligne', 'إيقاف الخدمة'), kind: BlasaButtonKind.secondary, onPressed: () => c.go('d.go_offline'))
            : BlasaButton(c.t('Passer en ligne', 'بدء الخدمة'), icon: Icons.power_settings_new_rounded, height: BlasaTouch.goOnline, onPressed: () => c.go('d.home_online')),
        if (!online) BlasaButton(c.t('Changer de ligne', 'تغيير الخط'), kind: BlasaButtonKind.ghost, onPressed: () => c.go('d.line')),
      ]),
    );

Widget _request(BuildContext c, {bool missed = false}) {
  final text = Theme.of(c).textTheme;
  return MapSheet(
    map: _map(c, marks: [MapMark.onLine(MarkKind.pickup, 0.3, label: 'Agdal')]),
    maxSheet: 0.75,
    sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      Row(spacing: 16, children: [
        if (missed)
          Container(width: 96, height: 96, decoration: BoxDecoration(shape: BoxShape.circle, color: c.colors.raised), child: Icon(Icons.timer_off_outlined, size: 44, color: c.colors.text))
        else
          const LoopRing(size: 120),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(missed ? c.t('Demande expirée', 'انتهى الطلب') : pax(c, 2), style: text.headlineSmall),
            Text(missed ? c.t('Sans réponse, elle est passée à un autre taxi. Tu restes en ligne.', 'دون رد، انتقل الطلب إلى سيارة أخرى. تبقى متصلًا.') : 'Salma · 4,9 ★', style: text.bodyMedium?.copyWith(color: c.colors.muted)),
          ]),
        ),
      ]),
      if (!missed) ...[
        const TripRoute(from: 'Agdal', to: 'Hay Riad'),
        CashBanner(c.t('À encaisser : 16 MAD en espèces', 'للتحصيل: 16 د.م. نقدًا')),
      ],
      if (missed)
        BlasaButton(c.t('Retour', 'رجوع'), height: BlasaTouch.accept, onPressed: () => c.go('d.home_online'))
      else
        Row(spacing: 12, children: [
          Expanded(flex: 3, child: BlasaButton(c.t('Refuser', 'رفض'), kind: BlasaButtonKind.danger, height: BlasaTouch.accept, onPressed: () => c.go('d.refuse'))),
          Expanded(flex: 4, child: BlasaButton(c.t('Accepter', 'قبول'), height: BlasaTouch.accept, onPressed: () async => c.go('d.to_pickup'))),
        ]),
    ]),
  );
}

Widget _pickup(BuildContext c, {String? banner}) {
  final text = Theme.of(c).textTheme;
  return MapSheet(
    map: _map(c, zoomed: true, marks: [MapMark.onLine(MarkKind.pickup, 0.22, label: 'Salma · 2')]),
    banner: banner == null
        ? DarkBanner(c.t('200 m', '200 م'), detail: c.t('puis à droite, av. de France', 'ثم يمينًا، شارع فرنسا'), icon: Icons.arrow_forward_rounded, iconBox: true)
        : DarkBanner(banner, icon: Icons.cloud_off_rounded, tone: BlasaTone.warning),
    shield: ShieldButton(tooltip: c.t('Sécurité', 'الأمان'), onPressed: () => c.go('d.sos')),
    maxSheet: 0.5,
    sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
      Row(children: [
        Expanded(child: Text(c.t('Prise en charge', 'الاستقبال'), style: text.titleLarge)),
        Text(c.t('2 min', '2 د'), style: text.labelMedium?.copyWith(color: c.colors.muted)),
      ]),
      Row(spacing: 12, children: [
        const Avatar('S'),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Salma · ${pax(c, 2)}', style: text.titleMedium),
            Text(c.t('Agdal, avenue de France', 'أكدال، شارع فرنسا'), style: text.bodyMedium?.copyWith(color: c.colors.muted)),
          ]),
        ),
      ]),
      Row(spacing: 12, children: [
        Expanded(child: BlasaButton(c.t('Appeler', 'اتصال'), kind: BlasaButtonKind.secondary, icon: Icons.call_outlined, onPressed: () {})),
        Expanded(child: BlasaButton(c.t('Message', 'رسالة'), kind: BlasaButtonKind.secondary, icon: Icons.chat_bubble_outline_rounded, onPressed: () {})),
      ]),
      BlasaButton(c.t('Je suis arrivé', 'وصلت'), onPressed: () async => c.go('d.arrived')),
      BlasaButton(c.t('Annuler la course', 'إلغاء الرحلة'), kind: BlasaButtonKind.dangerGhost, onPressed: () => c.go('d.cancel')),
    ]),
  );
}

Widget _doc(BuildContext c, IconData icon, String title, String state, BlasaTone tone, {String? to}) => SurfaceCard(
      onTap: to == null ? null : () => c.go(to),
      child: Row(spacing: 12, children: [
        Icon(icon, color: c.colors.text),
        Expanded(child: Text(title, style: Theme.of(c).textTheme.titleMedium)),
        StateChip(state, tone: tone),
      ]),
    );

final driverScreens = <ProtoScreen>[
  // ── Connexion et dossier ───────────────────────────────────────
  ProtoScreen('d.login', _gStart, ('Connexion', 'تسجيل الدخول'), (c) => PScaffold(
        back: false,
        body: PBody([
          const SizedBox(height: 16),
          const Center(child: BlasaMark(height: 56)),
          Center(child: Text(c.t('Blasa Chauffeur', 'بلاصة للسائقين'), style: Theme.of(c).textTheme.headlineSmall)),
          BlasaField(label: c.t('E-mail', 'البريد الإلكتروني'), hint: 'nom@exemple.com', keyboardType: TextInputType.emailAddress, prefixIcon: Icons.mail_outline_rounded),
          BlasaField(label: c.t('Mot de passe', 'كلمة المرور'), obscureText: true, prefixIcon: Icons.lock_outline_rounded),
        ]),
        bottom: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          BlasaButton(c.t('Se connecter', 'دخول'), onPressed: () async => c.go('d.dossier')),
          BlasaButton(c.t('Devenir chauffeur Blasa', 'كن سائقًا مع بلاصة'), kind: BlasaButtonKind.ghost, onPressed: () => c.go('d.dossier')),
        ]),
      )),
  ProtoScreen('d.dossier', _gStart, ('Dossier à compléter', 'استكمال الملف'), (c) => PScaffold(
        title: c.t('Ton dossier', 'ملفك'),
        body: PBody([
          Text(c.t('Trois documents pour commencer', 'ثلاث وثائق للبدء'), style: Theme.of(c).textTheme.headlineSmall),
          const StepBar(step: 1, total: 3),
          _doc(c, Icons.badge_outlined, c.t('Permis de conduire', 'رخصة السياقة'), c.t('Validé', 'مقبولة'), BlasaTone.success),
          _doc(c, Icons.description_outlined, c.t('Carte grise', 'البطاقة الرمادية'), c.t('En vérification', 'قيد المراجعة'), BlasaTone.info),
          _doc(c, Icons.shield_outlined, c.t('Assurance', 'التأمين'), c.t('Manquant', 'ناقصة'), BlasaTone.danger, to: 'd.upload'),
          Note(c.t('Tu pourras rouler dès que les trois sont validés (sous 48 h).', 'يمكنك العمل بعد قبول الوثائق الثلاث (خلال 48 ساعة).')),
        ]),
        bottom: BlasaButton(c.t('Ajouter l\'assurance', 'إضافة التأمين'), onPressed: () => c.go('d.upload')),
      )),
  ProtoScreen('d.upload', _gStart, ('Ajouter un document', 'إضافة وثيقة'), (c) => PScaffold(
        title: c.t('Assurance', 'التأمين'),
        body: PBody([
          Text(c.t('Photographie le document en entier', 'صوّر الوثيقة كاملة'), style: Theme.of(c).textTheme.headlineSmall),
          Container(
            height: 220,
            decoration: BoxDecoration(color: c.colors.raised, borderRadius: BorderRadius.circular(BlasaRadii.l), border: Border.all(color: c.colors.border)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [
              Icon(Icons.photo_camera_outlined, size: 48, color: c.colors.text),
              Text(c.t('Touche pour prendre la photo', 'المس لالتقاط الصورة'), style: Theme.of(c).textTheme.bodyLarge),
            ]),
          ),
          Note(c.t('Les quatre coins visibles, sans reflet.', 'الزوايا الأربع ظاهرة ودون انعكاس.')),
        ]),
        bottom: BlasaButton(c.t('Envoyer', 'إرسال'), onPressed: () async => c.go('d.pending')),
      )),
  ProtoScreen('d.pending', _gStart, ('Dossier en vérification', 'الملف قيد المراجعة'), (c) => ResultScreen(
        icon: Icons.hourglass_top_rounded,
        tone: BlasaTone.info,
        title: c.t('On vérifie tes documents', 'نراجع وثائقك'),
        message: c.t('Réponse sous 48 h, par notification.', 'الرد خلال 48 ساعة عبر إشعار.'),
        primary: (c.t('Voir l\'application', 'استعراض التطبيق'), 'd.home'),
      )),

  // ── En service ─────────────────────────────────────────────────
  ProtoScreen('d.home', _gOnline, ('Accueil hors ligne', 'الرئيسية غير متصل'), (c) => _home(c, online: false)),
  ProtoScreen('d.line', _gOnline, ('Choisir sa ligne', 'اختيار الخط'), (c) => Local<int>(0, (c, i, set) => PScaffold(
        title: c.t('Ta ligne', 'خطّك'),
        body: PBody([
          Text(c.t('Sur quelle ligne roules-tu ?', 'على أي خط تعمل؟'), style: Theme.of(c).textTheme.headlineSmall),
          ChoiceTile(title: c.t('Ligne 7', 'الخط 7'), subtitle: 'Agdal ⇄ Hay Riad', selected: i == 0, onTap: () => set(0)),
          ChoiceTile(title: c.t('Ligne 3', 'الخط 3'), subtitle: 'Centre ⇄ Océan', selected: i == 1, onTap: () => set(1)),
          RowTile(icon: Icons.airport_shuttle_outlined, title: c.t('Mon véhicule', 'سيارتي'), subtitle: 'Dacia Lodgy · 6 ${c.t('places', 'مقاعد')}', to: 'd.vehicle'),
        ]),
        bottom: BlasaButton(c.t('Valider', 'تأكيد'), onPressed: () => c.go('d.home')),
      ))),
  ProtoScreen('d.vehicle', _gOnline, ('Mon véhicule', 'سيارتي'), (c) => PScaffold(
        title: c.t('Mon véhicule', 'سيارتي'),
        body: PBody([
          const SurfaceCard(child: Column(spacing: 12, children: [Icon(Icons.local_taxi_rounded, size: 64), PlateTag('12345-A-1')])),
          Figure(c.t('Modèle', 'الطراز'), 'Dacia Lodgy'),
          Figure(c.t('Couleur', 'اللون'), c.t('Blanc', 'أبيض')),
          Figure(c.t('Places passagers', 'مقاعد الركاب'), '6'),
          Note(c.t('Pour modifier le véhicule, contacte le support : il faut revalider la carte grise.', 'لتعديل السيارة تواصل مع الدعم: يجب إعادة التحقق من البطاقة الرمادية.')),
        ]),
      )),
  ProtoScreen('d.home_online', _gOnline, ('En attente de demande', 'بانتظار طلب'), (c) => _home(c, online: true),
      next: const [('Demande entrante', 'طلب وارد', 'd.request'), ('Coupure réseau', 'انقطاع الشبكة', 'd.home_offline'), ('Panne en plein écran', 'انقطاع بشاشة كاملة', 'd.outage')]),
  ProtoScreen('d.home_offline', _gOnline, ('Réseau perdu', 'انقطاع الشبكة'), (c) => _home(c, online: true, banner: c.t('Hors ligne. Les demandes ne te parviennent plus.', 'لا يوجد اتصال. لن تصلك الطلبات.'))),
  ProtoScreen('d.outage', _gOnline, ('Panne de réseau', 'انقطاع الشبكة'), (c) => ResultScreen(
        icon: Icons.wifi_off_rounded,
        tone: BlasaTone.warning,
        title: c.t('Connexion perdue', 'فُقد الاتصال'),
        message: c.t('Tu restes en ligne. Les demandes reviennent dès que le réseau revient.', 'تبقى متصلًا. ستعود الطلبات فور عودة الشبكة.'),
        primary: (c.t('Réessayer', 'إعادة المحاولة'), 'd.home_online'),
      )),
  ProtoScreen('d.go_offline', _gOnline, ('Se mettre hors ligne ?', 'إيقاف الخدمة؟'), (c) => DialogScreen(
        under: _home(c, online: true),
        title: c.t('Passer hors ligne ?', 'إيقاف الخدمة؟'),
        message: c.t('Tu ne recevras plus de demandes.', 'لن تصلك طلبات جديدة.'),
        confirm: (c.t('Me mettre hors ligne', 'إيقاف الخدمة'), 'd.home'),
        cancel: (c.t('Rester en ligne', 'البقاء متصلًا'), 'd.home_online'),
      )),
  ProtoScreen('d.request', _gOnline, ('Demande entrante', 'طلب وارد'), _request,
      next: const [('Sans réponse', 'لا رد', 'd.request_missed')]),
  ProtoScreen('d.request_missed', _gOnline, ('Demande expirée', 'انتهى الطلب'), (c) => _request(c, missed: true)),
  ProtoScreen('d.refuse', _gOnline, ('Refuser ?', 'الرفض؟'), (c) => DialogScreen(
        under: _request(c),
        title: c.t('Refuser cette demande ?', 'رفض هذا الطلب؟'),
        message: c.t('Elle sera proposée à un autre taxi.', 'سيُعرض على سيارة أخرى.'),
        confirm: (c.t('Oui, refuser', 'نعم، ارفض'), 'd.home_online'),
        cancel: (c.t('Non, revenir', 'لا، رجوع'), 'd.request'),
      )),

  // ── Le trajet ──────────────────────────────────────────────────
  ProtoScreen('d.to_pickup', _gTrip, ('En route vers le passager', 'في الطريق إلى الراكب'), (c) => _pickup(c),
      next: const [('Coupure réseau', 'انقطاع الشبكة', 'd.to_pickup_offline')]),
  ProtoScreen('d.to_pickup_offline', _gTrip, ('Réseau perdu en route', 'انقطاع الشبكة'), (c) => _pickup(c, banner: c.t('Hors ligne. Ta position n\'est plus envoyée.', 'لا يوجد اتصال. لم يعد موقعك يُرسل.'))),
  ProtoScreen('d.cancel', _gTrip, ('Annuler la course ?', 'إلغاء الرحلة؟'), (c) => DialogScreen(
        under: _pickup(c),
        title: c.t('Annuler la course ?', 'إلغاء الرحلة؟'),
        message: c.t('Salma est prévenue. Trop d\'annulations baissent ta note.', 'تم تنبيه سلمى. كثرة الإلغاء تخفض تقييمك.'),
        confirm: (c.t('Oui, annuler', 'نعم، ألغِ'), 'd.home_online'),
        cancel: (c.t('Non, continuer', 'لا، تابع'), 'd.to_pickup'),
      )),
  ProtoScreen('d.arrived', _gTrip, ('Arrivé chez le passager', 'وصلت إلى الراكب'), (c) => MapSheet(
        map: _map(c, zoomed: true, marks: [MapMark.onLine(MarkKind.pickup, 0.45)]),
        maxSheet: 0.5,
        banner: StatusBanner(c.t('Salma est prévenue que tu es là', 'تم تنبيه سلمى بوصولك'), tone: BlasaTone.success),
        sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          Text(c.t('Salma monte ?', 'هل صعدت سلمى؟'), style: Theme.of(c).textTheme.titleLarge),
          Text('${pax(c, 2)} · ${c.t('à encaisser', 'للتحصيل')} : ${dh(c, 16)}', style: Theme.of(c).textTheme.bodyLarge),
          BlasaButton(c.t('Les passagers sont montés', 'صعد الركاب'), onPressed: () async => c.go('d.on_trip')),
          BlasaButton(c.t('Passager absent', 'الراكب غائب'), kind: BlasaButtonKind.ghost, compact: true, onPressed: () => c.go('d.no_show')),
        ]),
      )),
  ProtoScreen('d.no_show', _gTrip, ('Passager absent', 'الراكب غائب'), (c) => ResultScreen(
        icon: Icons.person_search_outlined,
        tone: BlasaTone.warning,
        title: c.t('Passager absent', 'الراكب غائب'),
        message: c.t('La course est annulée et signalée. Tes places sont de nouveau libres.', 'أُلغيت الرحلة وسُجّلت. مقاعدك شاغرة من جديد.'),
        primary: (c.t('Reprendre le service', 'متابعة الخدمة'), 'd.home_online'),
      )),
  ProtoScreen('d.on_trip', _gTrip, ('En course', 'في الرحلة'), (c) {
    final text = Theme.of(c).textTheme;
    return MapSheet(
      map: _map(c, zoomed: true, marks: [MapMark.onLine(MarkKind.dropoff, 0.88)]),
      maxSheet: 0.5,
      banner: DarkBanner(c.t('Gare Rabat-Ville · arrivée vers 21:58', 'محطة الرباط المدينة · الوصول نحو 21:58'), icon: Icons.navigation_outlined),
      shield: ShieldButton(tooltip: c.t('Sécurité', 'الأمان'), onPressed: () => c.go('d.sos')),
      sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
        Row(children: [
          Expanded(child: Text(c.t('En course', 'في الرحلة'), style: text.titleLarge)),
          Text(c.t('8 min · 2,1 km', '8 د · 2,1 كم'), style: text.labelMedium?.copyWith(color: c.colors.muted)),
        ]),
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: 0.55, minHeight: 8, color: c.colors.accent, backgroundColor: c.colors.raised)),
        Row(spacing: 12, children: [
          const Avatar('S', size: 40),
          Expanded(child: Text('Salma · ${pax(c, 2)}', style: text.titleMedium)),
        ]),
        CashBanner(c.t('À encaisser à l\'arrivée : 16 MAD en espèces', 'للتحصيل عند الوصول: 16 د.م. نقدًا')),
        BlasaButton(c.t('Terminer la course', 'إنهاء الرحلة'), onPressed: () async => c.go('d.done')),
      ]),
    );
  }),
  ProtoScreen('d.sos', _gTrip, ('Alerte sécurité', 'تنبيه أمان'), (c) => PScaffold(
        title: c.t('Sécurité', 'الأمان'),
        body: PBody([
          StatusBanner(c.t('En cas de danger, appelle la police en premier.', 'عند الخطر اتصل بالشرطة أولًا.'), tone: BlasaTone.danger),
          BlasaButton(c.t('Appeler la police (19)', 'الاتصال بالشرطة (19)'), kind: BlasaButtonKind.danger, icon: Icons.call_rounded, onPressed: () {}),
          BlasaButton(c.t('Prévenir le support Blasa', 'تنبيه دعم بلاصة'), kind: BlasaButtonKind.secondary, icon: Icons.support_agent_rounded, onPressed: () {}),
        ]),
      )),
  ProtoScreen('d.done', _gTrip, ('Course terminée', 'انتهت الرحلة'), (c) {
    final text = Theme.of(c).textTheme;
    final col = c.colors;
    final light = Theme.of(c).brightness == Brightness.light;
    return PScaffold(
      back: false,
      body: PBody(spacing: 16, [
        const SizedBox(height: 8),
        Container(width: 64, height: 64, decoration: BoxDecoration(shape: BoxShape.circle, color: col.success), child: Icon(Icons.check_rounded, size: 36, color: col.onSuccess)),
        Text(c.t('Course terminée', 'انتهت الرحلة'), style: text.displayMedium),
        Text('Agdal → Gare Rabat-Ville · ${c.t('4,2 km · 14 min', '4,2 كم · 14 د')}', style: text.bodyMedium?.copyWith(color: col.muted)),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: light ? BlasaPalette.encre : col.surface, borderRadius: BorderRadius.circular(BlasaRadii.xxl)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
            Row(spacing: 8, children: [
              Icon(Icons.payments_outlined, size: 20, color: col.accent),
              Text(c.t('Encaisse en espèces', 'حصّل نقدًا'), style: text.labelMedium?.copyWith(color: const Color(0xFFF4F0E8))),
            ]),
            Text(dh(c, 16), style: text.displayLarge?.copyWith(color: col.accent, fontSize: 64)),
            Text(c.t('Prix fixe affiché à Salma avant sa demande.', 'السعر الثابت معروض لسلمى قبل طلبها.'), style: text.bodySmall?.copyWith(color: const Color(0xFFC9C5D6))),
          ]),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: col.surface, borderRadius: BorderRadius.circular(BlasaRadii.l)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 10, children: [
            Icon(Icons.warning_amber_rounded, size: 22, color: col.dangerInk),
            Expanded(child: Text(c.t('Le passager a payé moins, ou ne veut pas payer ?', 'دفع الراكب أقل، أو لا يريد الدفع؟'), style: text.bodyMedium)),
          ]),
        ),
      ]),
      bottom: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
        BlasaButton(c.t('J\'ai reçu 16 MAD', 'استلمت 16 د.م.'), onPressed: () => c.go('d.home_online')),
        BlasaButton(c.t('Signaler un écart de prix', 'الإبلاغ عن فرق في السعر'), kind: BlasaButtonKind.danger, icon: Icons.warning_amber_rounded, onPressed: () => c.go('d.report')),
      ]),
    );
  }),
  ProtoScreen('d.report', _gTrip, ('Signaler un écart de prix', 'الإبلاغ عن فرق في السعر'), (c) => PScaffold(
        title: c.t('Écart de prix', 'فرق في السعر'),
        body: PBody([
          Text(c.t('Combien as-tu encaissé ?', 'كم حصّلت؟'), style: Theme.of(c).textTheme.headlineSmall),
          BlasaField(label: c.t('Montant reçu (DH)', 'المبلغ المستلم (درهم)'), hint: '20', keyboardType: TextInputType.number),
          Note(c.t('Le support compare avec le prix affiché au passager.', 'يقارن الدعم المبلغ بالسعر المعروض للراكب.')),
        ]),
        bottom: BlasaButton(c.t('Envoyer', 'إرسال'), onPressed: () async => c.go('d.home_online')),
      )),

  // ── Gains et compte ────────────────────────────────────────────
  ProtoScreen('d.earnings', _gMe, ('Gains', 'الأرباح'), (c) {
    final text = Theme.of(c).textTheme;
    final days = [40, 72, 55, 90, 70, 112, 0];
    final names = c.arabic ? ['إ', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'] : ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    Widget ride(String from, String to, String when) => Row(spacing: 12, children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: c.colors.raised, borderRadius: BorderRadius.circular(14)), child: Icon(Icons.local_taxi_outlined, color: c.colors.text)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$from → $to', style: text.titleMedium),
              Text(when, style: text.bodySmall),
            ]),
          ),
        ]);
    return Local<int>(1, (c, tab, set) => PScaffold(
          title: c.t('Gains', 'الأرباح'),
          body: PBody(spacing: 14, [
            SegmentChoice(labels: [c.t('Aujourd\'hui', 'اليوم'), c.t('Cette semaine', 'هذا الأسبوع')], selected: tab, onChanged: set),
            Text(c.t('Total encaissé en espèces', 'المجموع المحصّل نقدًا'), style: text.bodySmall),
            Text(tab == 0 ? dh(c, 112) : dh(c, 684), style: text.displayLarge),
            Text(tab == 0 ? c.t('7 courses · 2 h 10 en ligne', '7 رحلات · ساعتان و10 د متصل') : c.t('41 courses · 9 h 20 en ligne', '41 رحلة · 9 س و20 د متصل'), style: text.bodyMedium?.copyWith(color: c.colors.muted)),
            SizedBox(
              height: 140,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 8, children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, spacing: 6, children: [
                      Container(height: 10 + days[i] / 112 * 100, decoration: BoxDecoration(color: i == 5 ? c.colors.accent : c.colors.raised, borderRadius: BorderRadius.circular(8))),
                      Text(names[i], style: text.bodySmall),
                    ]),
                  ),
              ]),
            ),
            SectionLabel(c.t('Dernières courses', 'آخر الرحلات')),
            ride('Agdal', 'Gare Rabat-Ville', c.t('Aujourd\'hui, 21:58', 'اليوم، 21:58')),
            ride('Hassan', 'Agdal', c.t('Aujourd\'hui, 21:20', 'اليوم، 21:20')),
            ride('Océan', 'Centre-ville', c.t('Aujourd\'hui, 20:41', 'اليوم، 20:41')),
          ]),
        ));
  }),
  ProtoScreen('d.history', _gMe, ('Mes courses', 'رحلاتي'), (c) => PScaffold(
        title: c.t('Mes courses', 'رحلاتي'),
        body: PBody([
          TripCard(date: c.t('Aujourd\'hui, 09:12', 'اليوم، 09:12'), price: dh(c, 16), state: c.t('Terminée', 'مكتملة')),
          TripCard(date: c.t('Aujourd\'hui, 08:20', 'اليوم، 08:20'), price: dh(c, 8), state: c.t('Terminée', 'مكتملة'), dest: 'Souissi'),
          TripCard(date: c.t('Hier, 18:05', 'أمس، 18:05'), price: '—', state: c.t('Annulée', 'ملغاة'), tone: BlasaTone.warning),
        ]),
      )),
  ProtoScreen('d.profile', _gMe, ('Profil', 'الملف'), (c) => PScaffold(
        title: c.t('Mon profil', 'ملفي'),
        body: PBody([
          Row(spacing: 16, children: [
            const Avatar('H', size: 64),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 4, children: [
                Text('Hassan', style: Theme.of(c).textTheme.titleLarge),
                RatingBadge(rating: 4.8, count: 128, newLabel: c.t('Nouveau', 'جديد')),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          RowTile(icon: Icons.folder_open_rounded, title: c.t('Mes documents', 'وثائقي'), subtitle: c.t('3 sur 3 validés', '3 من 3 مقبولة'), to: 'd.dossier'),
          RowTile(icon: Icons.local_taxi_outlined, title: c.t('Mon véhicule', 'سيارتي'), to: 'd.vehicle'),
          RowTile(icon: Icons.alt_route_rounded, title: c.t('Ma ligne', 'خطي'), subtitle: c.t('Ligne 7', 'الخط 7'), to: 'd.line'),
          RowTile(icon: Icons.settings_outlined, title: c.t('Réglages', 'الإعدادات'), to: 'd.settings'),
          const Divider(),
          RowTile(icon: Icons.logout_rounded, title: c.t('Se déconnecter', 'تسجيل الخروج'), to: 'd.login'),
        ]),
      )),
  ProtoScreen('d.settings', _gMe, ('Réglages', 'الإعدادات'), (c) => Local<bool>(true, (c, on, set) => PScaffold(
        title: c.t('Réglages', 'الإعدادات'),
        body: PBody([
          RowTile(icon: Icons.volume_up_outlined, title: c.t('Sonnerie des demandes', 'نغمة الطلبات'), subtitle: c.t('Pour ne rien manquer en roulant', 'كي لا يفوتك شيء أثناء القيادة'), trailing: Switch(value: on, onChanged: set)),
          RowTile(icon: Icons.vibration_rounded, title: c.t('Vibration', 'الاهتزاز'), trailing: Switch(value: on, onChanged: set)),
          RowTile(icon: Icons.language_rounded, title: c.t('Langue', 'اللغة'), subtitle: c.t('Français', 'العربية')),
        ]),
      ))),
];
