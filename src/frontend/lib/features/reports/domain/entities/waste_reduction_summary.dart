import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

part 'waste_reduction_summary.freezed.dart';

enum ReportPeriod {
  week('week'),
  month('month');

  const ReportPeriod(this.wire);
  final String wire;

  String label(AppL10n l10n) => switch (this) {
    ReportPeriod.week => l10n.reportPeriodWeek,
    ReportPeriod.month => l10n.reportPeriodMonth,
  };

  static ReportPeriod fromWire(String? v) => ReportPeriod.values.firstWhere(
    (p) => p.wire == v,
    orElse: () => ReportPeriod.month,
  );
}

/// One weekly saved-mass bar, stored in grams.
@freezed
abstract class WasteReductionBar with _$WasteReductionBar {
  const factory WasteReductionBar({required String label, required int value}) =
      _WasteReductionBar;
}

/// One top saved ingredient and its saved mass in grams.
@freezed
abstract class WasteReductionCategory with _$WasteReductionCategory {
  const factory WasteReductionCategory({
    required String category,
    required int count,
    required int colorValue,
  }) = _WasteReductionCategory;
}

/// R-01 evidence-backed estimate of food mass saved.
@freezed
abstract class WasteReductionSummary with _$WasteReductionSummary {
  const WasteReductionSummary._();

  const factory WasteReductionSummary({
    required ReportPeriod period,
    required String periodLabel,
    required int itemsUsedBeforeExpiry,
    required double wasteAvoidedKg,
    required int dishesCooked,
    int? onTimePercent,
    int? savedIngredientCount,
    @Default(<WasteReductionBar>[]) List<WasteReductionBar> weeklyBars,
    @Default(<WasteReductionCategory>[])
    List<WasteReductionCategory> byCategory,
  }) = _WasteReductionSummary;

  bool get isEmpty => wasteAvoidedKg == 0;

  String get wasteAvoidedLabel =>
      '${wasteAvoidedKg.toStringAsFixed(3).replaceAll('.', ',')} kg';

  int get maxBar => weeklyBars.fold(1, (m, b) => b.value > m ? b.value : m);
}
