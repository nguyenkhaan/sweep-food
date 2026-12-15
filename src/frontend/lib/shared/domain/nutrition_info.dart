/// Estimated macros for a dish / serving / per-100g reference (spec 6.3.4).
class NutritionInfo {
  const NutritionInfo({
    required this.energyKcal,
    required this.proteinG,
    required this.carbG,
    required this.lipidG,
    this.isAvailable = true,
    this.isCatalogEstimate = false,
    this.hasEnergy = true,
  });

  const NutritionInfo.zero()
    : energyKcal = 0,
      proteinG = 0,
      carbG = 0,
      lipidG = 0,
      isAvailable = true, hasEnergy = true, isCatalogEstimate = false;

  const NutritionInfo.energyOnly(this.energyKcal)
    : proteinG = 0, carbG = 0, lipidG = 0,
      isAvailable = false, hasEnergy = true, isCatalogEstimate = false;

  const NutritionInfo.unavailable()
    : energyKcal = 0,
      proteinG = 0,
      carbG = 0,
      lipidG = 0,
      isAvailable = false, hasEnergy = false, isCatalogEstimate = false;

  final double energyKcal;
  final double proteinG;
  final double carbG;
  final double lipidG;
  final bool isAvailable;
  final bool hasEnergy;
  final bool isCatalogEstimate;

  NutritionInfo scale(double factor) => NutritionInfo(
    energyKcal: energyKcal * factor,
    proteinG: proteinG * factor,
    carbG: carbG * factor,
    lipidG: lipidG * factor,
    isAvailable: isAvailable,
    hasEnergy: hasEnergy,
    isCatalogEstimate: isCatalogEstimate,
  );

  NutritionInfo operator +(NutritionInfo other) => NutritionInfo(
    energyKcal: energyKcal + other.energyKcal,
    proteinG: proteinG + other.proteinG,
    carbG: carbG + other.carbG,
    lipidG: lipidG + other.lipidG,
    isAvailable: isAvailable && other.isAvailable,
    hasEnergy: hasEnergy && other.hasEnergy,
    isCatalogEstimate: isCatalogEstimate || other.isCatalogEstimate,
  );

  /// Per-serving from a whole-dish total.
  NutritionInfo perServing(int servings) =>
      servings <= 0 ? this : scale(1 / servings);
}
