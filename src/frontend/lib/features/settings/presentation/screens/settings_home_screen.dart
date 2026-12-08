import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sweepfood/app/locale_controller.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/app/theme/theme_mode_controller.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/core/widgets/app_dialog.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/auth/presentation/widgets/kitchen_avatar.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_history_controller.dart';
import 'package:sweepfood/features/favorites/presentation/controllers/favorite_menus_controller.dart';
import 'package:sweepfood/features/favorites/presentation/controllers/favorite_recipes_controller.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/reports/data/repositories/report_repository_impl.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';
import 'package:sweepfood/features/settings/presentation/widgets/rating_dialog.dart';
import 'package:sweepfood/features/settings/presentation/widgets/settings_group.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

final _monthlyRescueProvider =
    FutureProvider.autoDispose<WasteReductionSummary>((ref) async {
      final result = await ref
          .watch(reportRepositoryProvider)
          .wasteReduction(ReportPeriod.month);
      return result.valueOrThrow;
    });

final _packageInfoProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
);

/// The user's kitchen identity, impact, shortcuts and settings.
class SettingsHomeScreen extends ConsumerWidget {
  const SettingsHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final vi = Localizations.localeOf(context).languageCode == 'vi';
    final sweep = context.sweep;
    final user = ref.watch(sessionControllerProvider).asData?.value?.user;
    final langCode = ref.watch(localeControllerProvider).languageCode;
    final themeMode = ref.watch(themeModeControllerProvider);
    final rescue = ref.watch(_monthlyRescueProvider).asData?.value;
    final plan = ref.watch(mealPlanControllerProvider).asData?.value;
    final profile = ref.watch(personalizationControllerProvider).mealPlan;
    final recipes = ref.watch(favoriteRecipesControllerProvider).asData?.value;
    final menus = ref.watch(favoriteMenusControllerProvider).asData?.value;
    final history = ref.watch(cookingHistoryControllerProvider).asData?.value;
    final version = ref.watch(_packageInfoProvider).asData?.value;

