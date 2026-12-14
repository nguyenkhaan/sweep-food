import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_colors.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_theme.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('kMinTapTarget meets Android Material 3 48dp floor', () {
    expect(kMinTapTarget, greaterThanOrEqualTo(48.0));
  });

  for (final entry in <String, ThemeData>{
    'light': AppTheme.light,
    'dark': AppTheme.dark,
  }.entries) {
    test('${entry.key} theme semantic text pairs pass WCAG AA (>= 4.5:1)', () {
      final theme = entry.value;
      final cs = theme.colorScheme;
      final sweep = theme.extension<SweepColors>()!;

      final pairs = <String, (Color fg, Color bg)>{
        'onSurface / surface': (cs.onSurface, cs.surface),
        'onSurface / surfaceContainerLowest': (
          cs.onSurface,
          cs.surfaceContainerLowest,
        ),
        'onPrimary / primary': (cs.onPrimary, cs.primary),
        'onPrimaryContainer / primaryContainer': (
          cs.onPrimaryContainer,
          cs.primaryContainer,
        ),
        'onError / error': (cs.onError, cs.error),
        'onCtaWarm / ctaWarm': (sweep.onCtaWarm, sweep.ctaWarm),
        'culinaryAccent / surface': (sweep.culinaryAccent, cs.surface),
        'culinaryAccent / surfaceContainerLowest': (
          sweep.culinaryAccent,
          cs.surfaceContainerLowest,
        ),
        'onCulinaryAccentBg / culinaryAccentBg': (
          sweep.onCulinaryAccentBg,
          sweep.culinaryAccentBg,
        ),
        'onHeroSurface / heroSurface': (sweep.onHeroSurface, sweep.heroSurface),
        'onHeroMuted / heroSurface': (sweep.onHeroMuted, sweep.heroSurface),
        'textSecondary / surface': (sweep.textSecondary, cs.surface),
        'textTertiary / surface': (sweep.textTertiary, cs.surface),
        'textTertiary / surfaceContainerLowest': (
          sweep.textTertiary,
          cs.surfaceContainerLowest,
        ),
        'textTertiary / surfaceContainerHigh': (
          sweep.textTertiary,
          cs.surfaceContainerHigh,
        ),
        'successFg / successBg': (sweep.successFg, sweep.successBg),
        'expired': (sweep.expired.fg, sweep.expired.bg),
        'critical': (sweep.critical.fg, sweep.critical.bg),
        'soon': (sweep.soon.fg, sweep.soon.bg),
        'ok': (sweep.ok.fg, sweep.ok.bg),
        'tierEatSoon': (sweep.tierEatSoon.fg, sweep.tierEatSoon.bg),
        'tierFridge': (sweep.tierFridge.fg, sweep.tierFridge.bg),
        'tierFreezer': (sweep.tierFreezer.fg, sweep.tierFreezer.bg),
        'tierPantryShelf': (sweep.tierPantryShelf.fg, sweep.tierPantryShelf.bg),
        'catProduce': (sweep.catProduce.fg, sweep.catProduce.bg),
        'catProtein': (sweep.catProtein.fg, sweep.catProtein.bg),
        'catDairyEgg': (sweep.catDairyEgg.fg, sweep.catDairyEgg.bg),
        'catPantryDry': (sweep.catPantryDry.fg, sweep.catPantryDry.bg),
        'catCooked': (sweep.catCooked.fg, sweep.catCooked.bg),
      };

      for (final p in pairs.entries) {
        final ratio = _contrastRatio(p.value.$1, p.value.$2);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason:
              '${entry.key} "${p.key}" contrast was ${ratio.toStringAsFixed(2)}:1 (< 4.5:1)',
        );
      }

      // Non-text UI boundary WCAG 1.4.11 (>= 3.0:1)
      final inputBorderRatio = _contrastRatio(
        cs.outline,
        cs.surfaceContainerLowest,
      );
      expect(
        inputBorderRatio,
        greaterThanOrEqualTo(3.0),
        reason:
            '${entry.key} input enabledBorder outline contrast was ${inputBorderRatio.toStringAsFixed(2)}:1 (< 3.0:1)',
      );
    });
  }
}
