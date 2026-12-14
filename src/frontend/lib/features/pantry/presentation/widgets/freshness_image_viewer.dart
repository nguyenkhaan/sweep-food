import 'package:flutter/material.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/features/pantry/data/models/freshness_dto.dart';

class FreshnessImageViewer extends StatefulWidget {
  const FreshnessImageViewer({
    required this.photos,
    required this.index,
    required this.compare,
    super.key,
  });
  final List<FreshnessQuestionOptionDto> photos;
  final int index;
  final bool compare;

  @override
  State<FreshnessImageViewer> createState() => _FreshnessImageViewerState();
}

class _FreshnessImageViewerState extends State<FreshnessImageViewer> {
  late int current = widget.index;
  late int other = (current + 1) % widget.photos.length;
  int revision = 0;

  void change(int i) {
    if (i >= 0 && i < widget.photos.length) setState(() => current = i);
  }

  Future<void> compare() async {
    final value = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => FreshnessImageViewer(
          photos: widget.photos,
          index: current,
          compare: true,
        ),
      ),
    );
    if (mounted && value != null) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    final p = widget.photos[current];
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final many = widget.photos.length > 1;
    final photo = _ZoomPhoto(
      key: ValueKey(current),
      option: p,
      swipe: many ? (delta) => change(current + delta) : null,
    );
    final details = SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(p.labelVi, style: context.text.titleMedium),
          if (p.guidanceVi?.trim().isNotEmpty ?? false)
            Text(p.guidanceVi!, style: context.text.bodyMedium),
          if (many)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (i, item) in widget.photos.indexed)
                    Semantics(
                      button: true,
                      selected: current == i,
                      label: item.labelVi,
                      child: InkWell(
                        onTap: () => change(i),
                        child: Container(
                          width: 60,
                          height: 60,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              width: 2,
                              color: current == i
                                  ? context.colors.primary
                                  : context.colors.outlineVariant,
                            ),
                          ),
                          child: Image.network(
                            item.imageUrl!,
                            fit: BoxFit.contain,
                            cacheWidth: 160,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) =>
                                const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: FilledButton(
              onPressed: () => Navigator.pop(context, p.value),
              child: Text(t.freshPick),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: context.colors.surface,
      appBar: AppBar(
        backgroundColor: context.colors.surface,
        title: Text(
          widget.compare
              ? t.freshCompare
              : '${t.freshView} · ${current + 1}/${widget.photos.length}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (widget.compare)
            TextButton(
              onPressed: () => setState(() => revision++),
              child: Text(t.freshReset),
            )
          else if (many)
            TextButton(onPressed: compare, child: Text(t.freshCompare)),
        ],
      ),
      body: SafeArea(
        child: widget.compare
            ? Column(
                children: [
                  Expanded(
                    child: Flex(
                      direction: landscape ? Axis.horizontal : Axis.vertical,
                      children: [
                        Expanded(child: panel(current, true)),
                        if (landscape)
                          const VerticalDivider(width: 1)
                        else
                          const Divider(height: 1),
                        Expanded(child: panel(other, false)),
                      ],
                    ),
                  ),
                  if (!landscape)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        t.freshPairHint,
                        style: context.text.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              )
            : landscape
            ? Row(
                children: [
                  Expanded(child: photo),
                  Expanded(child: details),
                ],
              )
            : LayoutBuilder(
                builder: (_, c) => Column(
                  children: [
                    Expanded(child: photo),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: c.maxHeight * .46),
                      child: details,
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget panel(int index, bool first) {
    final item = widget.photos[index];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: widget.photos.length == 2
                    ? Text(
                        item.labelVi,
                        style: context.text.titleSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      )
                    : DropdownButton<int>(
                        isExpanded: true,
                        value: index,
                        items: [
                          for (final (i, p) in widget.photos.indexed)
                            if (i != (first ? other : current))
                              DropdownMenuItem(
                                value: i,
                                child: Text(
                                  p.labelVi,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                        ],
                        onChanged: (i) {
                          if (i != null) {
                            setState(() {
                              if (first) {
                                current = i;
                              } else {
                                other = i;
                              }
                            });
                          }
                        },
                      ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, item.value),
                child: Text(context.l10n.freshPickSide(first ? 'A' : 'B')),
              ),
            ],
          ),
        ),
        Expanded(
          child: _ZoomPhoto(key: ValueKey('$index-$revision'), option: item),
        ),
      ],
    );
  }
}

class _ZoomPhoto extends StatefulWidget {
  const _ZoomPhoto({required this.option, this.swipe, super.key});
  final FreshnessQuestionOptionDto option;
  final ValueChanged<int>? swipe;
  @override
  State<_ZoomPhoto> createState() => _ZoomPhotoState();
}

class _ZoomPhotoState extends State<_ZoomPhoto> {
  final transform = TransformationController();
  Offset tap = Offset.zero;
  int attempt = 0;
  double? drag;
  double get scale => transform.value.getMaxScaleOnAxis();
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  void zoom(double target, Size size, [Offset? focal]) {
    final z = target.clamp(1.0, 5.0);
    final anchor = focal ?? size.center(Offset.zero);
    final offset = anchor - transform.toScene(anchor) * z;
    transform.value = Matrix4.identity()
      ..translateByDouble(
        offset.dx.clamp(size.width * (1 - z), 0.0),
        offset.dy.clamp(size.height * (1 - z), 0.0),
        0,
        1,
      )
      ..scaleByDouble(z, z, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.l10n;
    return LayoutBuilder(
      builder: (_, box) {
        final size = Size(
          box.maxWidth,
          (box.maxHeight - 48).clamp(0.0, double.infinity),
        );
        return Column(
          children: [
            Expanded(
              child: ColoredBox(
                color: context.colors.surfaceContainerLow,
                child: GestureDetector(
                  onDoubleTapDown: (d) => tap = d.localPosition,
                  onDoubleTap: () => zoom(scale > 1.01 ? 1 : 2.5, size, tap),
                  child: InteractiveViewer(
                    transformationController: transform,
                    maxScale: 5,
                    onInteractionStart: (d) =>
                        drag = scale <= 1.01 && d.pointerCount == 1 ? 0 : null,
                    onInteractionUpdate: (d) {
                      if (d.pointerCount != 1 || scale > 1.01) drag = null;
                      if (drag != null) drag = drag! + d.focalPointDelta.dx;
                    },
                    onInteractionEnd: (_) {
                      if ((drag?.abs() ?? 0) > 48) {
                        widget.swipe?.call(drag! < 0 ? 1 : -1);
                      }
                      drag = null;
                    },
                    child: SizedBox.expand(
                      child: Image.network(
                        widget.option.imageUrl!,
                        key: ValueKey(attempt),
                        semanticLabel: widget.option.labelVi,
                        fit: BoxFit.contain,
                        cacheWidth: 1400,
                        frameBuilder: (_, child, frame, sync) =>
                            frame == null && !sync
                            ? const Center(child: CircularProgressIndicator())
                            : child,
                        errorBuilder: (_, _, _) => Center(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(t.freshError),
                                TextButton(
                                  onPressed: () => setState(() => attempt++),
                                  child: Text(t.commonRetry),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: ValueListenableBuilder<Matrix4>(
                valueListenable: transform,
                builder: (_, _, _) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: t.freshZoomOut,
                        onPressed: scale > 1.001
                            ? () => zoom(scale / 1.5, size)
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      SizedBox(
                        width: 60,
                        child: Text(
                          '${scale.toStringAsFixed(1)}×',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        tooltip: t.freshZoomIn,
                        onPressed: scale < 4.999
                            ? () => zoom(scale * 1.5, size)
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                      TextButton(
                        onPressed: () => zoom(1, size),
                        child: Text(t.freshFit),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
