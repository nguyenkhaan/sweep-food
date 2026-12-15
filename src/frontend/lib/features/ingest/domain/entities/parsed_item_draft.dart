import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/features/pantry/domain/entities/freshness_estimate.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item_draft.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

part 'parsed_item_draft.freezed.dart';

/// One item parsed from OCR label / receipt / voice ingestion, shown on the
/// review screens (I-03 / I-05 / I-07) before the user confirms it into the
/// pantry. Defaults are neutral — real values come from the [ScanJob].
@freezed
abstract class ParsedItemDraft with _$ParsedItemDraft {
  const ParsedItemDraft._();

  const factory ParsedItemDraft({
    @Default('') String name,
    @Default('') String category,
    @Default(0) double quantity,
    @Default(MeasurementUnit.gram) MeasurementUnit unit,
    @Default(StorageTier.fridge) StorageTier storageTier,
    DateTime? packedDate,
    DateTime? expiryDate,
    int? priceVnd,

    /// Catalog `master_ingredient_id` matched by the smart parser; enables
    /// FreshCheck and links the saved batch to the catalog.
    String? ingredientId,
    String? photoConfidence,
    String? photoNote,
    /// Normalized left, top, width and height in the oriented source photo.
    List<double>? boundingBox,
    String? mediaUrl,

    /// FreshCheck estimate accepted when no printed expiry date exists.
    FreshnessEstimate? freshness,

    /// The OCR / ASR filled this field with low confidence — flag it for review.
    @Default(false) bool isExpiryWarn,
    String? imagePath,
  }) = _ParsedItemDraft;

  bool get isValid => name.trim().isNotEmpty && quantity.isFinite && quantity > 0;

  /// Whether the smart parser recognized this food (it is linked to a catalog
  /// ingredient). Foods it cannot recognize are not supported and cannot be
  /// added to the pantry.
  bool get isSupported => ingredientId != null;

  PantryItemDraft toPantryItemDraft({
    PantrySource source = PantrySource.labelScan,
  }) {
    return PantryItemDraft(
      name: name,
      category: category,
      quantity: quantity,
      unit: unit,
      storageTier: storageTier,
      source: source,
      packedDate: packedDate,
      expiryDate: expiryDate,
      priceVnd: priceVnd,
      ingredientId: ingredientId,
      mediaUrl: mediaUrl,
      freshness: freshness,
    );
  }
}
