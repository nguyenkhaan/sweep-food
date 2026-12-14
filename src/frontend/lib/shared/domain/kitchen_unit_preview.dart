import 'package:sweepfood/core/utils/formatters/quantity_format.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

/// Representative grams per `củ` (`ROOT`), mirrored from `AI/kitchen_measures.py`.
const Map<String, double> _rootGramsByName = {
  'hành tím (hành củ, hành khô)': 8.0,
  'hành tây': 150.0,
  'cà rốt': 80.0,
  'tỏi': 40.0,
  'gừng': 30.0,
  'khoai tây': 120.0,
  'củ cải trắng': 400.0,
  'nghệ tươi': 20.0,
};

/// Representative grams per `quả` (`FRUIT`), mirrored from `AI/kitchen_measures.py`.
const Map<String, double> _fruitGramsByName = {
  'trứng gà': 55.0,
  'trứng cút': 10.0,
  'cà chua': 110.0,
  'chanh': 60.0,
  'dưa chuột': 150.0,
  'ớt chuông (ớt ngọt xanh/đỏ/vàng)': 150.0,
  'quất chín': 10.0,
};

/// Representative grams per level `muỗng canh` (`TABLESPOON`), mirrored from
/// `AI/kitchen_measures.py`.
const Map<String, double> _tablespoonGramsByName = {
  'dầu ăn (dầu thực vật)': 13.6,
  'nước mắm': 18.0,
  'dầu hào': 18.0,
  'đường (đường kính)': 12.6,
  'nước tương (xì dầu)': 16.0,
  'tương ớt': 19.5,
  'hạt nêm': 12.0,
  'dầu điều': 13.6,
  'bột năng': 8.0,
  'muối ăn': 18.0,
  'nước lọc (nước dùng nấu)': 15.0,
};

/// Returns a Vietnamese preview explaining how a non-canonical input [unit]
/// will be converted when saved to the backend, or `null` when [unit] is stored
/// as-is (`g`, `kg`, `ml`, `lít`, `cái`, `gói`, `phần`).
String? kitchenUnitPreview({
  required double quantity,
  required MeasurementUnit unit,
  required String ingredientName,
}) {
  final normalizedName = ingredientName.trim().toLowerCase();

  switch (unit) {
    case MeasurementUnit.gram:
    case MeasurementUnit.kilogram:
    case MeasurementUnit.milliliter:
    case MeasurementUnit.liter:
    case MeasurementUnit.piece:
    case MeasurementUnit.pack:
    case MeasurementUnit.other:
      return null;

    case MeasurementUnit.root:
    case MeasurementUnit.fruit:
      final map = unit == MeasurementUnit.fruit
          ? _fruitGramsByName
          : _rootGramsByName;
      final grams = map[normalizedName];
      if (grams != null) {
        return quantity > 0
            ? 'Sẽ quy đổi khi lưu: ${formatQuantity(quantity, unit)} ≈ ${formatQuantity(quantity * grams, MeasurementUnit.gram)}'
            : '1 ${unit.label} ≈ ${formatQuantity(grams, MeasurementUnit.gram)} (tự quy đổi khi lưu)';
      }
      return quantity > 0
          ? 'Khi lưu sẽ chuyển thành ${formatQuantity(quantity, MeasurementUnit.piece)}'
          : 'Đơn vị ${unit.label} sẽ lưu thành cái cho nguyên liệu này';

    case MeasurementUnit.tablespoon:
    case MeasurementUnit.teaspoon:
      final tbspGrams = _tablespoonGramsByName[normalizedName];
      if (tbspGrams != null) {
        final gPerUnit = unit == MeasurementUnit.tablespoon
            ? tbspGrams
            : tbspGrams / 3;
        return quantity > 0
            ? 'Sẽ quy đổi khi lưu: ${formatQuantity(quantity, unit)} ≈ ${formatQuantity(quantity * gPerUnit, MeasurementUnit.gram)}'
            : '1 ${unit.label} ≈ ${formatQuantity(gPerUnit, MeasurementUnit.gram)} (tự quy đổi khi lưu)';
      }
      final mlPerUnit = unit == MeasurementUnit.tablespoon ? 15.0 : 5.0;
      return quantity > 0
          ? 'Sẽ quy đổi khi lưu: ${formatQuantity(quantity, unit)} ≈ ${formatQuantity(quantity * mlPerUnit, MeasurementUnit.milliliter)}'
          : '1 ${unit.label} ≈ ${formatQuantity(mlPerUnit, MeasurementUnit.milliliter)} (tự quy đổi khi lưu)';

    case MeasurementUnit.bunch:
    case MeasurementUnit.box:
    case MeasurementUnit.bottle:
    case MeasurementUnit.can:
    case MeasurementUnit.slice:
      return quantity > 0
          ? 'Khi lưu sẽ chuyển thành ${formatQuantity(quantity, MeasurementUnit.other)}'
          : 'Đơn vị ${unit.label} sẽ lưu thành phần trong kho';
  }
}
