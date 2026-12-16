import 'dart:async';

import 'package:flutter/material.dart';
import 'package:taxi_ui/taxi_ui.dart';

import 'mock_map.dart';
import 'proto.dart';

/// Écran type : barre de titre, corps défilant, pied fixe.
class PScaffold extends StatelessWidget {
  const PScaffold({super.key, this.title, this.back = true, this.actions, required this.body, this.bottom});

  final String? title;
  final bool back;
  final List<Widget>? actions;
  final Widget body;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: back ? BackButton(onPressed: () => context.back()) : null,
          title: title == null ? null : Text(title!),
          actions: actions,
        ),
        body: body,
        bottomNavigationBar: bottom == null
            ? null
            : SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: bottom)),
      );
}

class PBody extends StatelessWidget {
  const PBody(this.children, {super.key, this.spacing = 16});
  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: spacing, children: children),
      );
}

(Color fg, Color bg) toneColors(BuildContext context, BlasaTone tone) {
  final c = context.colors;
  return switch (tone) {
    BlasaTone.success => (c.success, c.successBg),
    BlasaTone.warning => (c.warning, c.warningBg),
    BlasaTone.danger => (c.danger, c.dangerBg),
    BlasaTone.info => (c.info, c.infoBg),
    BlasaTone.neutral => (c.text, c.raised),
  };
}

/// Écran de résultat : une grande icône, ce qui s'est passé, la suite.
class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.tone = BlasaTone.neutral,
    required this.primary,
    this.secondary,
  });

  final IconData icon;
  final String title;
  final String? message;
  final BlasaTone tone;
  final (String label, String to) primary;
  final (String label, String to)? secondary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (fg, bg) = toneColors(context, tone);
    return PScaffold(
      back: false,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
              child: Icon(icon, size: 56, color: fg),
            ),
            Text(title, style: text.headlineSmall, textAlign: TextAlign.center),
            if (message != null)
              Text(message!, style: text.bodyLarge?.copyWith(color: context.colors.muted), textAlign: TextAlign.center),
          ]),
        ),
      ),
      bottom: Column(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
        BlasaButton(primary.$1, onPressed: () => context.go(primary.$2)),
        if (secondary != null)
          BlasaButton(secondary!.$1, kind: BlasaButtonKind.ghost, onPressed: () => context.go(secondary!.$2)),
      ]),
    );
  }
}

/// Carte plein écran avec un panneau qui remonte du bas.
class MapSheet extends StatelessWidget {
  const MapSheet({super.key, required this.map, required this.sheet, this.leading, this.trailing, this.banner, this.maxSheet = 0.62});

  final Widget map, sheet;
  final Widget? leading, trailing, banner;
  final double maxSheet;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Stack(children: [
      Positioned.fill(child: MapInset(height * maxSheet * 0.75, child: map)),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(spacing: 8, children: [
            Row(children: [?leading, const Spacer(), ?trailing]),
            ?banner,
          ]),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height * maxSheet),
          child: BlasaSheet(child: Flexible(child: Material(type: MaterialType.transparency, child: SingleChildScrollView(child: sheet)))),
        ),
      ),
    ]);
  }
}

class MapButton extends StatelessWidget {
  const MapButton({super.key, required this.icon, required this.tooltip, this.to});
  final IconData icon;
  final String tooltip;
  final String? to;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: const Color(0x330E2A47),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, color: c.text),
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: to == null ? null : () => context.go(to!),
      ),
    );
  }
}

/// Fenêtre de confirmation posée sur l'écran qu'elle interrompt.
class DialogScreen extends StatelessWidget {
  const DialogScreen({super.key, required this.under, required this.title, required this.message, required this.confirm, required this.cancel});

  final Widget under;
  final String title, message;
  final (String label, String to) confirm;
  final (String label, String to) cancel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Stack(children: [
      Positioned.fill(child: under),
      const Positioned.fill(child: ColoredBox(color: Color(0x990A1B2E))),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Material(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(BlasaRadii.xl),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                Text(title, style: text.titleLarge),
                Text(message, style: text.bodyLarge),
                const SizedBox(height: 4),
                BlasaButton(confirm.$1, kind: BlasaButtonKind.danger, compact: true, onPressed: () => context.go(confirm.$2)),
                BlasaButton(cancel.$1, kind: BlasaButtonKind.ghost, compact: true, onPressed: () => context.go(cancel.$2)),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.initial, {super.key, this.size = 48});
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: context.colors.brand),
        child: Text(initial, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: context.colors.onBrand)),
      );
}

/// Ligne à choisir : une ville, une ligne, une langue.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({super.key, required this.title, this.subtitle, required this.selected, required this.onTap, this.leading});
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return Material(
      color: selected ? c.raised : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BlasaRadii.l),
        side: BorderSide(color: selected ? c.text : c.border, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(spacing: 12, children: [
            ?leading,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: text.titleMedium),
                if (subtitle != null) Text(subtitle!, style: text.bodyMedium?.copyWith(color: c.muted)),
              ]),
            ),
            Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined, color: selected ? c.text : c.muted),
          ]),
        ),
      ),
    );
  }
}

