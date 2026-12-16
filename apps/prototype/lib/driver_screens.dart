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
        if (online) Note(c.t('Une demande arrive ? Vous avez 15 secondes pour répondre.', 'وصلك طلب؟ أمامك 15 ثانية للرد.'), icon: Icons.timer_outlined),
        online
            ? BlasaButton(c.t('Me mettre hors ligne', 'إيقاف الخدمة'), kind: BlasaButtonKind.secondary, onPressed: () => c.go('d.go_offline'))
            : BlasaButton(c.t('Me mettre en ligne', 'بدء الخدمة'), icon: Icons.power_settings_new_rounded, onPressed: () => c.go('d.home_online')),
        if (!online) BlasaButton(c.t('Changer de ligne', 'تغيير الخط'), kind: BlasaButtonKind.ghost, onPressed: () => c.go('d.line')),
      ]),
    );

Widget _request(BuildContext c, {bool missed = false}) {
  final text = Theme.of(c).textTheme;
  return MapSheet(
    map: _map(c, marks: [MapMark.onLine(MarkKind.pickup, 0.3, label: 'Agdal')]),
    maxSheet: 0.7,
    sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: missed ? c.colors.raised : c.colors.accent, borderRadius: BorderRadius.circular(BlasaRadii.xl)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          Row(spacing: 16, children: [
            if (missed)
              Icon(Icons.timer_off_outlined, size: 56, color: c.colors.text)
            else
              const LoopRing(color: BlasaPalette.nuit),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(missed ? c.t('Demande expirée', 'انتهى الطلب') : pax(c, 2), style: text.headlineSmall?.copyWith(color: missed ? c.colors.text : BlasaPalette.nuit)),
                Text(missed ? c.t('Sans réponse, elle est passée à un autre taxi.', 'دون رد، انتقل الطلب إلى سيارة أخرى.') : 'Salma · 4,9 ★', style: text.bodyMedium?.copyWith(color: missed ? c.colors.muted : BlasaPalette.nuit)),
              ]),
            ),
          ]),
          if (!missed) const _RouteOnAccent(),
        ]),
      ),
      if (missed)
        BlasaButton(c.t('Retour', 'رجوع'), onPressed: () => c.go('d.home_online'))
      else
        Row(spacing: 12, children: [
          Expanded(flex: 3, child: BlasaButton(c.t('Refuser', 'رفض'), kind: BlasaButtonKind.danger, onPressed: () => c.go('d.refuse'))),
          Expanded(flex: 4, child: BlasaButton(c.t('Accepter', 'قبول'), kind: BlasaButtonKind.secondary, onPressed: () async => c.go('d.to_pickup'))),
        ]),
    ]),
  );
}

class _RouteOnAccent extends StatelessWidget {
  const _RouteOnAccent();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(BlasaRadii.m)),
        child: const TripRoute(from: 'Agdal', to: 'Hay Riad'),
      );
}

