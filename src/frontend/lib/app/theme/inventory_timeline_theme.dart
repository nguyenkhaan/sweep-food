import 'package:flutter/material.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';

extension InventoryTimelineTheme on BuildContext {
  Color get ledgerCookingInk => isDark ? sweep.onCulinaryAccentBg : const Color(0xffc25e00);
  Color get ledgerCookingFill => isDark ? sweep.culinaryAccentBg : const Color(0xfffef3e6);
  Color get ledgerDiscardInk => isDark ? sweep.expired.fg : const Color(0xffdc2626);
  Color get ledgerDiscardFill => isDark ? sweep.expired.bg : const Color(0xfffee2e2);
  Color get ledgerDivider => isDark ? sweep.hairline : const Color(0xfff0f2ee);
  Color get ledgerMeta => isDark ? colors.onSurfaceVariant : const Color(0xff64748b);
}
