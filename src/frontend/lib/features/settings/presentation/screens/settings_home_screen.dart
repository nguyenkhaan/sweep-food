import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/locale_controller.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/theme_mode_controller.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_dialog.dart';
import 'package:sweepfood/core/widgets/app_page_header.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/auth/presentation/widgets/kitchen_avatar.dart';
import 'package:sweepfood/features/settings/presentation/controllers/preferences_controller.dart';
import 'package:sweepfood/features/settings/presentation/screens/preferences_screen.dart';
import 'package:sweepfood/features/settings/presentation/widgets/rating_dialog.dart';
import 'package:sweepfood/features/settings/presentation/widgets/settings_group.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

/// P-01 Cá nhân — crisp light M3 surface with tappable profile summary card,
/// grouped kitchen activity rows, and direct appearance/unit pickers.
class SettingsHomeScreen extends ConsumerWidget {
  const SettingsHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final cs = context.colors;
    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    final user = ref.watch(sessionControllerProvider).asData?.value?.user;
    final langCode = ref.watch(localeControllerProvider).languageCode;
    final themeMode = ref.watch(themeModeControllerProvider);
    final prefs = ref.watch(preferencesControllerProvider);

    final progress = FoodSetupProgress.fromPreferences(
      user?.rawPreferences ?? const {},
    );
    final configured = progress == FoodSetupProgress.complete;
    final dietSummary = user == null
        ? ''
        : switch (progress) {
            FoodSetupProgress.notStarted => l10n.foodSetupStart,
            FoodSetupProgress.inProgress => l10n.foodSetupContinue,
            FoodSetupProgress.complete => l10n.nutritionProfileRowSubtitle(
              user.nutritionProfile.householdSize,
              user.nutritionProfile.diet.label(l10n),
            ),
          };