/// Ligne de liste : titre, détail, flèche.
class RowTile extends StatelessWidget {
  const RowTile({super.key, required this.icon, required this.title, this.subtitle, this.to, this.trailing});
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? to;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: to == null ? null : () => context.go(to!),
      borderRadius: BorderRadius.circular(BlasaRadii.m),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(spacing: 16, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.raised),
              child: Icon(icon, color: c.text, size: 22),
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: text.titleMedium),
                if (subtitle != null) Text(subtitle!, style: text.bodyMedium?.copyWith(color: c.muted)),
              ]),
            ),
            trailing ?? (to == null ? const SizedBox.shrink() : Icon(Icons.chevron_right_rounded, color: c.muted, textDirection: Directionality.of(context))),
          ]),
        ),
      ),
    );
  }
}

/// Indicateur d'étapes : « Étape 2 sur 4 ».
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.step, required this.total});
  final int step, total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(spacing: 6, children: [
      for (var i = 1; i <= total; i++)
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(color: i <= step ? c.text : c.border, borderRadius: BorderRadius.circular(3)),
          ),
        ),
    ]);
  }
}

/// Texte de rappel en bas d'un formulaire.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.icon = Icons.info_outline_rounded});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
      Icon(icon, size: 18, color: c.muted),
      Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.muted))),
    ]);
  }
}

/// Garde un état local dans un écran de maquette (nombre de places, note…).
class Local<T> extends StatefulWidget {
  const Local(this.initial, this.builder, {super.key});
  final T initial;
  final Widget Function(BuildContext context, T value, void Function(T) set) builder;

  @override
  State<Local<T>> createState() => _LocalState<T>();
}

class _LocalState<T> extends State<Local<T>> {
  late T v = widget.initial;
  @override
  Widget build(BuildContext context) => widget.builder(context, v, (n) => setState(() => v = n));
}

/// Compte à rebours qui tourne en boucle (la maquette ne change pas d'écran toute seule).
class LoopRing extends StatefulWidget {
  const LoopRing({super.key, this.total = 15, this.size = 88, this.color});
  final int total;
  final double size;
  final Color? color;

  @override
  State<LoopRing> createState() => _LoopRingState();
}

class _LoopRingState extends State<LoopRing> {
  late int left = widget.total - 6;
  late final Timer timer = Timer.periodic(const Duration(seconds: 1), (_) {
    if (mounted) setState(() => left = left <= 1 ? widget.total : left - 1);
  });

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    timer; // démarre l'abonnement
    return CountdownRing(
      secondsLeft: left,
      totalSeconds: widget.total,
      size: widget.size,
      color: widget.color,
      semanticLabel: context.t('$left secondes restantes', 'متبقّي $left ثانية'),
    );
  }
}

/// Le chauffeur : photo, nom, véhicule, plaque, note.
class DriverRow extends StatelessWidget {
  const DriverRow({super.key, this.name = 'Hassan', this.rating = 4.8});
  final String name;
  final double? rating;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = context.colors;
    return Row(spacing: 12, children: [
      Avatar(name[0], size: 52),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: text.titleMedium),
          Text('Dacia Lodgy · ${context.t('blanc', 'أبيض')}', style: text.bodyMedium?.copyWith(color: c.muted)),
        ]),
      ),
      Column(crossAxisAlignment: CrossAxisAlignment.end, spacing: 6, children: [
        RatingBadge(rating: rating, count: 128, newLabel: context.t('Nouveau', 'جديد')),
        const PlateTag('12345-A-1'),
      ]),
    ]);
  }
}

/// Un trajet de l'historique.
class TripCard extends StatelessWidget {
  const TripCard({super.key, required this.date, required this.price, required this.state, this.tone = BlasaTone.success, this.to, this.from = 'Agdal', this.dest = 'Hay Riad'});
  final String date, price, state, from, dest;
  final BlasaTone tone;
  final String? to;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SurfaceCard(
      onTap: to == null ? null : () => context.go(to!),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
        Row(children: [
          Expanded(child: Text(date, style: text.bodyMedium?.copyWith(color: context.colors.muted))),
          StateChip(state, tone: tone),
        ]),
        TripRoute(from: from, to: dest),
        Text(price, style: text.titleMedium),
      ]),
    );
  }
}

/// Titre de section dans une liste.
class Section extends StatelessWidget {
  const Section(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(title, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: context.colors.muted)),
      );
}

/// Une ligne chiffrée : « Tarif par place — 8 DH ».
class Figure extends StatelessWidget {
  const Figure(this.label, this.value, {super.key, this.strong = false});
  final String label, value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = strong ? text.titleLarge : text.bodyLarge;
    return Row(children: [Expanded(child: Text(label, style: s)), Text(value, style: s)]);
  }
}
