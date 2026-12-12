import 'package:integration_test/integration_test.dart';

import '../test/widget/cooking/cooking_correction_sheet_test.dart' as correction;
import '../test/widget/cooking/meal_target_sheet_test.dart' as meal_target;
import '../test/widget/cooking/post_cook_confirm_sheet_test.dart' as post_cook;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  correction.main();
  meal_target.registerMealTargetTests(simulateNarrowScreen: false);
  post_cook.registerPostCookTests(simulateScreen: false);
}
