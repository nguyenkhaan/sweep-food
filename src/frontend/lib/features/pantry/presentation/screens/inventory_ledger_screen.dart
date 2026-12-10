import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';
import 'package:sweepfood/core/widgets/async_value_widget.dart';
import 'package:sweepfood/core/widgets/emerald_split_header.dart';
import 'package:sweepfood/core/widgets/empty_state.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_timeline.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/inventory_ledger_controller.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/inventory_movement_card.dart';

typedef _History = ({Map<DateTime, List<MovementEvent>> days, bool more});
final _historyProvider = Provider.autoDispose
    .family<AsyncValue<_History>, (String?, String?)>((ref, args) {
      return ref.watch(inventoryLedgerControllerProvider(args.$1)).whenData((
        page,
      ) {
        // The oldest loaded day may still be split across API pages.
        final boundary = page.hasMore && page.items.isNotEmpty
            ? ledgerDay(page.items.last.createdAt)
            : null;
        final rows = boundary == null
            ? page.items
            : page.items.where((e) => ledgerDay(e.createdAt) != boundary);
        return (
          days: inventoryTimeline(rows, batchName: args.$2),
          more: page.hasMore,
        );
      });
    });
final _shortDay = DateFormat('dd/MM'), _longDay = DateFormat('dd/MM/yyyy');
String _heading(DateTime date, DateTime today) {
  if (date == today) return 'HÔM NAY · ${_shortDay.format(date)}';
  if (date == DateTime(today.year, today.month, today.day - 1)) {
    return 'HÔM QUA · ${_shortDay.format(date)}';
  }
  return _longDay.format(date);
}

class InventoryLedgerScreen extends ConsumerStatefulWidget {
  const InventoryLedgerScreen({this.batchId, this.batchName, super.key});
  final String? batchId, batchName;
  @override
  ConsumerState<InventoryLedgerScreen> createState() =>
      _InventoryLedgerScreenState();
}

class _InventoryLedgerScreenState extends ConsumerState<InventoryLedgerScreen> {
  MovementKind? filter;
  bool busy = false, pagingError = false;
  Future<void> _older() async {
    if (busy) return;
    setState(() {
      busy = true;
      pagingError = false;
    });
    try {
      await ref
          .read(inventoryLedgerControllerProvider(widget.batchId).notifier)
          .loadMore();
    } catch (_) {
      if (mounted) setState(() => pagingError = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(
      _historyProvider((widget.batchId, widget.batchName)),
    );
    return EmeraldSystemOverlay(
      child: Scaffold(
        backgroundColor: context.homeCanvas,
        body: Column(
          children: [
            EmeraldSplitHeader(
              title: 'Lịch sử biến động kho',
              subtitle: widget.batchName == null
                  ? null
                  : formatIngredientName(widget.batchName!),
              sheetColor: context.homeCanvas,
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Gap.md),
              child: Row(
                children: [
                  for (final k in [null, ...MovementKind.values])
                    Padding(
                      padding: const EdgeInsets.only(right: Gap.xs),
                      child: ChoiceChip(
                        label: Text(k?.filterLabel ?? 'Tất cả'),
                        selected: k == filter,
                        onSelected: (_) => setState(() {
                          filter = k;
                          pagingError = false;
                        }),
                        showCheckmark: false,
                        shape: const StadiumBorder(),
                        backgroundColor: context.homeCard,
                        selectedColor: context.homeBrand,
                        side: BorderSide(
                          color: k == filter
                              ? context.homeBrand
                              : context.homeLine,
                        ),
                        labelStyle: context.text.labelMedium?.copyWith(
                          color: k == filter
                              ? context.colors.onPrimary
                              : context.homeMeta,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: AsyncValueWidget<_History>(
                value: history,
                onRetry: () => ref.invalidate(
                  inventoryLedgerControllerProvider(widget.batchId),
                ),
                data: (page) {
                  final today = ledgerDay(DateTime.now());
                  final blocks = <Widget>[];
                  for (final day in page.days.entries) {
                    final events = day.value
                        .where((e) => filter == null || e.kind == filter)
                        .toList();
                    if (events.isEmpty) continue;
                    blocks.add(
                      Padding(
                        padding: const EdgeInsets.only(top: 18, bottom: Gap.xs),
                        child: Text(
                          _heading(day.key, today),
                          style: context.text.labelSmall?.copyWith(
                            color: context.homeMeta,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.55,
                          ),
                        ),
                      ),
                    );
                    for (var i = 0; i < events.length;) {
                      final first = events[i++];
                      if (first.grouped) {
                        blocks.add(
                          MovementSessionCard(
                            first,
                            key: ValueKey((day.key, first.id)),
                          ),
                        );
                      } else {
                        final singles = [first];
                        while (i < events.length && !events[i].grouped) {
                          singles.add(events[i++]);
                        }
                        blocks.add(
                          MovementPanel(
                            child: Column(
                              children: [
                                for (var j = 0; j < singles.length; j++) ...[
                                  if (j > 0)
                                    Divider(
                                      height: 1,
                                      indent: 64,
                                      color: context.homeLine,
                                    ),
                                  SingleMovementRow(singles[j]),
                                ],
                              ],
                            ),
                          ),
                        );
                      }
                      blocks.add(const SizedBox(height: 10));
                    }
                  }
                  if (blocks.isEmpty && page.more && !busy && !pagingError) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && !busy) _older();
                    });
                  }
                  if (blocks.isEmpty && !page.more) {
                    blocks.add(
                      EmptyState(
                        illustrationAsset:
                            'assets/illustrations/empty_ledger.svg',
                        icon: AppIcons.receipt,
                        title: page.days.isEmpty
                            ? 'Chưa có lịch sử biến động kho'
                            : 'Không có biến động nào trong mục này',
                        message: page.days.isEmpty
                            ? 'Mọi lần nhập kho, nấu ăn hay chỉnh sửa sẽ được ghi lại tại đây.'
                            : 'Chọn mục khác để xem lịch sử.',
                      ),
                    );
                  }
                  if (page.more) {
                    blocks.add(
                      busy
                          ? const Center(child: CircularProgressIndicator())
                          : TextButton(
                              onPressed: _older,
                              child: Text(
                                pagingError
                                    ? 'Chưa tải được · Thử lại'
                                    : 'Xem lịch sử trước đó',
                              ),
                            ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () => ref
                        .read(
                          inventoryLedgerControllerProvider(
                            widget.batchId,
                          ).notifier,
                        )
                        .refresh(),
                    child: ListView.builder(
                      key: PageStorageKey((widget.batchId, filter)),
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        Gap.md,
                        0,
                        Gap.md,
                        MediaQuery.paddingOf(context).bottom + Gap.xl,
                      ),
                      itemCount: blocks.length,
                      itemBuilder: (_, i) => blocks[i],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
