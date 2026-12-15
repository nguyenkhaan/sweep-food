import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/core/media/ingredient_photo.dart';
import 'package:sweepfood/core/utils/extensions/build_context_x.dart';
import 'package:sweepfood/core/widgets/app_snackbar.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';

/// The image moves behind a fixed square. Preview and export use the same
/// source rectangle, including after a rotation of the device.
class IngredientCropScreen extends StatefulWidget {
  const IngredientCropScreen({
    super.key,
    required this.path,
    required this.item,
  });
  final String path;
  final ParsedItemDraft item;

  @override
  State<IngredientCropScreen> createState() => _IngredientCropScreenState();
}

class _IngredientCropScreenState extends State<IngredientCropScreen> {
  ui.Image? _photo;
  late Rect _crop;
  late Rect _start;
  late Offset _anchor;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final photo = await openIngredientPhoto(widget.path);
      if (!mounted) {
        photo.dispose();
        return;
      }
      setState(() {
        _photo = photo;
        _crop = initialCrop(photoSize(photo), widget.item.boundingBox);
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _photo?.dispose();
    super.dispose();
  }

  Future<void> _save(ui.Image photo) async {
    setState(() => _saving = true);
    final rect = _crop;
    final box = normalizedCrop(photoSize(photo), rect);
    try {
      final media = await encodeCrop(photo, rect);
      if (mounted) {
        Navigator.pop(
          context,
          widget.item.copyWith(mediaUrl: media, boundingBox: box),
        );
      }
    } on Exception {
      if (!mounted) return;
      setState(() => _saving = false);
      AppSnack.show(context, context.l10n.fridgeCropError);
    }
  }

  Widget _viewport(ui.Image photo, double side) {
    final size = photoSize(photo);
    return SizedBox.square(
      dimension: side,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: (details) {
          _start = _crop;
          _anchor =
              _start.topLeft + details.localFocalPoint * (_start.width / side);
        },
        onScaleUpdate: (details) {
          final width = (_start.width / details.scale)
              .clamp(size.shortestSide / 16, size.shortestSide)
              .toDouble();
          final center =
              _anchor +
              (Offset(side / 2, side / 2) - details.localFocalPoint) *
                  (width / side);
          setState(() => _crop = squareCrop(size, center, width));
        },
        child: CustomPaint(
          painter: _CropPainter(photo, _crop, context.colors.surface),
        ),
      ),
    );
  }

  Widget _overview(ui.Image photo) {
    final size = photoSize(photo);
    final scale = 96 / size.longestSide;
    final frame = Rect.fromLTWH(
      _crop.left * scale,
      _crop.top * scale,
      _crop.width * scale,
      _crop.height * scale,
    );
    final colors = context.colors;
    return GestureDetector(
      onTapDown: (event) => setState(() {
        _crop = squareCrop(size, event.localPosition / scale, _crop.width);
      }),
      child: SizedBox.fromSize(
        size: size * scale,
        child: Stack(
          fit: StackFit.expand,
          children: [
            RawImage(image: photo, fit: BoxFit.fill),
            Positioned.fromRect(
              rect: frame,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: colors.onPrimary, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: colors.primary,
                      spreadRadius: 1,
                      blurStyle: BlurStyle.outer,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _editor(ui.Image photo) {
    final l10n = context.l10n;
    final size = photoSize(photo);
    final zoom = math.log(size.shortestSide / _crop.width) / math.ln2;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(
          constraints.maxWidth - Gap.lg * 2,
          math.max(180.0, constraints.maxHeight * .52),
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.all(Gap.lg),
          child: Column(
            children: [
              _viewport(photo, side),
              Gap.gapMd,
              Row(
                children: [
                  _overview(photo),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Text(
                      l10n.fridgeCropHelp,
                      style: context.text.bodyMedium,
                    ),
                  ),
                ],
              ),
              Semantics(
                label: l10n.fridgeCropZoom,
                child: Row(
                  children: [
                    const Icon(Icons.zoom_out),
                    Expanded(
                      child: Slider(
                        value: zoom.clamp(0.0, 4.0).toDouble(),
                        max: 4,
                        onChanged: (v) => setState(() {
                          _crop = squareCrop(
                            size,
                            _crop.center,
                            size.shortestSide / math.pow(2, v),
                          );
                        }),
                      ),
                    ),
                    const Icon(Icons.zoom_in),
                  ],
                ),
              ),
              Gap.gapSm,
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ? null : () => _save(photo),
                  icon: const Icon(Icons.check),
                  label: Text(l10n.fridgeCropSave),
                ),
              ),
              if (widget.item.mediaUrl != null)
                TextButton(
                  onPressed: () => Navigator.pop(
                    context,
                    widget.item.copyWith(mediaUrl: null),
                  ),
                  child: Text(l10n.fridgeCropRemove),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final photo = _photo;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item.name, overflow: TextOverflow.ellipsis),
        actions: [
          if (photo != null)
            IconButton(
              tooltip: l10n.fridgeCropReset,
              icon: const Icon(Icons.restart_alt),
              onPressed: _saving
                  ? null
                  : () => setState(() {
                      _crop = initialCrop(
                        photoSize(photo),
                        widget.item.boundingBox,
                      );
                    }),
            ),
        ],
      ),
      body: SafeArea(
        child: _failed
            ? Center(child: Text(l10n.fridgeCropError))
            : photo == null
            ? const Center(child: CircularProgressIndicator())
            : AbsorbPointer(absorbing: _saving, child: _editor(photo)),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.photo, this.crop, this.color);
  final ui.Image photo;
  final Rect crop;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawImageRect(
      photo,
      crop,
      area,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final grid = Paint()..color = color.withValues(alpha: .55);
    for (final ratio in [1 / 3, 2 / 3]) {
      final p = size.width * ratio;
      canvas.drawLine(Offset(p, 0), Offset(p, size.height), grid);
      canvas.drawLine(Offset(0, p), Offset(size.width, p), grid);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      photo != old.photo || crop != old.crop || color != old.color;
}