Widget _pickup(BuildContext c, {String? banner, BlasaTone tone = BlasaTone.warning}) {
  final text = Theme.of(c).textTheme;
  return MapSheet(
    map: _map(c, zoomed: true, marks: [MapMark.onLine(MarkKind.pickup, 0.22, label: 'Salma · 2')]),
    leading: MapButton(icon: Icons.navigation_rounded, tooltip: c.t('Itinéraire', 'المسار')),
    banner: banner == null ? null : StatusBanner(banner, tone: tone, actionLabel: c.t('Réessayer', 'إعادة المحاولة'), onAction: () async {}),
    maxSheet: 0.5,
    sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
      Text(c.t('Rejoindre Salma à Agdal', 'التوجه إلى سلمى في أكدال'), style: text.titleLarge),
      Row(spacing: 12, children: [
        const Avatar('S'),
        Expanded(child: Text('${pax(c, 2)} · ${c.t('à 3 min', 'على بعد 3 دقائق')}', style: text.bodyLarge)),
        BlasaIconButton(icon: Icons.call_rounded, tooltip: c.t('Appeler', 'اتصال'), filled: true, onPressed: () {}),
      ]),
      BlasaButton(c.t('Je suis arrivé', 'وصلت'), onPressed: () async => c.go('d.arrived')),
      BlasaButton(c.t('Annuler la course', 'إلغاء الرحلة'), kind: BlasaButtonKind.ghost, compact: true, onPressed: () => c.go('d.cancel')),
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
        title: c.t('Votre dossier', 'ملفك'),
        body: PBody([
          Text(c.t('Trois documents pour commencer', 'ثلاث وثائق للبدء'), style: Theme.of(c).textTheme.headlineSmall),
          const StepBar(step: 1, total: 3),
          _doc(c, Icons.badge_outlined, c.t('Permis de conduire', 'رخصة السياقة'), c.t('Validé', 'مقبولة'), BlasaTone.success),
          _doc(c, Icons.description_outlined, c.t('Carte grise', 'البطاقة الرمادية'), c.t('En vérification', 'قيد المراجعة'), BlasaTone.info),
          _doc(c, Icons.shield_outlined, c.t('Assurance', 'التأمين'), c.t('Manquant', 'ناقصة'), BlasaTone.danger, to: 'd.upload'),
          Note(c.t('Vous pourrez rouler dès que les trois sont validés (sous 48 h).', 'يمكنك العمل بعد قبول الوثائق الثلاث (خلال 48 ساعة).')),
        ]),
        bottom: BlasaButton(c.t('Ajouter l\'assurance', 'إضافة التأمين'), onPressed: () => c.go('d.upload')),
      )),
  ProtoScreen('d.upload', _gStart, ('Ajouter un document', 'إضافة وثيقة'), (c) => PScaffold(
        title: c.t('Assurance', 'التأمين'),
        body: PBody([
          Text(c.t('Photographiez le document en entier', 'صوّر الوثيقة كاملة'), style: Theme.of(c).textTheme.headlineSmall),
          Container(
            height: 220,
            decoration: BoxDecoration(color: c.colors.raised, borderRadius: BorderRadius.circular(BlasaRadii.l), border: Border.all(color: c.colors.border)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 8, children: [
              Icon(Icons.photo_camera_outlined, size: 48, color: c.colors.text),
              Text(c.t('Touchez pour prendre la photo', 'المس لالتقاط الصورة'), style: Theme.of(c).textTheme.bodyLarge),
            ]),
          ),
          Note(c.t('Les quatre coins visibles, sans reflet.', 'الزوايا الأربع ظاهرة ودون انعكاس.')),
        ]),
        bottom: BlasaButton(c.t('Envoyer', 'إرسال'), onPressed: () async => c.go('d.pending')),
      )),
  ProtoScreen('d.pending', _gStart, ('Dossier en vérification', 'الملف قيد المراجعة'), (c) => ResultScreen(
        icon: Icons.hourglass_top_rounded,
        tone: BlasaTone.info,
        title: c.t('On vérifie vos documents', 'نراجع وثائقك'),
        message: c.t('Réponse sous 48 h, par notification.', 'الرد خلال 48 ساعة عبر إشعار.'),
        primary: (c.t('Voir l\'application', 'استعراض التطبيق'), 'd.home'),
      )),

  // ── En service ─────────────────────────────────────────────────
  ProtoScreen('d.home', _gOnline, ('Accueil hors ligne', 'الرئيسية غير متصل'), (c) => _home(c, online: false)),
  ProtoScreen('d.line', _gOnline, ('Choisir sa ligne', 'اختيار الخط'), (c) => Local<int>(0, (c, i, set) => PScaffold(
        title: c.t('Votre ligne', 'خطّك'),
        body: PBody([
          Text(c.t('Sur quelle ligne roulez-vous ?', 'على أي خط تعمل؟'), style: Theme.of(c).textTheme.headlineSmall),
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
          Note(c.t('Pour modifier le véhicule, contactez le support : il faut revalider la carte grise.', 'لتعديل السيارة تواصل مع الدعم: يجب إعادة التحقق من البطاقة الرمادية.')),
        ]),
      )),
  ProtoScreen('d.home_online', _gOnline, ('En attente de demande', 'بانتظار طلب'), (c) => _home(c, online: true),
      next: const [('Demande entrante', 'طلب وارد', 'd.request'), ('Coupure réseau', 'انقطاع الشبكة', 'd.home_offline')]),
  ProtoScreen('d.home_offline', _gOnline, ('Réseau perdu', 'انقطاع الشبكة'), (c) => _home(c, online: true, banner: c.t('Hors ligne. Les demandes ne vous parviennent plus.', 'لا يوجد اتصال. لن تصلك الطلبات.'))),
  ProtoScreen('d.go_offline', _gOnline, ('Se mettre hors ligne ?', 'إيقاف الخدمة؟'), (c) => DialogScreen(
        under: _home(c, online: true),
        title: c.t('Passer hors ligne ?', 'إيقاف الخدمة؟'),
        message: c.t('Vous ne recevrez plus de demandes.', 'لن تصلك طلبات جديدة.'),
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
  ProtoScreen('d.to_pickup_offline', _gTrip, ('Réseau perdu en route', 'انقطاع الشبكة'), (c) => _pickup(c, banner: c.t('Hors ligne. Votre position n\'est plus envoyée.', 'لا يوجد اتصال. لم يعد موقعك يُرسل.'))),
  ProtoScreen('d.cancel', _gTrip, ('Annuler la course ?', 'إلغاء الرحلة؟'), (c) => DialogScreen(
        under: _pickup(c),
        title: c.t('Annuler la course ?', 'إلغاء الرحلة؟'),
        message: c.t('Salma est prévenue. Trop d\'annulations baissent votre note.', 'تم تنبيه سلمى. كثرة الإلغاء تخفض تقييمك.'),
        confirm: (c.t('Oui, annuler', 'نعم، ألغِ'), 'd.home_online'),
        cancel: (c.t('Non, continuer', 'لا، تابع'), 'd.to_pickup'),
      )),
  ProtoScreen('d.arrived', _gTrip, ('Arrivé chez le passager', 'وصلت إلى الراكب'), (c) => MapSheet(
        map: _map(c, zoomed: true, marks: [MapMark.onLine(MarkKind.pickup, 0.45)]),
        maxSheet: 0.5,
        banner: StatusBanner(c.t('Salma est prévenue que vous êtes là', 'تم تنبيه سلمى بوصولك'), tone: BlasaTone.success),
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
        message: c.t('La course est annulée et signalée. Vos places sont de nouveau libres.', 'أُلغيت الرحلة وسُجّلت. مقاعدك شاغرة من جديد.'),
        primary: (c.t('Reprendre le service', 'متابعة الخدمة'), 'd.home_online'),
      )),
  ProtoScreen('d.on_trip', _gTrip, ('En course', 'في الرحلة'), (c) => MapSheet(
        map: _map(c, zoomed: true, marks: [MapMark.onLine(MarkKind.dropoff, 0.88, label: 'Hay Riad')]),
        maxSheet: 0.5,
        trailing: MapButton(icon: Icons.shield_outlined, tooltip: c.t('Sécurité', 'الأمان'), to: 'd.sos'),
        sheet: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: [
          Text(c.t('Direction Hay Riad', 'الاتجاه إلى حي الرياض'), style: Theme.of(c).textTheme.titleLarge),
          const TripRoute(from: 'Agdal', to: 'Hay Riad'),
          Figure(c.t('À encaisser', 'للتحصيل'), dh(c, 16), strong: true),
          BlasaButton(c.t('Les passagers sont descendus', 'نزل الركاب'), onPressed: () async => c.go('d.done')),
        ]),
      )),
  ProtoScreen('d.sos', _gTrip, ('Alerte sécurité', 'تنبيه أمان'), (c) => PScaffold(
        title: c.t('Sécurité', 'الأمان'),
        body: PBody([
          StatusBanner(c.t('En cas de danger, appelez la police en premier.', 'عند الخطر اتصل بالشرطة أولًا.'), tone: BlasaTone.danger),
          BlasaButton(c.t('Appeler la police (19)', 'الاتصال بالشرطة (19)'), kind: BlasaButtonKind.danger, icon: Icons.call_rounded, onPressed: () {}),
          BlasaButton(c.t('Prévenir le support Blasa', 'تنبيه دعم بلاصة'), kind: BlasaButtonKind.secondary, icon: Icons.support_agent_rounded, onPressed: () {}),
        ]),
      )),
  ProtoScreen('d.done', _gTrip, ('Course terminée', 'انتهت الرحلة'), (c) => PScaffold(
        back: false,
        body: PBody(spacing: 20, [
          const SizedBox(height: 16),
          Center(child: Container(width: 96, height: 96, decoration: BoxDecoration(shape: BoxShape.circle, color: c.colors.successBg), child: Icon(Icons.check_rounded, size: 52, color: c.colors.success))),
          Text(c.t('Course terminée', 'انتهت الرحلة'), style: Theme.of(c).textTheme.headlineSmall, textAlign: TextAlign.center),
          SurfaceCard(child: Column(spacing: 8, children: [
            Figure(c.t('Encaissé en espèces', 'المحصّل نقدًا'), dh(c, 16), strong: true),
            Figure(c.t('Commission Blasa', 'عمولة بلاصة'), dh(c, 0)),
            Figure(c.t('Aujourd\'hui', 'اليوم'), dh(c, 112)),
          ])),
          Text(c.t('Le prix correspondait à celui affiché ?', 'هل طابق السعر المعروض؟'), style: Theme.of(c).textTheme.bodyLarge, textAlign: TextAlign.center),
        ]),
        bottom: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
          BlasaButton(c.t('Oui, continuer', 'نعم، متابعة'), onPressed: () => c.go('d.home_online')),
          BlasaButton(c.t('Non, signaler', 'لا، إبلاغ'), kind: BlasaButtonKind.ghost, onPressed: () => c.go('d.report')),
        ]),
      )),
  ProtoScreen('d.report', _gTrip, ('Signaler un écart de prix', 'الإبلاغ عن فرق في السعر'), (c) => PScaffold(
        title: c.t('Écart de prix', 'فرق في السعر'),
        body: PBody([
          Text(c.t('Qu\'avez-vous encaissé ?', 'كم حصّلت؟'), style: Theme.of(c).textTheme.headlineSmall),
          BlasaField(label: c.t('Montant reçu (DH)', 'المبلغ المستلم (درهم)'), hint: '20', keyboardType: TextInputType.number),
          Note(c.t('Le support compare avec le prix affiché au passager.', 'يقارن الدعم المبلغ بالسعر المعروض للراكب.')),
        ]),
        bottom: BlasaButton(c.t('Envoyer', 'إرسال'), onPressed: () async => c.go('d.home_online')),
      )),

  // ── Gains et compte ────────────────────────────────────────────
  ProtoScreen('d.earnings', _gMe, ('Gains', 'الأرباح'), (c) {
    final text = Theme.of(c).textTheme;
    final days = [40, 72, 55, 90, 112, 0, 0];
    final names = c.arabic ? ['إ', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'] : ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return PScaffold(
      title: c.t('Mes gains', 'أرباحي'),
      body: PBody([
        Text(c.t('Aujourd\'hui', 'اليوم'), style: text.bodyMedium?.copyWith(color: c.colors.muted)),
        Text(dh(c, 112), style: text.displayMedium),
        Text(c.t('7 courses · 12 passagers', '7 رحلات · 12 راكبًا'), style: text.bodyLarge),
        SurfaceCard(
          child: SizedBox(
            height: 140,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 8, children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, spacing: 6, children: [
                    Container(height: 8 + days[i] / 112 * 90, decoration: BoxDecoration(color: i == 4 ? c.colors.accent : c.colors.raised, border: i == 4 ? Border.all(color: c.colors.text, width: 2) : null, borderRadius: BorderRadius.circular(6))),
                    Text(names[i], style: text.bodySmall),
                  ]),
                ),
            ]),
          ),
        ),
        Figure(c.t('Cette semaine', 'هذا الأسبوع'), dh(c, 369), strong: true),
        RowTile(icon: Icons.history_rounded, title: c.t('Mes courses', 'رحلاتي'), to: 'd.history'),
      ]),
    );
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
