import 'package:flutter/material.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

/// Dashboard-only semantic surfaces; dark mode reuses the app's paired colors.
extension HomeTheme on BuildContext {
  Color get homeCanvas => isDark ? colors.surface : const Color(0xfff7f8f6);
  Color get homeCard => isDark ? colors.surfaceContainerLow : Colors.white;
  Color get homeLine => isDark ? sweep.hairline : const Color(0xffeaece8);
  Color get homeSubtle => isDark ? sweep.subtleFill : const Color(0xfff2f4f0);
  Color get homeBrand => isDark ? colors.primary : const Color(0xff0f5132);
  Color get homeHero => isDark ? sweep.heroSurface : const Color(0xff0f5132);
  Color get homeTonal =>
      isDark ? colors.primaryContainer : const Color(0xffeef7f2);
  Color get homeAction => isDark ? sweep.ctaWarm : const Color(0xffd9531e);
  Color get homeInk => isDark ? colors.onSurface : const Color(0xff141a16);
  Color get homeMeta =>
      isDark ? colors.onSurfaceVariant : const Color(0xff526058);
  Color get homeDry => isDark ? colors.outline : const Color(0xffcbd5e1);
  Color get homeAmber => isDark ? sweep.soon.fg : const Color(0xff9a5b04);
  Color get homeAmberBg => isDark ? sweep.soon.bg : const Color(0xfffdf6e7);
  Color get homeAmberLine => isDark ? homeAmber : const Color(0xfff3e1b8);
  TextStyle? get homeTitle => text.titleMedium?.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: homeInk,
  );
  BoxDecoration get homePanel => BoxDecoration(
    color: homeCard,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: homeLine),
  );
}
