// lib/features/ingest/presentation/screens/add_entry_chooser_sheet.dart
// G-03 — Sheet chọn phương thức nhập nguyên liệu (Unified Material 3 Sheet)

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_motion.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';

/// Mở sheet này thay vì navigate — dùng [showAddEntryChooser].
Future<void> showAddEntryChooser(BuildContext context) {
  return showAppBottomSheet<void>(
    context,
    builder: (_) => const AddEntryChooserSheet(),
  );
}

/// G-03 — Unified 4-option sheet for adding pantry ingredients.
class AddEntryChooserSheet extends StatelessWidget {
  const AddEntryChooserSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final sweep = context.sweep;
    final l10n = context.l10n;

    final options = [
      (
        icon: AppIcons.camera,
        bg: cs.primaryContainer,
        fg: cs.primary,
        title: l10n.fridgeCaptureTitle,
        subtitle: l10n.fridgeCaptureSubtitle,
        route: '${Routes.pantry}/${Routes.scanCamera}?mode=fridge',
      ),
      (
        icon: AppIcons.scan,
        bg: sweep.tierFreezer.bg,
        fg: sweep.tierFreezer.fg,
        title: l10n.chooserScanOcr,
        subtitle: l10n.chooserScanOcrSub,
        route: '${Routes.pantry}/${Routes.scanCamera}?mode=label',
      ),
      (
        icon: AppIcons.mic,
        bg: sweep.culinaryAccentBg,
        fg: sweep.culinaryAccent,
        title: l10n.chooserVoice,
        subtitle: l10n.chooserVoiceSub,
        route: '${Routes.pantry}/${Routes.scanVoiceCapture}',
      ),
      (
        icon: AppIcons.keyboard,
        bg: sweep.subtleFill,
        fg: cs.onSurface,
        title: l10n.chooserManual,
        subtitle: l10n.chooserManualSub,
        route: '${Routes.pantry}/${Routes.addIngredient}',
      ),
    ];

    final isVi = Localizations.localeOf(context).languageCode == 'vi';
    return SheetBody(
      icon: AppIcons.add,
      title: l10n.pantryAddIngredient,
      subtitle: isVi
          ? 'Chọn cách nhanh nhất để đưa thực phẩm vào kho'
          : 'Pick the fastest way to add food to your pantry',
      child: SingleChildScrollView(
        child: Material(
          color: cs.surfaceContainerLowest,
          shape: RoundedRectangleBorder(
            borderRadius: Radii.brLg,
            side: BorderSide(color: sweep.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) Divider(height: 1, color: sweep.hairline),
                _EntryOptionRow(
                  icon: options[i].icon,
                  iconBg: options[i].bg,
                  iconFg: options[i].fg,
                  title: options[i].title,
                  subtitle: options[i].subtitle,
                  onTap: () {
                    final router = GoRouter.of(context);
                    router.pop();
                    router.push(options[i].route);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryOptionRow extends StatelessWidget {
  const _EntryOptionRow({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sweep = context.sweep;
    return InkWell(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.md,
            vertical: Gap.sm + 2,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: Radii.brMd,
                ),
                child: ExcludeSemantics(
                  child: Icon(icon, size: 20, color: iconFg),
                ),
              ),
              const SizedBox(width: Gap.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: context.text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      style: context.text.bodySmall?.copyWith(
                        color: sweep.textSecondary,
                      ),
                    ),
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
    );
  }
}