    return SurfaceSystemOverlay(
      child: Scaffold(
        backgroundColor: cs.surface,
        body: Column(
          children: [
            AppPageHeader(title: l10n.navProfile),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  Gap.lg,
                  Gap.xs,
                  Gap.lg,
                  Gap.xxl + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _ProfileSummaryCard(
                    name: user?.name ?? '—',
                    subtitle: dietSummary.isNotEmpty
                        ? dietSummary
                        : (user?.email ?? user?.phone ?? ''),
                    onTap: () {
                      AppHaptics.selection();
                      context.push(Routes.settingsProfile);
                    },
                  ),
                  Gap.gapLg,
                  SettingsGroup(
                    label: isVi ? 'Hoạt động bếp' : 'Kitchen activity',
                    rows: [
                      SettingsRow(
                        icon: AppIcons.calendar,
                        label: l10n.mealPlanTitle,
                        subtitle: isVi ? 'Lên lịch bữa ăn' : 'Schedule meals',
                        onTap: () => context.push(Routes.mealPlan),
                      ),
                      SettingsRow(
                        icon: AppIcons.heart,
                        label: l10n.favoritesTitle,
                        subtitle: isVi
                            ? 'Món và thực đơn lưu'
                            : 'Saved recipes and menus',
                        onTap: () => context.push(Routes.favorites),
                      ),
                      SettingsRow(
                        icon: AppIcons.history,
                        label: l10n.cookingHistoryTitle,
                        subtitle: isVi ? 'Các bữa đã nấu' : 'Meals cooked',
                        onTap: () => context.push(Routes.cookHistory),
                      ),
                      SettingsRow(
                        icon: AppIcons.leaf,
                        label: l10n.reportsTitle,
                        subtitle: isVi
                            ? 'Thống kê tiết kiệm'
                            : 'Savings statistics',
                        onTap: () => context.push(Routes.reports),
                      ),
                    ],
                  ),
                  Gap.gapMd,
                  SettingsGroup(
                    label: l10n.settingsGroupAccount,
                    rows: [
                      SettingsRow(
                        icon: AppIcons.shield,
                        label: l10n.nutritionProfileTitle,
                        trailing:
                            user == null ||
                                user.nutritionProfile.activeConstraintCount > 0
                            ? null
                            : dietSummary,
                        badge:
                            user != null &&
                                user.nutritionProfile.activeConstraintCount > 0
                            ? l10n.nutritionProfileFilterBadge(
                                user.nutritionProfile.activeConstraintCount,
                              )
                            : null,
                        onTap: () => context.push(
                          configured
                              ? Routes.settingsNutritionProfile
                              : Routes.settingsNutritionSetup,
                        ),
                      ),
                      SettingsRow(
                        icon: AppIcons.award,
                        label: l10n.settingsPlan,
                        trailing: l10n.settingsPremiumSoon,
                        onTap: () => context.push(Routes.settingsSubscription),
                      ),
                    ],
                  ),
                  Gap.gapMd,
                  SettingsGroup(
                    label: l10n.settingsGroupApp,
                    rows: [
                      SettingsRow(
                        icon: AppIcons.bell,
                        label: l10n.notifTitle,
                        onTap: () => context.push(Routes.settingsNotifications),
                      ),
                      SettingsRow(
                        icon: AppIcons.ruler,
                        label: l10n.prefsUnit,
                        trailing: prefs.defaultUnit.label,
                        onTap: () => PreferencesScreen.pickUnit(context, ref),
                      ),
                      SettingsRow(
                        icon: AppIcons.sun,
                        label: l10n.prefsTheme,
                        trailing: switch (themeMode) {
                          ThemeMode.light => l10n.themeLight,
                          ThemeMode.dark => l10n.themeDark,
                          ThemeMode.system => l10n.themeSystem,
                        },
                        onTap: () => PreferencesScreen.pickTheme(context, ref),
                      ),
                      SettingsRow(
                        icon: AppIcons.globe,
                        label: l10n.prefsLanguage,
                        trailing: langCode == 'en' ? l10n.langEn : l10n.langVi,
                        onTap: () =>
                            PreferencesScreen.pickLanguage(context, ref),
                      ),
                    ],
                  ),
                  Gap.gapMd,
                  SettingsGroup(
                    label: l10n.settingsGroupOther,
                    rows: [
                      SettingsRow(
                        icon: AppIcons.info,
                        label: l10n.settingsAboutData,
                        onTap: () => context.push(Routes.settingsAbout),
                      ),
                      SettingsRow(
                        icon: AppIcons.star,
                        label: l10n.aboutRateApp,
                        onTap: () => RatingDialog.show(context),
                      ),
                      SettingsRow(
                        icon: AppIcons.logOut,
                        label: l10n.settingsSignOut,
                        danger: true,
                        onTap: () => _confirmSignOut(context, ref),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final ok = await showAppConfirmDialog(
      context,
      title: l10n.signOutConfirmTitle,
      message: l10n.signOutConfirmBody,
      confirmLabel: l10n.settingsSignOut,
      cancelLabel: l10n.commonCancel,
      destructive: true,
    );
    if ((ok ?? false) && context.mounted) {
      await ref.read(sessionControllerProvider.notifier).logOut();
    }
  }
}

class _ProfileSummaryCard extends StatelessWidget {
  const _ProfileSummaryCard({
    required this.name,
    required this.subtitle,
    required this.onTap,
  });

  final String name;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final l10n = context.l10n;

    return Semantics(
      container: true,
      button: true,
      label: '$name, ${l10n.settingsProfilePassword}',
      child: Material(
        color: cs.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.brLg,
          side: BorderSide(color: sweep.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Gap.md),
            child: Row(
              children: [
                KitchenAvatar(name: name, size: 52),
                const SizedBox(width: Gap.sm + 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (subtitle.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall?.copyWith(
                            color: sweep.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: Gap.xs),
                ExcludeSemantics(
                  child: Icon(
                    AppIcons.chevronRight,
                    size: 18,
                    color: sweep.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
