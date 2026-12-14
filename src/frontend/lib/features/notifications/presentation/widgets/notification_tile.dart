import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_logo.dart';
import 'package:sweepfood/features/notifications/domain/entities/app_notification.dart';
import 'package:sweepfood/shared/domain/expiry_status.dart';

/// One row in Trung tâm thông báo (T-01): semantic Lucide icon badge,
/// localized title + body, relative time, and unread dot.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    required this.notification,
    required this.onTap,
    super.key,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  ({IconData icon, Color fg, Color bg}) _visual(BuildContext context) {
    final sweep = context.sweep;
    switch (notification.type) {
      case AppNotificationType.nearExpiry:
        final haystack =
            '${notification.title} ${notification.body}'.toLowerCase();
        if (haystack.contains('expired') || haystack.contains('quá hạn')) {
          return (
            icon: AppIcons.warning,
            fg: sweep.expired.fg,
            bg: sweep.expired.bg,
          );
        }
        if (haystack.contains('leftover') ||
            haystack.contains('thức ăn thừa') ||
            haystack.contains('within ')) {
          return (
            icon: AppIcons.utensils,
            fg: sweep.soon.fg,
            bg: sweep.soon.bg,
          );
        }
        if (haystack.contains('today') || haystack.contains('hôm nay')) {
          return (
            icon: AppIcons.clock,
            fg: sweep.expiry(ExpiryLevel.critical).fg,
            bg: sweep.expiry(ExpiryLevel.critical).bg,
          );
        }
        return (
          icon: AppIcons.clock,
          fg: sweep.soon.fg,
          bg: sweep.soon.bg,
        );
      case AppNotificationType.wasteWin:
        return (
          icon: AppIcons.trendingUp,
          fg: sweep.successFg,
          bg: sweep.successBg,
        );
      case AppNotificationType.mealPlanReady:
        return (
          icon: AppIcons.calendar,
          fg: context.colors.primary,
          bg: context.colors.primaryContainer,
        );
      case AppNotificationType.system:
        return (
          icon: AppIcons.info,
          fg: sweep.textSecondary,
          bg: sweep.subtleFill,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _visual(context);
    final unread = !notification.read;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final displayTitle = localizeNotificationText(
      notification.title,
      isVi: isVi,
    );
    final displayBody = localizeNotificationText(notification.body, isVi: isVi);

    return ColoredBox(
      color: unread
          ? context.colors.primaryContainer.withValues(alpha: 0.22)
          : Colors.transparent,
      child: InkWell(
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.md,
            vertical: Gap.sm + 4,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (notification.type == AppNotificationType.system)
                const ExcludeSemantics(
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: Center(child: AppLogo(size: 32)),
                  ),
                )
              else
                ExcludeSemantics(
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: v.bg,
                      borderRadius: Radii.brMd,
                    ),
                    child: Icon(v.icon, size: 18, color: v.fg),
                  ),
                ),
              const SizedBox(width: Gap.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayTitle,
                      style: context.text.bodyMedium?.copyWith(
                        fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayBody,
                      style: context.text.bodySmall?.copyWith(
                        color: context.sweep.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Gap.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    notification.timeLabel,
                    style: context.text.labelSmall?.copyWith(
                      letterSpacing: 0,
                      color: context.sweep.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (unread)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: context.sweep.ctaWarm,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Translates stable English backend notification strings into Vietnamese
  /// when the app locale is Vietnamese.
  static String localizeNotificationText(String raw, {required bool isVi}) {
    if (!isVi) return raw;
    final trimmed = raw.trim();
    final lower = trimmed.toLowerCase();
    if (lower == 'food expired') return 'Thực phẩm đã quá hạn';
    if (lower == 'food expires today') return 'Thực phẩm hết hạn hôm nay';
    if (lower == 'food expires soon') return 'Thực phẩm sắp hết hạn';
    if (lower == 'use your leftovers') return 'Dùng nốt thức ăn thừa';

    final hasExpired = RegExp(
      r'^(.+?)\s+has expired\.?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (hasExpired != null) {
      final name = hasExpired.group(1)!.trim();
      if (name.toLowerCase() == 'food batch') {
        return 'Một lô thực phẩm trong kho đã quá hạn sử dụng.';
      }
      return '$name đã quá hạn sử dụng.';
    }

    final expiresToday = RegExp(
      r'^(.+?)\s+expires today\.?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (expiresToday != null) {
      final name = expiresToday.group(1)!.trim();
      if (name.toLowerCase() == 'food batch') {
        return 'Một lô thực phẩm trong kho sẽ hết hạn trong hôm nay.';
      }
      return '$name sẽ hết hạn trong hôm nay.';
    }

    final expiresInDays = RegExp(
      r'^(.+?)\s+expires in (\d+) day\(s\)\.?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (expiresInDays != null) {
      final name = expiresInDays.group(1)!.trim();
      final days = expiresInDays.group(2)!;
      if (name.toLowerCase() == 'food batch') {
        return 'Một lô thực phẩm trong kho sẽ hết hạn sau $days ngày.';
      }
      return '$name sẽ hết hạn sau $days ngày.';
    }

    final useWithin = RegExp(
      r'^use\s+(.+?)\s+within (\d+) day\(s\)\.?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (useWithin != null) {
      final name = useWithin.group(1)!.trim();
      final days = useWithin.group(2)!;
      return 'Nên dùng $name trong vòng $days ngày tới.';
    }

    return raw;
  }
}
