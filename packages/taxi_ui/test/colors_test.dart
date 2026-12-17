import 'package:flutter_test/flutter_test.dart';
import 'package:taxi_ui/taxi_ui.dart';

void main() {
  for (final (name, c) in [('clair', BlasaColors.light), ('sombre', BlasaColors.dark)]) {
    group('contrastes $name', () {
      // Texte : 4,5:1 (WCAG AA).
      final text = {
        'texte/fond': (c.text, c.background),
        'texte/surface': (c.text, c.surface),
        'texte/surface 2': (c.text, c.raised),
        'secondaire/fond': (c.muted, c.background),
        'secondaire/surface': (c.muted, c.surface),
        'secondaire/surface 2': (c.muted, c.raised),
        'secondaire/safran pâle': (c.muted, c.accentSoft),
        'texte sur safran': (c.onAccent, c.accent),
        'texte sur safran pâle': (c.text, c.accentSoft),
        'texte sur danger': (c.onDanger, c.danger),
        'texte sur succès': (c.onSuccess, c.success),
        'texte sur violet': (c.onViolet, c.violet),
        'danger (texte)/surface': (c.dangerInk, c.surface),
        'danger (texte)/fond': (c.dangerInk, c.background),
        'danger (texte)/danger pâle': (c.dangerInk, c.dangerBg),
        'danger (texte)/surface 2': (c.dangerInk, c.raised),
        'succès (texte)/surface': (c.successInk, c.surface),
        'succès (texte)/fond': (c.successInk, c.background),
        'succès (texte)/succès pâle': (c.successInk, c.successBg),
        'violet (texte)/surface': (c.violet, c.surface),
        'violet (texte)/fond': (c.violet, c.background),
        'violet (texte)/violet pâle': (c.violet, c.violetSoft),
        'alerte (texte)/safran pâle': (c.warning, c.accentSoft),
        'alerte (texte)/surface': (c.warning, c.surface),
        'texte/danger pâle': (c.text, c.dangerBg),
        'texte/violet pâle': (c.text, c.violetSoft),
      };
      text.forEach((label, pair) {
        test(label, () => expect(contrastRatio(pair.$1, pair.$2), greaterThanOrEqualTo(4.5)));
      });

      // Icônes : 3:1 sur leur fond.
      final icons = {
        'icône safran/surface': (c.accent, c.surface),
        'icône safran/surface 2': (c.accent, c.raised),
      };
      if (name == 'sombre') {
        icons.forEach((label, pair) {
          test(label, () => expect(contrastRatio(pair.$1, pair.$2), greaterThanOrEqualTo(3)));
        });
      }
    });
  }

  test('le safran ne sert jamais de texte sur fond clair : il n\'atteint pas 3:1', () {
    // Garde-fou : si ce chiffre changeait, la règle de la doc serait à revoir.
    expect(contrastRatio(BlasaColors.light.accent, BlasaColors.light.background), lessThan(3));
    expect(contrastRatio(BlasaColors.light.accent, BlasaColors.light.surface), lessThan(3));
  });

  test('le texte foncé sur safran dépasse 10:1', () {
    expect(contrastRatio(BlasaColors.light.onAccent, BlasaColors.light.accent), greaterThan(10));
  });

  test('en sombre, le blanc ne passerait pas sur le rouge ni sur le violet : le texte y est foncé', () {
    final d = BlasaColors.dark;
    expect(contrastRatio(BlasaPalette.blanc, d.danger), lessThan(4.5));
    expect(contrastRatio(BlasaPalette.blanc, d.violet), lessThan(4.5));
    expect(contrastRatio(d.onDanger, d.danger), greaterThanOrEqualTo(4.5));
  });
}
