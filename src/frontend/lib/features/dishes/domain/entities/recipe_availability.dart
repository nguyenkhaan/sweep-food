import 'package:sweepfood/core/utils/formatters/ingredient_name.dart';

enum AvailabilityState { sufficient, shortage, unknown }

class RecipeAvailabilityItem {
  const RecipeAvailabilityItem({
    required this.id,
    required this.name,
    required this.requiredQuantity,
    required this.unit,
    required this.availableQuantity,
    required this.missingQuantity,
    required this.state,
    required this.isOptional,
  });

  factory RecipeAvailabilityItem.fromJson(Map<String, dynamic> json) {
    final knownUnit = const {'GRAM', 'KG', 'ML', 'LITER', 'PIECE', 'PACK', 'g', 'kg', 'ml', 'l', 'cai', 'qua', 'bo', 'hop', 'goi', 'chai', 'lon', 'lat', 'thia'}
        .contains(json['unit']);
    final hasQuantities = json['required_quantity'] is num &&
        json['available_quantity'] is num &&
        json['missing_quantity'] is num;
    final state = !knownUnit || !hasQuantities
        ? AvailabilityState.unknown
        : switch (json['state']) {
            'sufficient' => AvailabilityState.sufficient,
            'shortage' => AvailabilityState.shortage,
            _ => AvailabilityState.unknown,
          };
    return RecipeAvailabilityItem(
      id: json['recipe_ingredient_id'] as String,
      name: json['ingredient_name'] as String,
      requiredQuantity: (json['required_quantity'] as num?)?.toDouble(),
      unit: json['unit'] as String,
      availableQuantity: (json['available_quantity'] as num?)?.toDouble(),
      missingQuantity: (json['missing_quantity'] as num?)?.toDouble(),
      state: state,
      isOptional: json['is_optional'] as bool,
    );
  }

  final String id;
  final String name;
  final double? requiredQuantity;
  final String unit;
  final double? availableQuantity;
  final double? missingQuantity;
  final AvailabilityState state;
  final bool isOptional;

  bool get isChecklistMain => !isOptional && !isAromaticHerb(name);
}

class RecipeAvailabilityAllocation {
  const RecipeAvailabilityAllocation({
    required this.recipeIngredientId,
    required this.batchId,
    required this.quantity,
    required this.unit,
    this.masterIngredientId,
  });

  factory RecipeAvailabilityAllocation.fromJson(Map<String, dynamic> json) =>
      RecipeAvailabilityAllocation(
        recipeIngredientId: json['recipe_ingredient_id'] as String,
        batchId: json['batch_id'] as String,
        quantity: (json['quantity'] as num).toDouble(),
        unit: json['unit'] as String,
        masterIngredientId: json['master_ingredient_id'] as String?,
      );

  final String recipeIngredientId;
  final String batchId;
  final double quantity;
  final String unit;
  final String? masterIngredientId;
}

class RecipeAvailability {
  const RecipeAvailability({
    required this.recipeId,
    required this.servings,
    required this.items,
    this.proposedDeductions = const [],
    this.hasAllocationEvidence = true,
  });

  factory RecipeAvailability.fromJson(Map<String, dynamic> json) => RecipeAvailability(
    recipeId: json['recipe_id'] as String,
    servings: (json['servings'] as num).toDouble(),
    hasAllocationEvidence: json['proposed_deductions'] is List,
    items: (json['items'] as List<dynamic>)
        .map((item) => RecipeAvailabilityItem.fromJson(item as Map<String, dynamic>))
        .toList(),
    proposedDeductions: (json['proposed_deductions'] as List<dynamic>?)
        ?.map((item) => RecipeAvailabilityAllocation.fromJson(item as Map<String, dynamic>))
        .toList() ?? const [],
  );

  final String recipeId;
  final double servings;
  final List<RecipeAvailabilityItem> items;
  final List<RecipeAvailabilityAllocation> proposedDeductions;
  final bool hasAllocationEvidence;

  /// Same counted lines as the recipe checklist, at this response's servings.
  /// A missing measurement is not a measured shortage.
  int? get mainReadyPercent {
    var total = 0, ready = 0;
    for (final item in items) {
      if (!item.isChecklistMain) continue;
      if (item.state == AvailabilityState.unknown ||
          item.requiredQuantity?.isFinite != true ||
          item.availableQuantity?.isFinite != true ||
          item.missingQuantity?.isFinite != true) {
        return null;
      }
      total++;
      if (item.state == AvailabilityState.sufficient) ready++;
    }
    return total == 0 ? null : (100 * ready / total).round();
  }
}
