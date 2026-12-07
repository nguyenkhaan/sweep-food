import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_typography.dart';
import 'package:sweepfood/app/theme/home_theme.dart';
import 'package:sweepfood/app/theme/inventory_timeline_theme.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_timeline.dart';

final _clock = DateFormat('HH:mm');

class MovementPanel extends StatelessWidget {
  const MovementPanel({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: context.homeCard,
    shape: RoundedRectangleBorder(
      borderRadius: Radii.brLg,
      side: BorderSide(color: context.homeLine),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.kind);
  final MovementKind kind;
  @override
  Widget build(BuildContext context) {
    final (icon, fg, bg) = switch (kind) {
      MovementKind.cooking => (
        AppIcons.utensils,
        context.ledgerCookingInk,
        context.ledgerCookingFill,
      ),
      MovementKind.intake => (
        AppIcons.add,
        context.homeBrand,
        context.homeTonal,
      ),
      MovementKind.discard => (
        AppIcons.trash,
        context.ledgerDiscardInk,
        context.ledgerDiscardFill,
      ),
      MovementKind.manual => (
        AppIcons.edit,
        context.homeMeta,
        context.homeSubtle,
      ),
    };
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: fg),
    );
  }
}

String _balance(MovementLine l) =>
    '${formatQuantity(l.before, l.unit)} → ${formatQuantity(l.after, l.unit)}';
String _delta(MovementLine l) =>
    '${l.change > 0
        ? '+'
        : l.change < 0
        ? '−'
        : ''}${formatQuantity(l.change.abs(), l.unit)}';
TextStyle? _name(BuildContext c) => c.text.titleSmall?.copyWith(
  fontSize: 15,
  fontWeight: FontWeight.w600,
  color: c.homeInk,
);
TextStyle? _meta(BuildContext c) =>
    AppTypography.tabular(c.text.bodySmall?.copyWith(color: c.ledgerMeta));
TextStyle? _amount(BuildContext c, MovementKind kind) => AppTypography.tabular(
  _name(c)?.copyWith(
    color: switch (kind) {
      MovementKind.intake => c.homeBrand,
      MovementKind.discard => c.ledgerDiscardInk,
      MovementKind.cooking => c.homeInk,
      MovementKind.manual => c.homeMeta,
    },
  ),
);

class SingleMovementRow extends StatelessWidget {
  const SingleMovementRow(this.event, {super.key});
  final MovementEvent event;
  @override
  Widget build(BuildContext context) {
    final l = event.lines.single;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.md, vertical: 14),
      child: Row(
        children: [
          _Badge(event.kind),
          Gap.gapSm,
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.name, style: _name(context)),
                Text(
                  '${_clock.format(event.time)} · ${event.context}',
                  style: _meta(context),
                ),
              ],
            ),
          ),
          if (event.hasQuantity) ...[
            Gap.gapXs,
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_delta(l), style: _amount(context, event.kind)),
                  Text(
                    _balance(l),
                    textAlign: TextAlign.end,
                    style: _meta(context),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class MovementSessionCard extends StatefulWidget {
  const MovementSessionCard(this.event, {super.key});
  final MovementEvent event;
  @override
  State<MovementSessionCard> createState() => _MovementSessionCardState();
}

class _MovementSessionCardState extends State<MovementSessionCard> {
  bool open = false;
  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 190);
    final preview = e.lines.map((l) => l.name).toSet().take(3).join(', ');
    return MovementPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              onTap: () => setState(() => open = !open),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.md,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    _Badge(e.kind),
                    Gap.gapSm,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.context, style: _name(context)),
                          Text(
                            '${_clock.format(e.time)} · ${e.ingredientCount} nguyên liệu',
                            style: _meta(context),
                          ),
                          if (!open)
                            Text(
                              preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _meta(context),
                            ),
                        ],
                      ),
                    ),
                    Gap.gapXs,
                    AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.keyboard_arrow_down,
                        color: context.homeMeta,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            alignment: Alignment.topCenter,
            duration: duration,
            curve: Curves.easeOutCubic,
            child: open
                ? Column(
                    children: [
                      Divider(height: 1, color: context.ledgerDivider),
                      for (final l in e.lines)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Gap.md,
                            vertical: Gap.xs,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l.name,
                                      style: context.text.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w500,
                                        color: context.homeInk,
                                      ),
                                    ),
                                    Text.rich(
                                      TextSpan(
                                        text: _balance(l),
                                        children: [
                                          if (l.depleted)
                                            TextSpan(
                                              text: ' · Hết',
                                              style: TextStyle(
                                                color: context.homeAmber,
                                              ),
                                            ),
                                        ],
                                      ),
                                      style: _meta(context),
                                    ),
                                  ],
                                ),
                              ),
                              Gap.gapXs,
                              Text(_delta(l), style: _amount(context, e.kind)),
                            ],
                          ),
                        ),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}
