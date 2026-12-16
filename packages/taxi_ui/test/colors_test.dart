import 'package:flutter_test/flutter_test.dart';
import 'package:taxi_ui/taxi_ui.dart';

void main() {
  for (final (name, c) in [('clair', BlasaColors.light), ('sombre', BlasaColors.dark)]) {
    group('contrastes $name', () {
      // Texte : 4,5:1 (WCAG AA).
      final text = {
        'texte/fond': (c.text, c.background),
        'texte/surface': (c.text, c.surface),
        'texte/relevé': (c.text, c.raised),
        'atténué/fond': (c.muted, c.background),
        'atténué/surface': (c.muted, c.surface),
        'atténué/relevé': (c.muted, c.raised),
        'bouton principal': (c.onAccent, c.accent),
        'bouton secondaire': (c.onBrand, c.brand),
        'succès/surface': (c.success, c.surface),
        'alerte/surface': (c.warning, c.surface),
        'danger/surface': (c.danger, c.surface),
        'info/surface': (c.info, c.surface),
        'texte/succès': (c.text, c.successBg),
        'texte/alerte': (c.text, c.warningBg),
        'texte/danger': (c.text, c.dangerBg),
        'texte/info': (c.text, c.infoBg),
      };
      text.forEach((label, pair) {
        test(label, () => expect(contrastRatio(pair.$1, pair.$2), greaterThanOrEqualTo(4.5)));
      });

      // Icônes sur leur fond teinté : 3:1.
      final icons = {
        'icône succès': (c.success, c.successBg),
        'icône alerte': (c.warning, c.warningBg),
        'icône danger': (c.danger, c.dangerBg),
        'icône info': (c.info, c.infoBg),
      };
      icons.forEach((label, pair) {
        test(label, () => expect(contrastRatio(pair.$1, pair.$2), greaterThanOrEqualTo(3)));
      });
    });
  }

  test('le safran seul ne suffit pas sur fond clair : il est toujours doublé d\'un contour sombre', () {
    // Garde-fou : si ce chiffre changeait, la règle de la doc serait à revoir.
    expect(contrastRatio(BlasaColors.light.accent, BlasaColors.light.background), lessThan(3));
  });
}
