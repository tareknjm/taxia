import 'package:flutter/material.dart';
import 'package:taxi_core/taxi_core.dart';

/// Composants communs du back-office : écrans larges (ordinateur), liste à gauche et détail à droite.

String _two(int n) => n.toString().padLeft(2, '0');

/// « 18/12 14:05 » en heure locale.
String shortDate(DateTime d) => '${_two(d.day)}/${_two(d.month)} ${_two(d.hour)}:${_two(d.minute)}';

/// Titre de page, sous-titre et actions alignées à droite.
class PageHeader extends StatelessWidget {
  const PageHeader(this.title, {super.key, this.subtitle, this.actions = const []});
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(BlasaSpace.xl, BlasaSpace.xl, BlasaSpace.xl, BlasaSpace.l),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: BlasaSpace.m,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: BlasaSpace.xs,
              children: [
                Text(title, style: text.headlineSmall),
                if (subtitle != null) Text(subtitle!, style: text.bodyMedium?.copyWith(color: context.colors.muted)),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Liste à gauche, détail à droite ; sans sélection, une invitation à choisir.
class MasterDetail extends StatelessWidget {
  const MasterDetail({super.key, required this.list, required this.detail, required this.emptyDetail, this.listWidth = 380});
  final Widget list;
  final Widget? detail;
  final String emptyDetail;
  final double listWidth;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(width: listWidth, child: list),
      VerticalDivider(width: 1, color: context.colors.border),
      Expanded(
        child:
            detail ??
            Center(
              child: EmptyState(icon: Icons.touch_app_outlined, title: emptyDetail),
            ),
      ),
    ],
  );
}

/// Attend une donnée : squelettes pendant le chargement, bandeau d'erreur avec « Réessayer ».
class AsyncView<T> extends StatelessWidget {
  const AsyncView({super.key, required this.future, required this.builder, required this.onRetry, this.skeletons = 4});
  final Future<T>? future;
  final Widget Function(BuildContext context, T data) builder;
  final VoidCallback onRetry;
  final int skeletons;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snap) {
      if (snap.hasError) {
        return Padding(
          padding: const EdgeInsets.all(BlasaSpace.l),
          child: Align(
            alignment: Alignment.topCenter,
            child: StatusBanner(
              context.error(snap.error!),
              tone: BlasaTone.warning,
              icon: Icons.cloud_off_rounded,
              actionLabel: context.t('Réessayer', 'إعادة المحاولة'),
              onAction: onRetry,
            ),
          ),
        );
      }
      if (snap.connectionState != ConnectionState.done) {
        return ListView(
          padding: const EdgeInsets.all(BlasaSpace.l),
          children: [
            for (var i = 0; i < skeletons; i++)
              const Padding(
                padding: EdgeInsets.only(bottom: BlasaSpace.m),
                child: Skeleton(height: 64, radius: BlasaRadii.l),
              ),
          ],
        );
      }
      return builder(context, snap.data as T);
    },
  );
}

/// Ligne de liste sélectionnable : titre, sous-titre, pastille d'état à droite.
class SelectRow extends StatelessWidget {
  const SelectRow({super.key, required this.title, this.subtitle, this.meta, this.chip, required this.selected, required this.onTap});
  final String title;
  final String? subtitle, meta;
  final Widget? chip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: BlasaSpace.s),
      child: Material(
        color: selected ? c.violetSoft : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BlasaRadii.l),
          side: BorderSide(color: selected ? c.violet : c.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(BlasaRadii.l),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(BlasaSpace.m),
            child: Row(
              spacing: BlasaSpace.m,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(title, style: text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (subtitle != null) Text(subtitle!, style: text.bodyMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                      if (meta != null) Text(meta!, style: text.bodySmall?.copyWith(color: c.muted)),
                    ],
                  ),
                ),
                ?chip,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Une information : libellé discret, valeur en dessous.
class Fact extends StatelessWidget {
  const Fact(this.label, this.value, {super.key});
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.colors.muted)),
      DefaultTextStyle.merge(style: Theme.of(context).textTheme.titleMedium, child: value),
    ],
  );
}

/// Bloc titré du panneau de détail.
class DetailSection extends StatelessWidget {
  const DetailSection(this.title, {super.key, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: BlasaSpace.m, children: [SectionLabel(title), ...children]),
  );
}

/// Chiffre clé : grande valeur, libellé dessous.
class KpiCard extends StatelessWidget {
  const KpiCard(this.label, this.value, {super.key, this.hint});
  final String label, value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: BlasaSpace.xs,
        children: [
          Text(value, style: text.headlineSmall),
          Text(label, style: text.labelMedium),
          if (hint != null) Text(hint!, style: text.bodySmall?.copyWith(color: context.colors.muted)),
        ],
      ),
    );
  }
}

/// Demande un texte obligatoire (motif, note, décision) ; `null` si on annule.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  required String confirm,
  String? message,
  int minLength = 5,
  bool danger = false,
}) {
  final controller = TextEditingController();
  final form = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 460,
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: BlasaSpace.m,
            children: [
              if (message != null) Text(message),
              BlasaField(
                label: label,
                controller: controller,
                maxLines: 4,
                maxLength: 500,
                autofocus: true,
                validator: (v) => (v ?? '').trim().length < minLength ? context.t('Au moins $minLength caractères.', 'على الأقل $minLength أحرف.') : null,
              ),
            ],
          ),
        ),
      ),
      actionsOverflowDirection: VerticalDirection.down,
      actions: [
        BlasaButton(context.t('Annuler', 'إلغاء'), kind: BlasaButtonKind.ghost, expand: false, onPressed: () => Navigator.pop(context)),
        BlasaButton(
          confirm,
          kind: danger ? BlasaButtonKind.danger : BlasaButtonKind.primary,
          expand: false,
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(context, controller.text.trim());
          },
        ),
      ],
    ),
  );
}

/// Confirme une action ; `true` si on accepte.
Future<bool> confirmAction(BuildContext context, {required String title, required String message, required String confirm}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(width: 460, child: Text(message)),
        actions: [
          BlasaButton(context.t('Annuler', 'إلغاء'), kind: BlasaButtonKind.ghost, expand: false, onPressed: () => Navigator.pop(context, false)),
          BlasaButton(confirm, expand: false, onPressed: () => Navigator.pop(context, true)),
        ],
      ),
    ) ??
    false;

/// Message bref après une action réussie : flottant et centré, pour ne cacher ni le menu ni la barre d'actions.
void done(BuildContext context, String message) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, width: 420));