    final progress = FoodSetupProgress.fromPreferences(user?.rawPreferences ?? const {});
    final configured = progress == FoodSetupProgress.complete;
    final dietSummary = user == null ? '' : switch (progress) {
      FoodSetupProgress.notStarted => l10n.foodSetupStart,
      FoodSetupProgress.inProgress => l10n.foodSetupContinue,
      FoodSetupProgress.complete => l10n.nutritionProfileRowSubtitle(
          user.nutritionProfile.householdSize, user.nutritionProfile.diet.label(l10n)),
    };

    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: context.homeCanvas,
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              elevation: 0,
              scrolledUnderElevation: 0,
              automaticallyImplyLeading: false,
              backgroundColor: sweep.heroSurface,
              surfaceTintColor: Colors.transparent,
              titleSpacing: Gap.lg,
              title: Text(
                l10n.navProfile,
                style: context.text.titleLarge?.copyWith(
                  color: sweep.onHeroSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: Gap.md),
                  child: Tooltip(
                    message: l10n.settingsProfilePassword,
                    child: Material(
                      color: sweep.heroSurfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: Radii.brMd,
                        side: BorderSide(
                          color: sweep.onHeroSurface.withValues(alpha: 0.14),
                        ),
                      ),
                      child: InkWell(
                        borderRadius: Radii.brMd,
                        onTap: () {
                          AppHaptics.selection();
                          context.push(Routes.settingsProfile);
                        },
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            AppIcons.edit,
                            size: 18,
                            color: sweep.onHeroSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: _ProfileEmeraldHero(
                name: user?.name ?? '—',
                subtitle: user?.email?.trim().isNotEmpty == true
                    ? user!.email!
                    : (vi ? 'Bếp gia đình' : 'Family kitchen'),
                initials: user?.name ?? '',
                onEdit: () => context.push(Routes.settingsProfile),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(Gap.md, 0, Gap.md, Gap.sm),
              sliver: SliverList.list(
                children: [
                  _RescueHero(summary: rescue),
                  Gap.gapMd,
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _KitchenBentoTile(
                            icon: AppIcons.calendar,
                            title: vi ? 'Thực đơn' : 'Meal plan',
                            subtitle:
                                '${plan?.filledCount ?? '—'} / ${profile.completed ? profile.schedule.totalPlannedMeals : '—'}',
                            onTap: () => context.push(Routes.mealPlan),
                          ),
                        ),
                        const SizedBox(width: Gap.xs),
                        Expanded(
                          child: _KitchenBentoTile(
                            icon: AppIcons.heart,
                            title: vi ? 'Đã lưu' : 'Saved',
                            subtitle: recipes == null || menus == null
                                ? '—'
                                : '${recipes.length + menus.length}',
                            onTap: () => context.push(Routes.favorites),
                          ),
                        ),
                        const SizedBox(width: Gap.xs),
                        Expanded(
                          child: _KitchenBentoTile(
                            icon: AppIcons.history,
                            title: vi ? 'Đã nấu' : 'Cooked',
                            subtitle: history == null
                                ? '—'
                                : '${history.length}',
                            onTap: () => context.push(Routes.cookHistory),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Gap.gapLg,
                  SettingsGroup(
                    label: vi ? 'Căn bếp & tài khoản' : 'Kitchen & account',
                    rows: [
                      SettingsRow(
                        icon: AppIcons.shield,
                        label: l10n.nutritionProfileTitle,
                        trailing: dietSummary.isEmpty ? null : dietSummary,
                        onTap: () => context.push(configured
                            ? Routes.settingsNutritionProfile
                            : Routes.settingsNutritionSetup),
                      ),
                      SettingsRow(
                        icon: AppIcons.profile,
                        label: l10n.settingsProfilePassword,
                        onTap: () => context.push(Routes.settingsProfile),
                      ),
                      SettingsRow(
                        icon: AppIcons.award,
                        label: l10n.settingsPlan,
                        badge: l10n.settingsPremiumSoon,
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
                        icon: AppIcons.filter,
                        label: l10n.prefsTitle,
                        onTap: () => context.push(Routes.settingsPreferences),
                      ),
                      SettingsRow(
                        icon: AppIcons.sun,
                        label: l10n.prefsTheme,
                        trailing: switch (themeMode) {
                          ThemeMode.light => l10n.themeLight,
                          ThemeMode.dark => l10n.themeDark,
                          ThemeMode.system => l10n.themeSystem,
                        },
                        onTap: () => context.push(Routes.settingsPreferences),
                      ),
                      SettingsRow(
                        icon: AppIcons.globe,
                        label: l10n.prefsLanguage,
                        trailing: langCode == 'en' ? l10n.langEn : l10n.langVi,
                        onTap: () => context.push(Routes.settingsPreferences),
                      ),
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
                    ],
                  ),
                  Gap.gapMd,
                  OutlinedButton.icon(
                    onPressed: () => _confirmSignOut(context, ref),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      backgroundColor: context.homeCard,
                      foregroundColor: context.colors.error,
                      side: BorderSide(color: context.homeLine),
                      shape: const RoundedRectangleBorder(
                        borderRadius: Radii.brLg,
                      ),
                    ),
                    icon: const Icon(AppIcons.logOut, size: 18),
                    label: Text(l10n.settingsSignOut),
                  ),
                  if (version != null) ...[
                    Gap.gapMd,
                    Center(
                      child: Text(
                        '${vi ? "Phiên bản" : "Version"} ${version.version}',
                        style: context.text.bodySmall,
                      ),
                    ),
                  ],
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

class _ProfileEmeraldHero extends StatelessWidget {
  const _ProfileEmeraldHero({
    required this.name,
    required this.subtitle,
    required this.initials,
    required this.onEdit,
  });

  final String name;
  final String subtitle;
  final String initials;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    final cs = context.colors;

    return DecoratedBox(
      decoration: BoxDecoration(color: sweep.heroSurface),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                AppHaptics.selection();
                onEdit();
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.lg,
                  Gap.xs,
                  Gap.lg,
                  Gap.lg,
                ),
                child: Row(
                  children: [
                    KitchenAvatar(name: initials, size: 52),
                    const SizedBox(width: Gap.sm + 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            softWrap: true,
                            style: context.text.titleLarge?.copyWith(
                              color: sweep.onHeroSurface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (subtitle.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              softWrap: true,
                              style: context.text.bodySmall?.copyWith(
                                color: sweep.onHeroMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            height: 20,
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RescueHero extends StatelessWidget {
  const _RescueHero({required this.summary});
  final WasteReductionSummary? summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mass = summary?.wasteAvoidedKg;
    final locale = Localizations.localeOf(context).toString();
    final massText = mass == null
        ? '—'
        : mass < 1
        ? '${(mass * 1000).round()} g'
        : '${NumberFormat('0.#', locale).format(mass)} kg';
    return Material(
      color: context.colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.brLg,
        side: BorderSide(color: context.sweep.hairline),
      ),
      child: InkWell(
        borderRadius: Radii.brLg,
        onTap: () => context.push(Routes.reports),
        child: Padding(
          padding: Insets.card,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      locale.startsWith('vi')
                          ? 'Dấu ấn căn bếp · Tháng ${DateTime.now().month}'
                          : 'Kitchen impact · ${DateFormat.MMMM(locale).format(DateTime.now())}',
                      style: context.text.titleSmall,
                    ),
                  ),
                  Text(
                    locale.startsWith('vi') ? 'Chi tiết ›' : 'Details ›',
                    style: context.text.labelMedium,
                  ),
                ],
              ),
              Gap.gapSm,
              if (mass == 0 && summary?.dishesCooked == 0)
                Text(
                  locale.startsWith('vi')
                      ? 'Nấu món đầu tiên từ đồ sẵn có để ghi nhận dấu ấn căn bếp tháng này'
                      : 'Cook with your pantry to start recording this month’s impact.',
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _PassportMetric(
                        value: massText,
                        label: l10n.passportSavedMass,
                      ),
                    ),
                    Expanded(
                      child: _PassportMetric(
                        value: summary?.onTimePercent == null
                            ? '—'
                            : '${summary!.onTimePercent}%',
                        label: l10n.passportOnTime,
                      ),
                    ),
                    Expanded(
                      child: _PassportMetric(
                        value: summary == null
                            ? '—'
                            : '${summary!.dishesCooked}',
                        label: l10n.passportMeals,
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
}

class _PassportMetric extends StatelessWidget {
  const _PassportMetric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: AppTypography.tabular(context.text.titleLarge)),
      Text(label, style: context.text.bodySmall),
    ],
  );
}

class _KitchenBentoTile extends StatelessWidget {
  const _KitchenBentoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surfaceContainerLowest,
    shape: RoundedRectangleBorder(
      borderRadius: Radii.brLg,
      side: BorderSide(color: context.sweep.hairline),
    ),
    child: InkWell(
      borderRadius: Radii.brLg,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Gap.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: context.homeBrand),
                Gap.gapXxs,
                Expanded(
                  child: Text(
                    subtitle,
                    textAlign: TextAlign.end,
                    style: AppTypography.tabular(context.text.titleSmall),
                  ),
                ),
              ],
            ),
            Gap.gapSm,
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleSmall,
            ),
          ],
        ),
      ),
    ),
  );
}
