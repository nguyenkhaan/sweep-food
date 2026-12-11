import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/core/widgets/app_bottom_sheet.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list_item.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';

/// Displays authoritative shortages and offers shopping or a smaller serving.
class PostCookMissingSheet extends ConsumerStatefulWidget {
  const PostCookMissingSheet({
    required this.dishName,
    required this.servings,
    required this.missingIngredients,
    this.scaledIngredients = const [],
    this.onCookSuccess,
    this.onRecheck,
    this.onReduceServings,
    super.key,
  });

  final String dishName;
  final double servings;
  final List<MissingIngredientPreview> missingIngredients;
  final List<ScaledPreviewIngredient> scaledIngredients;
  final VoidCallback? onCookSuccess;
  final VoidCallback? onRecheck;
  final VoidCallback? onReduceServings;

  static Future<void> show(
    BuildContext context, {
    required String dishName,
    required double servings,
    required List<MissingIngredientPreview> missingIngredients,
    List<ScaledPreviewIngredient> scaledIngredients = const [],
    VoidCallback? onCookSuccess,
    VoidCallback? onRecheck,
    VoidCallback? onReduceServings,
  }) {
    return showAppBottomSheet<void>(
      context,
      builder: (_) => PostCookMissingSheet(
        dishName: dishName,
        servings: servings,
        missingIngredients: missingIngredients,
        scaledIngredients: scaledIngredients,
        onCookSuccess: onCookSuccess,
        onRecheck: onRecheck,
        onReduceServings: onReduceServings,
      ),
    );
  }

  @override
  ConsumerState<PostCookMissingSheet> createState() =>
      _PostCookMissingSheetState();
}

class _PostCookMissingSheetState extends ConsumerState<PostCookMissingSheet> {
  bool _adding = false;

  Future<void> _addAllToShopping() async {
    if (_adding || widget.missingIngredients.isEmpty) return;
    setState(() => _adding = true);

    try {
      final controller = ref.read(shoppingListControllerProvider.notifier);
      for (final item in widget.missingIngredients) {
        await controller.addManualItem(
          ShoppingListItemDraft(
            name: item.ingredientName,
            quantity: item.missingQuantity,
            unit: item.unit,
          ),
        );
      }
      if (mounted) {
        Navigator.of(context).pop();
        AppSnack.show(
          context,
          'Đã thêm ${widget.missingIngredients.length} nguyên liệu thiếu vào danh sách mua sắm!',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnack.show(context, 'Có lỗi khi thêm vào danh sách mua: $e');
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.missingIngredients.length;
    final servingsInt = widget.servings.toInt();

    final sweep = context.sweep;
    return SheetBody(
      icon: AppIcons.archive,
      iconBg: sweep.soon.bg,
      iconFg: sweep.soon.fg,
      title: 'Chưa đủ nguyên liệu ($servingsInt phần)',
      subtitle: 'Cần bổ sung $count nguyên liệu để nấu món này',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Kho hiện tại không có đủ số lượng nguyên liệu sau để nấu:',
            style: context.text.bodySmall?.copyWith(
              color: sweep.textSecondary,
            ),
          ),
          const SizedBox(height: Gap.sm),
          SheetGroupCard(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.missingIngredients.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: sweep.hairline),
                itemBuilder: (context, index) {
                  final item = widget.missingIngredients[index];
                  final recipeIngredient = widget.scaledIngredients.where(
                    (ingredient) => item.recipeIngredientId.isNotEmpty
                        ? ingredient.recipeIngredientId == item.recipeIngredientId
                        : ingredient.ingredientName == item.ingredientName,
                  ).firstOrNull;

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Gap.md,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          AppIcons.minus,
                          color: sweep.expired.fg,
                          size: 16,
                        ),
                        const SizedBox(width: Gap.xs + 2),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.ingredientName,
                                style: context.text.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (recipeIngredient != null &&
                                  recipeIngredient.quantityLabel.isNotEmpty)
                                Text(
                                  '${context.l10n.safetyDiagnosticIngredient}: '
                                  '${recipeIngredient.quantityLabel}',
                                  style: context.text.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: Gap.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: sweep.expired.bg,
                            borderRadius: BorderRadius.circular(Radii.pill),
                          ),
                          child: Text(
                            'Thiếu ${formatQuantity(item.missingQuantity, item.unit)}',
                            style: context.text.labelSmall?.copyWith(
                              letterSpacing: 0,
                              color: sweep.expired.fg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: Gap.md),
          SheetWarmButton(
            loading: _adding,
            icon: AppIcons.shopping,
            label: _adding
                ? 'Đang thêm...'
                : 'Thêm $count nguyên liệu vào danh sách mua',
            onPressed: _adding ? null : _addAllToShopping,
          ),
          if (widget.onRecheck != null) ...[
            const SizedBox(height: Gap.xs + 2),
            SheetCancelButton(
              icon: AppIcons.cook,
              label: context.l10n.commonRetry,
              onPressed: () {
                Navigator.of(context).pop();
                widget.onRecheck!();
              },
            ),
          ],
          if (widget.servings > 1 && widget.onReduceServings != null) ...[
            const SizedBox(height: Gap.xs),
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onReduceServings!();
              },
              icon: const Icon(AppIcons.filter, size: 17),
              label: Text(
                'Thử giảm khẩu phần (${widget.servings == 4 ? "2" : "1"} phần)',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
