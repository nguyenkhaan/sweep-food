// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppL10nEn extends AppL10n {
  AppL10nEn([String locale = 'en']) : super(locale);

  @override
  String get mealWeekdaySettings => 'Choose meals by weekday';

  @override
  String get mealScheduleOff => 'Skipped in your meal schedule';

  @override
  String get mealProjectedEnough =>
      'Enough required ingredients after reserving other meals';

  @override
  String mealProjectedMissing(int count) {
    return 'Buy $count more ingredients';
  }

  @override
  String get fridgeCaptureTitle => 'Scan your fridge';

  @override
  String get fridgeCaptureSubtitle =>
      'Photograph one shelf or choose a photo. Review each item before adding it.';

  @override
  String get fridgeCaptureMode => 'Fridge';

  @override
  String get fridgeCaptureGuide =>
      'Frame one shelf at eye level so each ingredient is clearly visible.';

  @override
  String get fridgeCaptureBusy => 'Identifying ingredients…';

  @override
  String get fridgeCaptureFailed => 'Couldn’t analyze this photo';

  @override
  String get fridgeServiceUnavailable => 'Recognition is unavailable';

  @override
  String get fridgeServiceHint =>
      'We couldn’t reach the recognition service. Try again later or add items manually.';

  @override
  String get fridgeNothingAdded =>
      'Nothing from this photo has been added to your pantry.';

  @override
  String get fridgeAiUnsure => 'Check identification';

  @override
  String get fridgeOpaque =>
      'Food inside closed containers isn’t visible. Add it manually.';

  @override
  String get fridgeCropTitle => 'Crop photo';

  @override
  String get fridgeCropHelp => 'Drag to move and pinch to zoom.';

  @override
  String get fridgeCropSave => 'Use photo';

  @override
  String get fridgeCropRemove => 'Remove photo';

  @override
  String get fridgeCropError =>
      'Could not open the photo. Try taking it again.';

  @override
  String get fridgeCropHint =>
      'Tap an item photo to adjust its crop before saving.';

  @override
  String get fridgeCropReset => 'Reset crop';

  @override
  String get fridgeCropZoom => 'Zoom';

  @override
  String get fridgeReviewIntro =>
      'Select what you want to keep. Tap the pencil to correct an ingredient or its quantity.';

  @override
  String get fridgeCaptureRetryHint =>
      'Check your connection and try again, or enter items manually. Nothing has been added.';

  @override
  String get availabilityRequired => 'Required';

  @override
  String get availabilityPantry => 'In pantry';

  @override
  String get availabilityMissing => 'Missing';

  @override
  String get availabilityUnknown => 'Unknown';

  @override
  String get dishVegetarianConflict =>
      'This dish is not suitable for a vegetarian diet';

  @override
  String get availabilitySufficient => 'Sufficient';

  @override
  String get availabilityShortage => 'Shortage';

  @override
  String get availabilityDemo => 'Demo data — not your real pantry';

  @override
  String dishReadyCount(int ready, int total) {
    return '$ready/$total main ingredients ready';
  }

  @override
  String dishStockOnHand(String amount) {
    return '$amount on hand';
  }

  @override
  String get dishStockAbsent => 'Not in pantry';

  @override
  String dishSeasoningCount(int count) {
    return 'Seasonings & herbs ($count)';
  }

  @override
  String get appName => 'SweepFood';

  @override
  String get navHome => 'Home';

  @override
  String get navPantry => 'Pantry';

  @override
  String get navSuggestions => 'Suggestions';

  @override
  String get navShopping => 'Shopping';

  @override
  String get navProfile => 'Profile';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonRecommended => 'Suggested';

  @override
  String get commonAllow => 'Allow';

  @override
  String get commonNotNow => 'Not now';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonDone => 'Done';

  @override
  String get commonClose => 'Close';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonSkip => 'Skip';

  @override
  String get tierEatSoon => 'Room temperature';

  @override
  String get tierEatSoonShort => 'Room temperature';

  @override
  String leftoverLimit(String count) {
    return 'Cooked $count servings. Save only what remains.';
  }

  @override
  String get cookedOnly => 'Cooked';

  @override
  String get tierFridge => 'Fridge';

  @override
  String get tierFreezer => 'Freezer';

  @override
  String get tierPantryShelf => 'Pantry shelf';

  @override
  String get pantrySortPriority => 'Near expiry';

  @override
  String get pantrySortName => 'Name A–Z';

  @override
  String get pantrySortRecent => 'Recently added';

  @override
  String get pantrySourceLabelScan => 'Label scan';

  @override
  String get pantrySourceReceiptScan => 'Receipt scan';

  @override
  String get pantrySourceVoice => 'Voice entry';

  @override
  String get pantrySourceManual => 'Manual entry';

  @override
  String get pantrySourceCooked => 'Cooked food';

  @override
  String get cookModeExact => 'Use exact amounts';

  @override
  String get cookModeExactDesc => 'Deduct stock per the recipe';

  @override
  String get cookModeHalf => 'Use half';

  @override
  String get cookModeHalfDesc => 'Deduct 50% of the planned amount';

  @override
  String get cookModeAll => 'Use everything on hand';

  @override
  String get cookModeAllDesc => 'Bring these ingredients to 0';

  @override
  String get cookModeCustom => 'Adjust manually';

  @override
  String get cookModeCustomDesc => 'Tune each ingredient';

  @override
  String get mealSlotBreakfast => 'Breakfast';

  @override
  String get mealSlotLunch => 'Lunch';

  @override
  String get mealSlotDinner => 'Dinner';

  @override
  String get mealSlotSnack => 'Snack';

  @override
  String get mealTypeBreakfast => 'Breakfast';

  @override
  String get mealTypeLunch => 'Lunch';

  @override
  String get mealTypeDinner => 'Dinner';

  @override
  String get reportPeriodWeek => 'This week';

  @override
  String get reportPeriodMonth => 'This month';

  @override
  String get dietBalanced => 'Balanced';

  @override
  String get dietBalancedDesc => 'All food groups, nothing skewed';

  @override
  String get dietHighProtein => 'High protein';

  @override
  String get dietHighProteinDesc => 'Favour meat, fish, eggs, beans';

  @override
  String get dietLowCalorie => 'Low calorie';

  @override
  String get dietLowCalorieDesc => 'Favour dishes under 400 kcal / serving';

  @override
  String get dietMoreVeg => 'More vegetables';

  @override
  String get dietMoreVegDesc => 'Favour dishes rich in vegetables and fibre';

  @override
  String get macroEnergy => 'Energy';

  @override
  String get macroProtein => 'Protein';

  @override
  String get macroCarb => 'Carbs';

  @override
  String get macroFat => 'Fat';

  @override
  String macroKcal(int kcal) {
    return '$kcal kcal';
  }

  @override
  String macroGrams(int grams) {
    return '${grams}g';
  }

  @override
  String get scoreBadgeLabel => 'MATCH';

  @override
  String get confidenceNeedsReview => 'Check this';

  @override
  String get wastePillPeriodThisMonth => 'this month';

  @override
  String wastePillCount(int count) {
    return '$count ingredients';
  }

  @override
  String wastePillUsedBeforeExpiry(String period) {
    return '\nused before expiry $period';
  }

  @override
  String wastePillUsedBeforeExpiryWithKg(String period, String kg) {
    return '\nused before expiry $period · ≈ $kg kg waste avoided';
  }

  @override
  String get expiryNone => 'No expiry';

  @override
  String expiryOverdueDays(int days) {
    return '$days days overdue';
  }

  @override
  String get expiryToday => 'Today';

  @override
  String expiryInDays(int days) {
    return '$days days left';
  }

  @override
  String expiryInMonths(int months) {
    return '$months months left';
  }

  @override
  String expiryInYears(int years) {
    return '$years years left';
  }

  @override
  String get failNetwork => 'No network connection. Check it and try again.';

  @override
  String get failTimeout =>
      'The server took too long to respond. Please try again.';

  @override
  String get failUnauthorized =>
      'Your session has expired. Please sign in again.';

  @override
  String get failForbidden => 'You don\'t have permission for this action.';

  @override
  String get failQuota =>
      'You\'ve used up this feature\'s quota for the month.';

  @override
  String get failParse => 'The response was not in the expected format.';

  @override
  String get failUnknown => 'Something unexpected went wrong.';

  @override
  String get failUnsupportedIngredient =>
      'This food isn\'t supported by the app yet';

  @override
  String get ingredientUnsupportedRetry =>
      'This food isn\'t supported yet, try again later';

  @override
  String get scanRemoveUnsupportedHint =>
      'Remove the unsupported foods to continue';

  @override
  String get permCameraTitle => 'Allow camera access';

  @override
  String get permMicTitle => 'Allow microphone access';

  @override
  String get permCameraDesc =>
      'SweepFood needs the camera to scan labels and receipts. Photos are only used to extract ingredient info, and are not kept unless you confirm.';

  @override
  String get permMicDesc =>
      'SweepFood needs the microphone to recognise your voice when you read out an ingredient list. Audio is only processed to extract the info.';

  @override
  String get permCameraSettingsHint =>
      'Enable the Camera permission in Settings to scan.';

  @override
  String get permMicSettingsHint =>
      'Enable the Microphone permission in Settings to speak.';

  @override
  String get permCameraRetryHint =>
      'Camera permission not granted — try again and choose \"Allow\".';

  @override
  String get permMicRetryHint =>
      'Microphone permission not granted — try again and choose \"Allow\".';

  @override
  String get permOpenSettings => 'Open Settings';

  @override
  String get permFinePrint => 'You can change this in Settings at any time.';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get commonBuyShort => '+ Buy';

  @override
  String get cookUpdateFailed => 'Couldn\'t update the pantry. Try again.';

  @override
  String cookConfirmTitle(String name) {
    return 'Did you cook “$name”?';
  }

  @override
  String get cookConfirmSubtitle =>
      'These are the recipe amounts. Choose how much you actually used.';

  @override
  String cookExactWithServings(num servings) {
    final intl.NumberFormat servingsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String servingsString = servingsNumberFormat.format(servings);

    return 'Deduct per the recipe ($servingsString servings)';
  }

  @override
  String get customUsageTitle => 'Adjust amounts used';

  @override
  String get cookPartialStockNotice =>
      'The pantry does not cover the recipe. Select what you actually used; ingredients outside your pantry will not be deducted.';

  @override
  String get cookNoTrackedStock =>
      'No matching pantry batches. Confirming records the cooked dish without deducting stock.';

  @override
  String get cookPreviewUnavailable =>
      'Couldn\'t load ingredients to update your pantry. Please try again.';

  @override
  String get leftoverTitle => 'Leftovers?';

  @override
  String get leftoverSubtitle =>
      'Save cooked food in the fridge and choose a use-by date.';

  @override
  String get leftoverServingsLabel => 'Servings left';

  @override
  String servingsCount(int count) {
    return '$count servings';
  }

  @override
  String get leftoverReminderLabel => 'Use by';

  @override
  String leftoverReminderInDays(int days) {
    return 'In $days days';
  }

  @override
  String get leftoverSafetyNote =>
      'Cooked food is best within 1–2 days. Check the smell and look before eating.';

  @override
  String get leftoverSaveCta => 'Save leftovers';

  @override
  String get leftoverSaved => 'Leftovers saved to the pantry';

  @override
  String get leftoverSaveFailed => 'Couldn\'t save. Try again.';

  @override
  String get cookResultTitle => 'Pantry updated';

  @override
  String get cookResultSaveLeftovers => 'Save leftovers';

  @override
  String get cookResultViewPantry => 'View pantry';

  @override
  String cookResultWasteKgSuffix(String kg) {
    return ' · $kg of food used in time';
  }

  @override
  String get cookResultUsedNearExpiryPrefix => 'You just used ';

  @override
  String cookResultUsedNearExpiryCount(int count) {
    return '$count near-expiry ingredients';
  }

  @override
  String get cookResultChangesHeader => 'PANTRY CHANGES';

  @override
  String cookResultLowStock(String names) {
    return '$names running low';
  }

  @override
  String get commonNotChosen => 'Not set';

  @override
  String daysCount(int days) {
    return '$days days';
  }

  @override
  String daysApprox(int days) {
    return '~$days days';
  }

  @override
  String get tierAll => 'All';

  @override
  String get pantryTitle => 'Pantry';

  @override
  String pantrySortPrefix(String label) {
    return 'Sort: $label';
  }

  @override
  String get pantryAddIngredient => 'Add ingredient';

  @override
  String get pantrySearchHint => 'Search the pantry…';

  @override
  String get pantryNoResults => 'No results';

  @override
  String get pantryNoResultsBody => 'Try a different filter or keyword.';

  @override
  String get pantryEmptyTitle => 'Your pantry is empty';

  @override
  String get pantryEmptyBody =>
      'Add your first ingredient to get dish suggestions.';

  @override
  String get pantrySectionNear => 'Use soon';

  @override
  String get pantrySectionAll => 'All';

  @override
  String get pantrySectionRest => 'In date';

  @override
  String pantryConsumedAll(String name) {
    return 'Used up $name';
  }

  @override
  String get pantryUpdateFailed => 'Couldn\'t update. Try again.';

  @override
  String get pantryDeleteTitle => 'Delete ingredient?';

  @override
  String pantryDeleteBody(String name) {
    return '“$name” will be removed from the pantry.';
  }

  @override
  String pantryDeleted(String name) {
    return 'Deleted $name';
  }

  @override
  String get pantryDeleteFailed => 'Couldn\'t delete. Try again.';

  @override
  String get pantryNotFoundTitle => 'Ingredient not found';

  @override
  String get pantryNotFoundBody =>
      'It may have been used up or removed from the pantry.';

  @override
  String get pantryDeleteMenu => 'Remove from pantry';

  @override
  String get pantryStatQuantity => 'Quantity';

  @override
  String get pantryStatExpiry => 'Expiry';

  @override
  String get pantryStatPrice => 'Price';

  @override
  String get pantryStatStorage => 'Storage';

  @override
  String get pantryFindDishes => 'Find dishes to cook with this';

  @override
  String get pantryDetailLocation => 'Storage location';

  @override
  String get pantryDetailAdded => 'Added on';

  @override
  String get pantryDetailPacked => 'Packed / bought on';

  @override
  String get pantryDetailSource => 'Entry source';

  @override
  String get pantryDetailShelfRef => 'Reference shelf life';

  @override
  String get pantryDetailCardTitle => 'Details';

  @override
  String get pantryAdjust => 'Adjust';

  @override
  String get pantryConsumeAll => 'Used it all';

  @override
  String pantryItemUpdated(String name) {
    return 'Updated $name';
  }

  @override
  String pantryItemAdded(String name) {
    return 'Added $name to the pantry';
  }

  @override
  String get pantrySaveFailed => 'Couldn\'t save. Check the details.';

  @override
  String get pantryEditTitle => 'Edit ingredient';

  @override
  String get pantryAddTitle => 'Add ingredient';

  @override
  String get pantryFieldName => 'Ingredient name';

  @override
  String get pantryFieldNameHint => 'e.g. Cherry tomatoes';

  @override
  String get pantryFieldCategory => 'Food group';

  @override
  String get pantryFieldCategoryHint => 'e.g. Vegetables';

  @override
  String get pantryFieldCategoryAuto =>
      'Filled in automatically once the food is recognized';

  @override
  String get pantryFieldStorage => 'Where it\'s stored';

  @override
  String get pantryFieldExpiry => 'Use-by date';

  @override
  String get pantryFieldPrice => 'Price (optional)';

  @override
  String get pantrySaveChanges => 'Save changes';

  @override
  String get pantryAddToPantry => 'Add to pantry';

  @override
  String adjustQtyTitle(String name) {
    return 'Update quantity — $name';
  }

  @override
  String adjustQtySubtitle(String qty, String tier) {
    return 'On hand: $qty · $tier';
  }

  @override
  String get adjustQtyPartial => 'Use some';

  @override
  String get adjustQtyAll => 'Use all';

  @override
  String get adjustQtyRemaining => 'Left after use';

  @override
  String get onbDietTitle => 'How do you want to eat?';

  @override
  String get onbDietSubtitle =>
      'Used to rank dish suggestions. You can change it any time in Settings.';

  @override
  String get onbLater => 'Later';

  @override
  String get onbMethodScan => 'Scan';

  @override
  String get onbMethodVoice => 'Speak';

  @override
  String get onbMethodManual => 'Type';

  @override
  String get onbPantryTitle => 'Add ingredients in seconds';

  @override
  String get onbPantryBody =>
      'Scan a label or receipt to prefill the name, weight and expiry. Hands full? Read it out. No packaging? Type it in fast.';

  @override
  String get onbPantryCta => 'Add your first ingredient';

  @override
  String get suggestionsTitle => 'Suggestions for you';

  @override
  String get suggestionsEmptyTitle => 'Not enough ingredients to suggest';

  @override
  String get suggestionsEmptyBody =>
      'Add a few ingredients to your pantry to get 3–5 dish suggestions.';

  @override
  String suggestionsCaption(int count) {
    return '$count best dishes for your current pantry · near-expiry first';
  }

  @override
  String suggestionsFilteredCaption(int visible, int total, String filter) {
    String _temp0 = intl.Intl.selectLogic(filter, {
      'readyToCook': 'ready to cook',
      'nearExpiry': 'use near-expiry ingredients',
      'quick': 'take 20 minutes or less',
      'other': 'match',
    });
    return '$visible/$total $_temp0';
  }

  @override
  String get suggestionsWhyScore => 'Why this score?';

  @override
  String chipUseNearExpiry(int count) {
    return 'Uses $count near-expiry';
  }

  @override
  String chipAvailable(int percent) {
    return '$percent% on hand';
  }

  @override
  String chipToBuy(int count) {
    return 'Estimated missing: $count';
  }

  @override
  String get chipNoBuy => 'Nothing to buy';

  @override
  String scoreSheetTitle(String name, int score) {
    return 'Why does “$name” score $score?';
  }

  @override
  String get scoreFormula => 'Score = 0.4·E + 0.3·A + 0.2·P + 0.1·U';

  @override
  String get scoreCompE => 'Uses near-expiry stock';

  @override
  String get scoreCompA => 'Share of ingredients on hand';

  @override
  String get scoreCompP => 'Fits servings & preferences';

  @override
  String get scoreCompU => 'Little extra shopping';

  @override
  String get scoreReasonENone => 'Uses no near-expiry ingredients';

  @override
  String scoreReasonE(int count, String list) {
    return 'Uses $count near-expiry ingredients: $list';
  }

  @override
  String scoreReasonA(int percent) {
    return '$percent% of ingredients already in the pantry';
  }

  @override
  String scoreReasonP(int servings, int kcal, int minutes) {
    return '$servings servings · $kcal kcal · $minutes min';
  }

  @override
  String get scoreReasonUNone => 'No extra ingredients to buy';

  @override
  String scoreReasonU(int count) {
    return 'Only $count more ingredients to buy';
  }

  @override
  String get dishDetailTitle => 'Dish details';

  @override
  String dishIngredientsWithServings(int servings) {
    return 'Ingredients · $servings servings';
  }

  @override
  String get dishSeasonings => 'Seasonings';

  @override
  String get dishHowTo => 'Method';

  @override
  String get dishServingsLabel => 'Servings';

  @override
  String get dishCookedThis => 'I cooked this';

  @override
  String get cartCovered => 'Your cart already covers this serving size.';

  @override
  String get cartPartial =>
      'Some ingredients are in your cart. Only the difference will be added.';

  @override
  String get cartSaving => 'Adding to cart…';

  @override
  String get cartOpen => 'View cart';

  @override
  String get cartChecking => 'Checking cart…';

  @override
  String get cartCheckFailed =>
      'Couldn\'t confirm your cart. Retrying won\'t add duplicates.';

  @override
  String cartTopUp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Top up $count items',
      one: 'Top up 1 item',
    );
    return '$_temp0';
  }

  @override
  String dishAddMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count missing items to cart',
      one: 'Add 1 missing item to cart',
    );
    return '$_temp0';
  }

  @override
  String get checklistNearExpiry => 'near expiry';

  @override
  String get checklistToBuy => 'to buy';

  @override
  String get macroEstimateNote =>
      'Estimated per serving · source: National Institute of Nutrition';

  @override
  String get macroCatalogEstimateNote =>
      'Estimated per serving from the recipe. Actual energy depends on the quantities used.';

  @override
  String get macroMissingBreakdown =>
      'Energy is available, but there is not enough data for a protein, carbohydrate and fat breakdown.';

  @override
  String get macroUnavailable =>
      'There is not enough data to estimate energy for this dish.';

  @override
  String ingredientCount(int count) {
    return '$count ingredients';
  }

  @override
  String get seeAll => 'See all';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingNoon => 'Good afternoon';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get homeWhatToEat => 'What\'s for dinner?';

  @override
  String get homePantryTitle => 'In your pantry';

  @override
  String get homeMealCooked => 'Cooked';

  @override
  String homeMealStockPercent(int percent) {
    return '$percent% of main ingredients ready';
  }

  @override
  String get suggestionNoRescue =>
      'No near-expiry batches are used for this dish.';

  @override
  String get homeEmptyTitle => 'Your pantry is empty';

  @override
  String get homeEmptyBody =>
      'Add a few ingredients to get dish suggestions and expiry reminders.';

  @override
  String get homeAddFirst => 'Add your first ingredient';

  @override
  String get homeTileSuggestDish => 'Dish ideas';

  @override
  String homeSuggestionCount(int count) {
    return '$count matching dishes';
  }

  @override
  String get homeSuggestFallback => 'Dishes for your pantry';

  @override
  String get homeQuickAdd => 'Quick add';

  @override
  String get homeQuickAddSub => 'Label · Receipt · Voice';

  @override
  String get homeUseSoon => 'Use soon';

  @override
  String get homeNoNearExpiry =>
      'Nothing near expiry. Your pantry is looking fresh!';

  @override
  String get homeSuggestionsLoadFail =>
      'Couldn\'t load suggestions. Pull down to refresh.';

  @override
  String get wdMon => 'Mon';

  @override
  String get wdTue => 'Tue';

  @override
  String get wdWed => 'Wed';

  @override
  String get wdThu => 'Thu';

  @override
  String get wdFri => 'Fri';

  @override
  String get wdSat => 'Sat';

  @override
  String get wdSun => 'Sun';

  @override
  String get mealPlanTitle => 'Weekly plan';

  @override
  String get mealPlanGenerateShopping => 'Create shopping list';

  @override
  String get mealPlanProposalButton => 'Suggest a weekly plan';

  @override
  String get mealPlanProposalTitle => 'Suggested meal plan';

  @override
  String get mealPlanProposalReview =>
      'Review before confirming. Existing meals will not be replaced.';

  @override
  String get mealPlanProposalInfeasible =>
      'No plan satisfies the requirements. Some allergy or health requirements may lack sufficient data to verify.';

  @override
  String get mealPlanCatalogBlocked =>
      'Cannot add this dish because the recipe data is incomplete or unverified.';

  @override
  String get mealPlanProfileBlocked =>
      'Cannot add this dish under your current dietary restrictions.';

  @override
  String get mealPlanProposalUnknown =>
      'A proposal could not be generated. Please try again.';

  @override
  String get mealPlanProposalWarnings =>
      'Some information is unavailable. Review carefully before confirming.';

  @override
  String get mealPlanProposalConfirm => 'Confirm meal plan';

  @override
  String get mealPlanPickDish => 'Pick a dish';

  @override
  String get mealPlanPickDishSub =>
      'Choose a pantry suggestion or browse the recipe library.';

  @override
  String get dishLibrary => 'Recipe library';

  @override
  String get dishLibrarySuggestions => 'AI suggestions';

  @override
  String get dishLibrarySearch => 'Search by dish name';

  @override
  String get dishLibraryMain => 'Main dishes';

  @override
  String get dishLibrarySoup => 'Soups';

  @override
  String get dishLibraryStarter => 'Starters / Salads';

  @override
  String get dishLibrarySnack => 'Snacks';

  @override
  String get dishLibraryEmpty => 'No dishes match your selection.';

  @override
  String get dishLibraryClear => 'Clear filters and search';

  @override
  String dishLibraryPage(int page, int pages) {
    return 'Page $page/$pages';
  }

  @override
  String get mealSlotChosen => 'Chosen dish';

  @override
  String get mealSlotAdd => '+ Add';

  @override
  String get reportsTitle => 'Waste reduction';

  @override
  String get reportsEmptyTitle => 'No data yet';

  @override
  String get reportsEmptyBody =>
      'Cook a few dishes with near-expiry ingredients to see how much you save.';

  @override
  String get reportsWeeklyCard => 'Ingredients saved by week';

  @override
  String get reportsByCategoryCard => 'By food group';

  @override
  String reportsHeroPeriod(String period) {
    return '$period · ingredients used before expiry';
  }

  @override
  String reportsHeroDetail(String kg, int dishes) {
    return '≈ $kg of food kept from waste · $dishes dishes cooked';
  }

  @override
  String get prefsTitle => 'Preferences';

  @override
  String get prefsGroupMeal => 'Meals';

  @override
  String get prefsDietary => 'Dietary preference';

  @override
  String get prefsUnit => 'Default unit';

  @override
  String get prefsCurrency => 'Display currency';

  @override
  String get prefsCurrencyValue => 'VND (đ)';

  @override
  String get prefsGroupAppearance => 'Appearance';

  @override
  String get prefsLanguage => 'Language';

  @override
  String get langVi => 'Tiếng Việt';

  @override
  String get langEn => 'English';

  @override
  String get prefsTheme => 'Theme';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get catVegetables => 'Vegetables';

  @override
  String get catMeatSeafood => 'Meat & seafood';

  @override
  String get catSpices => 'Spices';

  @override
  String get catDairyEgg => 'Dairy & eggs';

  @override
  String get catDryGoods => 'Dry goods';

  @override
  String get catOther => 'Other';

  @override
  String scanSaveError(String error) {
    return 'Error saving ingredient: $error';
  }

  @override
  String scanAddedToPantry(String name) {
    return 'Added $name to the pantry!';
  }

  @override
  String scanAddedCountToPantry(int count) {
    return 'Added $count ingredients to the pantry!';
  }

  @override
  String get scanNoName => 'Name unclear';

  @override
  String get scanNeedsCheckShort => 'Check';

  @override
  String get scanAddRow => 'Add row';

  @override
  String get chooserScanOcr => 'Scan label / receipt';

  @override
  String get chooserScanOcrSub => 'Photograph weight label or shopping receipt';

  @override
  String get chooserScanBarcode => 'Scan barcode';

  @override
  String get chooserScanBarcodeSub => 'Scan barcode on packaged products';

  @override
  String get chooserScanLabel => 'Scan label';

  @override
  String get chooserScanLabelSub =>
      'Photograph the weight label on packaged goods';

  @override
  String get chooserScanReceipt => 'Scan receipt';

  @override
  String get chooserScanReceiptSub =>
      'Photograph a receipt, add many items at once';

  @override
  String get chooserVoice => 'Speak';

  @override
  String get chooserVoiceSub => 'Read out ingredient names and amounts';

  @override
  String get chooserManual => 'Type';

  @override
  String get chooserManualSub => 'Pick from the ingredient catalog';

  @override
  String get camModeLabel => 'Label';

  @override
  String get camModeReceipt => 'Receipt';

  @override
  String get camModeBarcode => 'Barcode';

  @override
  String camScanTitle(String kind) {
    return 'Scan $kind';
  }

  @override
  String get camNoCamera => 'This device has no camera.';

  @override
  String camOpenError(String error) {
    return 'Couldn\'t open the camera: $error';
  }

  @override
  String get camNoFlash => 'The flash isn\'t available on this device.';

  @override
  String camShootError(String error) {
    return 'Couldn\'t take the photo: $error';
  }

  @override
  String camGalleryError(String error) {
    return 'Couldn\'t open the photo library: $error';
  }

  @override
  String get camReading => 'Reading the details…';

  @override
  String get camCaptured => 'Photo captured';

  @override
  String get camOpening => 'Opening the camera…';

  @override
  String get camGuideLabel =>
      'Put the weight label in the frame, hold the phone level';

  @override
  String get camGuideReceipt => 'Fit the whole receipt in the frame';

  @override
  String get camGuideBarcode =>
      'Align barcode within the frame, hold the phone level';

  @override
  String get camPermissionNeeded =>
      'Camera permission is needed to scan directly.';

  @override
  String get camGrantPermission => 'Grant camera permission';

  @override
  String get camUseGallery => 'Use an existing photo';

  @override
  String get reviewLabelTitle => 'Check the details';

  @override
  String reviewFieldsRead(int count) {
    return 'Read $count fields. Check the flagged ones before saving.';
  }

  @override
  String get reviewNetWeight => 'Net weight';

  @override
  String get reviewPackedDate => 'Packed on';

  @override
  String get reviewStorageTier => 'Storage tier';

  @override
  String get reviewCategory => 'Category';

  @override
  String get reviewNameHint => 'Enter the ingredient name';

  @override
  String get reviewUnit => 'Unit';

  @override
  String get reviewPurchasePrice => 'Purchase price (VND)';

  @override
  String get reviewPriceHint => 'e.g. 18000';

  @override
  String get reviewPickCategory => 'Pick a category';

  @override
  String get reviewLabelPhoto => 'Label photo';

  @override
  String get reviewBarcodePhoto => 'Barcode photo';

  @override
  String get reviewRetake => 'Retake';

  @override
  String reviewReceiptTitle(int count) {
    return 'Receipt — $count items';
  }

  @override
  String get reviewReceiptPartialTitle => 'No ingredients were extracted';

  @override
  String get reviewReceiptPartialBody =>
      'AI processed the image but could not build an ingredient list. You can retake a clearer photo or enter the items manually.';

  @override
  String get reviewReceiptRawText => 'Text read by AI';

  @override
  String reviewSelectedOf(int count) {
    return ' / $count items selected';
  }

  @override
  String get reviewDeselectAll => 'Deselect all';

  @override
  String get reviewSelectAll => 'Select all';

  @override
  String reviewAddCount(int count) {
    return 'Add $count items to the pantry';
  }

  @override
  String get reviewPickAtLeastOne => 'Pick at least 1 item';

  @override
  String get reviewEditItem => 'Edit ingredient';

  @override
  String get reviewRemoveItem => 'Remove this item';

  @override
  String get voiceCaptureTitle => 'Speak to add';

  @override
  String get voiceCapturePrompt => 'Read out ingredient names and amounts';

  @override
  String get voiceCaptureExample =>
      'e.g. “200g beef, 1 bunch of spinach, 3 eggs”';

  @override
  String get voiceListening => 'Listening…';

  @override
  String get voiceMicOff =>
      'Couldn\'t start the mic — go ahead and speak, then check';

  @override
  String get voiceStopReview => 'Stop & review';

  @override
  String get voiceReviewTitle => 'Check the result';

  @override
  String get voiceRerecord => 'Record again';

  @override
  String voiceParsedCount(int count) {
    return 'Parsed $count ingredients';
  }

  @override
  String voiceAddCount(int count) {
    return 'Add $count ingredients';
  }

  @override
  String get scanFailLabelTitle => 'Couldn\'t read the label';

  @override
  String get scanFailReceiptTitle => 'Couldn\'t read the receipt';

  @override
  String get scanFailVoiceTitle => 'Didn\'t catch that';

  @override
  String get scanFailVoiceReason1 => 'Too much background noise';

  @override
  String get scanFailVoiceReason2 => 'Spoken too fast or too quietly';

  @override
  String get scanFailVoiceReason3 => 'The mic was covered';

  @override
  String get scanFailImgReason1 => 'Photo is blurry or at an angle';

  @override
  String get scanFailImgReason2 => 'Label is torn or faded';

  @override
  String get scanFailImgReason3 => 'Not enough light';

  @override
  String get scanFailRerecord => 'Record again';

  @override
  String featureComingInMilestone(String milestone) {
    return 'Coming in $milestone';
  }

  @override
  String get authSignIn => 'Sign in';

  @override
  String get authSignUp => 'Sign up';

  @override
  String get authCreateAccount => 'Create account';

  @override
  String get authEmail => 'Email';

  @override
  String get authPassword => 'Password';

  @override
  String get authFullName => 'Full name';

  @override
  String get authFullNameHint => 'Jane Doe';

  @override
  String get authPasswordHint => 'At least 8 characters';

  @override
  String get authForgotQ => 'Forgot password?';

  @override
  String get authForgotTitle => 'Forgot password';

  @override
  String get authInvalidEmail => 'Invalid email';

  @override
  String get authEnterPassword => 'Enter a password';

  @override
  String get authEnterName => 'Enter your full name';

  @override
  String get authPasswordTooShort => 'At least 8 characters';

  @override
  String get authPhone => 'Phone number';

  @override
  String get authInvalidPhone => 'Invalid phone number';

  @override
  String get authOtpTitle => 'Enter verification code';

  @override
  String authOtpSubtitle(String email) {
    return 'We emailed a 6-digit code to $email.';
  }

  @override
  String get authOtpLabel => 'Verification code';

  @override
  String get authOtpInvalid => 'The code is 6 digits';

  @override
  String get authOtpConfirm => 'Confirm';

  @override
  String get authOtpResendCta => 'Resend code';

  @override
  String get authOtpWait =>
      'Use the code you just received or wait a moment before requesting another.';

  @override
  String get authOtpResent => 'Code resent.';

  @override
  String get authOtpMissingArgs => 'Missing details. Go back and try again.';

  @override
  String get welcomeSlide1Title => 'Turn what you have into meals';

  @override
  String get welcomeSlide1Body =>
      'SweepFood tracks expiry and always surfaces what to use first.';

  @override
  String get welcomeSlide2Title => 'Dishes that fit your pantry';

  @override
  String get welcomeSlide2Body =>
      '3–5 dishes at a time, scored by what\'s on hand and what\'s about to expire.';

  @override
  String get welcomeSlide3Title => 'Use it up, waste less';

  @override
  String get welcomeSlide3Body =>
      'See how many ingredients you used before expiry — in kg of waste avoided.';

  @override
  String get welcomeStart => 'Get started';

  @override
  String get welcomeHaveAccount => 'Already have an account? Sign in';

  @override
  String get loginSubtitle => 'Keep managing your pantry';

  @override
  String get loginNoAccount => 'No account yet? ';

  @override
  String get loginFailed => 'Sign-in failed. Please try again.';

  @override
  String get registerSubtitle => 'Start saving food with SweepFood';

  @override
  String get registerHaveAccount => 'Already have an account? ';

  @override
  String get registerVerifyOriginalEmail =>
      'Verify your original email before changing it. Contact support if you no longer have access.';

  @override
  String get registerMissingEmail =>
      'This account has no email. Contact support to verify ownership.';

  @override
  String get registerDuplicate =>
      'This phone number or email is already registered.';

  @override
  String get registerNeedTerms => 'You must agree to the Terms to continue.';

  @override
  String get termsPrefix => 'I agree to the ';

  @override
  String get termsOfUse => 'Terms of Use';

  @override
  String get termsAnd => ' and ';

  @override
  String get termsPrivacy => 'Privacy Policy';

  @override
  String get forgotSubtitle =>
      'Enter your account phone number and we\'ll send a reset code.';

  @override
  String get forgotSendLink => 'Send link';

  @override
  String get forgotSendCode => 'Send code';

  @override
  String get forgotBackToLogin => 'Back to sign in';

  @override
  String get resetPasswordTitle => 'Reset password';

  @override
  String resetPasswordSubtitle(String phone) {
    return 'Enter the code sent to $phone and a new password.';
  }

  @override
  String get resetPasswordNewLabel => 'New password';

  @override
  String get resetPasswordCta => 'Reset password';

  @override
  String get resetPasswordDone => 'Password reset. Please sign in.';

  @override
  String forgotSentTo(String email) {
    return 'Sent to $email';
  }

  @override
  String get forgotCheckInbox =>
      'Check your inbox (including spam). The link is valid for 30 minutes.';

  @override
  String get commonYou => 'You';

  @override
  String get dayToday => 'Today';

  @override
  String get dayYesterday => 'Yesterday';

  @override
  String get willOpenInBrowser => 'Opens in your browser.';

  @override
  String get notifTitle => 'Notifications';

  @override
  String get notifMarkAllRead => 'Mark all read';

  @override
  String get notifEmptyTitle => 'No notifications yet';

  @override
  String get notifEmptyBody =>
      'Expiry reminders and waste-reduction recaps will show up here.';

  @override
  String get nearExpiryNotFound => 'This ingredient isn\'t in your pantry.';

  @override
  String get nearExpiryMarkUsed => 'Mark as used';

  @override
  String get nearExpirySeeSuggestions => 'See suggestions';

  @override
  String get expiryTipVeg =>
      'Leafy greens are best used the same day for freshness and nutrition. Check for wilted or slimy leaves before cooking.';

  @override
  String get expiryTipFruit =>
      'Fruit ripens fast at room temperature. Refrigerate to keep it 2–3 days longer; use it as soon as the skin starts to wrinkle.';

  @override
  String get expiryTipMeat =>
      'Fresh meat in the fridge is best cooked within 1–2 days. If you can\'t get to it, freeze right away.';

  @override
  String get expiryTipFish =>
      'Fish and seafood spoil quickly — cook the same day or freeze. Discard if it smells strongly fishy.';

  @override
  String get expiryTipDairy =>
      'Keep milk and dairy refrigerated below 4°C. Use before the date and check the smell before drinking.';

  @override
  String get expiryTipEgg =>
      'Refrigerated eggs keep for a few weeks. Float test: an egg that floats is old.';

  @override
  String get expiryTipDefault =>
      'Use this ingredient soon. Always check colour, smell and texture before cooking.';

  @override
  String get settingsGroupAccount => 'Account';

  @override
  String get settingsProfilePassword => 'Profile & password';

  @override
  String get settingsPlan => 'Plan';

  @override
  String get settingsPremiumSoon => 'Premium coming soon';

  @override
  String get settingsGroupMealPlanning => 'Meal planning';

  @override
  String get settingsWasteReport => 'Waste-reduction report';

  @override
  String get settingsGroupApp => 'App';

  @override
  String get settingsGroupOther => 'Other';

  @override
  String get settingsAboutData => 'About & data sources';

  @override
  String get settingsSignOut => 'Sign out';

  @override
  String get signOutConfirmTitle => 'Sign out?';

  @override
  String get signOutConfirmBody =>
      'You\'ll need to sign in again to use SweepFood.';

  @override
  String get planFullFree => 'Full version · free';

  @override
  String get planPremiumDeveloping =>
      'Premium (sync, advanced reports…) in development';

  @override
  String get planInterested => 'Interested';

  @override
  String get aboutTitle => 'About & data';

  @override
  String get aboutVersion => 'Version 1.0.0 (MVP)';

  @override
  String get aboutDataSources => 'Data sources';

  @override
  String get aboutNutritionData => 'Food nutrition values';

  @override
  String get aboutNutritionSource => 'National Institute of Nutrition';

  @override
  String get aboutShelfLifeData => 'Reference shelf life';

  @override
  String get aboutDisclaimer =>
      'Nutrition and shelf-life info are estimates only, and do not replace advice from a nutritionist or medical professional. Always check colour, smell and texture before use.';

  @override
  String get aboutRateApp => 'Rate the app';

  @override
  String get aboutThanks => 'Thank you!';

  @override
  String get notifSettingsTypesHeader => 'NOTIFICATION TYPES';

  @override
  String get notifTypeNearExpiry => 'Near-expiry alerts';

  @override
  String get notifTypeNearExpirySub => 'When an ingredient is about to expire';

  @override
  String get notifTypeDailySuggestions => 'Daily dish suggestions';

  @override
  String get notifTypeWeeklyReport => 'Weekly report';

  @override
  String get notifTypePostCook => 'Post-cook reminder';

  @override
  String get notifTypePromos => 'Promos & tips';

  @override
  String get notifSettingsTiming => 'Timing';

  @override
  String get notifRemindAt => 'Near-expiry reminder at';

  @override
  String get notifDnd => 'Do not disturb';

  @override
  String get notifDndStart => 'Do-not-disturb start';

  @override
  String get notifDndEnd => 'Do-not-disturb end';

  @override
  String get profileGroupInfo => 'Info';

  @override
  String get profileEditSoon =>
      'Editing your profile is coming in a later version.';

  @override
  String get profileGroupSecurity => 'Security';

  @override
  String get profileChangePassword => 'Change password';

  @override
  String get profileChangePasswordSoon =>
      'Changing your password is coming in a later version.';

  @override
  String get profileDeleteAccount => 'Delete account';

  @override
  String get profileDeleteConfirmTitle => 'Delete account?';

  @override
  String get profileDeleteConfirmBody =>
      'All pantry data will be permanently deleted. This cannot be undone.';

  @override
  String get profileDeleteRequested =>
      'Your account deletion request has been recorded.';

  @override
  String get accountInfoSection => 'Info';

  @override
  String get accountSecuritySection => 'Security';

  @override
  String get accountSendCode => 'Send code';

  @override
  String get accountVerifyCta => 'Confirm';

  @override
  String get editProfileTitle => 'Edit profile';

  @override
  String get editProfileNameLabel => 'Full name';

  @override
  String get editProfileSaved => 'Profile updated.';

  @override
  String get avatarChoose => 'Choose profile photo';

  @override
  String get avatarInvalid => 'Choose a valid image no larger than 5 MiB.';

  @override
  String get changePasswordTitle => 'Change password';

  @override
  String changePasswordIntro(String phone) {
    return 'We\'ll send a 6-digit verification code to $phone.';
  }

  @override
  String get changePasswordOtpHint =>
      'Enter the verification code and your new password.';

  @override
  String get changePasswordNewLabel => 'New password';

  @override
  String get changePasswordDone => 'Password changed. Please sign in again.';

  @override
  String get changeEmailTitle => 'Change email';

  @override
  String get changeEmailIntro =>
      'Enter your new email. A verification code will be sent there.';

  @override
  String get changeEmailNewLabel => 'New email';

  @override
  String changeEmailOtpHint(String email) {
    return 'Enter the code sent to $email.';
  }

  @override
  String get changeEmailDone => 'Email updated.';

  @override
  String get changePhoneTitle => 'Change phone number';

  @override
  String get changePhoneIntro =>
      'Enter your new phone number. A verification code will be sent there.';

  @override
  String get changePhoneNewLabel => 'New phone number';

  @override
  String changePhoneOtpHint(String phone) {
    return 'Enter the code sent to $phone.';
  }

  @override
  String get changePhoneDone => 'Phone number updated.';

  @override
  String minutesLabel(int minutes) {
    return '$minutes min';
  }

  @override
  String dishMetaPrep(int minutes) {
    return '$minutes min prep';
  }

  @override
  String dishMetaKcalPerServing(int kcal) {
    return '$kcal kcal / serving';
  }

  @override
  String get shoppingTitle => 'Shopping list';

  @override
  String get shoppingAddItem => 'Add item';

  @override
  String get shoppingEmptyTitle => 'No shopping list yet';

  @override
  String get shoppingEmptyBody =>
      'Choose a recipe and add its missing ingredients to your cart.';

  @override
  String get shoppingPlanWeek => 'Plan the week';

  @override
  String get shoppingShowInStock => 'Show ingredients already in the pantry';

  @override
  String get shoppingEstimate => 'Estimate';

  @override
  String shoppingToBuyCount(int count) {
    return '$count ingredients to buy';
  }

  @override
  String get shoppingItemName => 'Item name';

  @override
  String get shoppingAddToList => 'Add to list';

  @override
  String get shoppingHavePill => 'have';

  @override
  String get shoppingFromRecipe => 'From recipe';

  @override
  String get cartMeat => 'Meat & seafood';

  @override
  String get cartProduce => 'Produce & herbs';

  @override
  String get cartDairy => 'Eggs & dairy';

  @override
  String get cartDry => 'Seasonings & dry goods';

  @override
  String get cartOther => 'Other aisle';

  @override
  String get cartStocked => 'Already in pantry';

  @override
  String get cartPicked => 'Purchased';

  @override
  String get cartTransferred => 'Added to pantry';

  @override
  String get cartOpenPantry => 'View pantry';

  @override
  String get cartUpdateFailed =>
      'Couldn\'t update the cart. Check the list and try again.';

  @override
  String cartTransfer(int count) {
    return 'Move $count purchased items to pantry';
  }

  @override
  String cartRecipeAmount(String amount) {
    return 'Need $amount';
  }

  @override
  String get cartActualAmount => 'Actual amount purchased';

  @override
  String cartStoreTitle(int count) {
    return 'Move to pantry ($count)';
  }

  @override
  String cartStoreSave(int count) {
    return 'Save $count to pantry';
  }

  @override
  String get shoppingPurchaseSubtitle =>
      'Suggested storage and dates. Tap an item to edit.';

  @override
  String get cartToday => 'Today';

  @override
  String get cartCustomDate => 'Choose date';

  @override
  String get cartExpiryLabel => 'Estimated use-by';

  @override
  String get cartStorageLabel => 'Storage';

  @override
  String freshLotDate(String date) {
    return 'Estimated use-by for this batch: $date';
  }

  @override
  String freshUseDate(String date) {
    return 'Use date $date';
  }

  @override
  String freshDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'about $_temp0 left';
  }

  @override
  String freshHoursLeft(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours',
      one: '1 hour',
    );
    return 'about $_temp0 left';
  }

  @override
  String get freshUnderHour => 'less than 1 hour left';

  @override
  String get freshDueNow => 'estimated use-by reached';

  @override
  String get freshWhyDate => 'Why this date?';

  @override
  String get freshObservationDetails => 'Assessment details';

  @override
  String get freshUseSooner =>
      'Based on your observations, FreshCheck recommends using this batch sooner.';

  @override
  String get noUsableIngredients => 'No usable ingredients yet';

  @override
  String get noUsableIngredientsBody =>
      'Suggestions use only ingredient batches that are in date and have not been marked as spoiled by FreshCheck.';

  @override
  String get spoiledBatch => 'Do not use';

  @override
  String get spoiledBatchReason =>
      'FreshCheck found signs of spoilage. This batch won’t count toward meal suggestions or cooking. Other batches of the same ingredient are unaffected.';

  @override
  String get discardBatch => 'Discard this batch';

  @override
  String get keepBatchForLater => 'Decide later';

  @override
  String discardBatchBody(String quantity, String name) {
    return 'Discard the remaining $quantity of $name in this batch? This will be recorded in your inventory history.';
  }

  @override
  String get batchDiscarded => 'Batch recorded as discarded.';

  @override
  String freshScore(String score) {
    return 'Sensory score: $score/10';
  }

  @override
  String get freshGuideContext =>
      'General storage guidance, not the use-by date for this batch.';

  @override
  String get storageGuideTitle => 'Other storage options & source';

  @override
  String get storageGuideReference => 'Reference duration';

  @override
  String get storageGuideUnknown => 'No applicable reference';

  @override
  String get storageGuideNote =>
      'Conditions must match. Freezer times describe quality; moving food does not make it fresh again.';

  @override
  String get storageGuideShelf => 'Cool, dry shelf (not a hot kitchen)';

  @override
  String get storageGuideFridge => 'Refrigerator · ≤4 °C';

  @override
  String get storageGuideFreezer => 'Freezer · ≤−18 °C';

  @override
  String storageGuideReminder(String date) {
    return 'Bought today, conditions met · Remind me $date';
  }

  @override
  String get storageGuideUseDate => 'Use this date';

  @override
  String get cartExpand => 'Edit item';

  @override
  String get cartCollapse => 'Collapse';

  @override
  String get cartReference => 'Reference';

  @override
  String get cartReferenceReminders => 'Reference reminder dates';

  @override
  String cartSuggestedDays(int count) {
    return '+$count days · Suggested';
  }

  @override
  String get cartFreshCheck => 'FreshCheck';

  @override
  String get cartFreshCheckDescription => 'Answer questions to check freshness';

  @override
  String get cartQuantityError => 'Enter a positive number';

  @override
  String get shoppingPurchaseExpiryPick => 'Pick expiry date';

  @override
  String get shoppingPurchasePriceLabel => 'Price (VND, optional)';

  @override
  String get shoppingPurchaseConfirm => 'Confirm';

  @override
  String get subCurrentPlan => 'You\'re on';

  @override
  String get subInterestRegistered => 'Premium interest registered';

  @override
  String get subInterestCta => 'Notify me at launch';

  @override
  String get subDisclaimer =>
      'During the trial, all features are free. Later, some advanced features (multi-device sync, pantry sharing, detailed reports) will move to Premium — you\'ll get notice first.';

  @override
  String get subTierFree => 'Full version · free';

  @override
  String get subTierMonthly => 'Premium monthly';

  @override
  String get subTierYearly => 'Premium yearly';

  @override
  String get subTierFamily => 'Premium family';

  @override
  String get paywallTitle => 'SweepFood Premium is coming';

  @override
  String get paywallSubtitle =>
      'You\'re using every feature for free right now. Sign up to be notified at launch and get early perks.';

  @override
  String get paywallBenefit1 => 'Unlimited pantry';

  @override
  String get paywallBenefit2 => 'Unlimited label & receipt scans';

  @override
  String get paywallBenefit3 => 'Weekly plan & shopping list';

  @override
  String get paywallBenefit4 => 'Daily nutrition goals';

  @override
  String get paywallBenefit5 => 'Food-saved reports';

  @override
  String get paywallBenefit6 => 'Pantry sharing for up to 4 people';

  @override
  String get paywallSubmitted => 'Got it — thank you!';

  @override
  String get paywallNotifyMe => 'Notify me at launch';

  @override
  String get paywallFinePrint =>
      'No charge yet · pricing & plans are still being validated';

  @override
  String get favoritesTitle => 'Favorites & Menus';

  @override
  String get favAddToMenuTitle => 'Add to saved menu';

  @override
  String get cookingHistoryTitle => 'Cooking history';

  @override
  String get cookingHistoryDetailTitle => 'Cooking session details';

  @override
  String get cookingHistoryEmptyTitle => 'No cooking history yet';

  @override
  String get cookingHistoryEmptyMessage =>
      'Every time you complete cooking a dish, the session will be recorded here.';

  @override
  String get cookingHistoryExploreSuggestions => 'Explore suggestions';

  @override
  String cookingHistoryServings(String count) {
    return '$count servings';
  }

  @override
  String get cookingHistoryServingsCount => 'Servings';

  @override
  String get cookingHistoryCompletedAt => 'Completed at';

  @override
  String get cookingHistoryDeductionMode => 'Deduction mode';

  @override
  String get cookingHistoryLeftoverSaved => 'Leftover saved';

  @override
  String get cookingHistoryDeductedIngredients => 'DEDUCTED INGREDIENTS';

  @override
  String get cookingHistoryNoDeductions =>
      'No ingredients were deducted in this session.';

  @override
  String cookingHistoryBatchPrefix(String id) {
    return 'Batch $id';
  }

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get dietVegetarian => 'Vegetarian';

  @override
  String get dietVegetarianDesc =>
      'Flexible vegetarian: excludes meat, fish, seafood, and eggs; keeps plant-based dishes and suggests seasoning swaps (vegan fish sauce, mushroom oyster sauce).';

  @override
  String get nutritionDisclaimer =>
      'Suggestions are for reference only and do not replace medical advice';

  @override
  String get nutritionProfileTitle => 'Nutrition profile';

  @override
  String get nutritionProfileSubtitle =>
      'Personalize dish recommendations by household size, diet, health conditions and allergies.';

  @override
  String nutritionProfileRowSubtitle(int servings, String diet) {
    return '$servings people · $diet';
  }

  @override
  String nutritionProfileFilterBadge(int count) {
    return '$count filters';
  }

  @override
  String get nutritionProfileSaveCta => 'Save nutrition profile';

  @override
  String get nutritionProfileSaved =>
      'Nutrition profile saved. Dish suggestions will refresh.';

  @override
  String get nutritionCustomize => 'Customize profile';

  @override
  String get nutritionNoAllergiesDeclared => 'No allergies reported';

  @override
  String get nutritionNotDeclared => 'Not specified';

  @override
  String get nutritionKitchenPrefs => 'Servings (default)';

  @override
  String get foodOverviewHeading => 'Body & diet';

  @override
  String get foodSafetyHeading => 'Safety & preferences';

  @override
  String get foodMealHeading => 'Meal settings';

  @override
  String get foodNone => 'None';

  @override
  String get foodIncreaseServings => 'Increase default servings';

  @override
  String get foodDecreaseServings => 'Decrease default servings';

  @override
  String foodWeeklySummary(String energy, int protein, int days) {
    return '$energy kcal · $protein g protein · $days days';
  }

  @override
  String get foodSetupStart => 'Set up food profile';

  @override
  String get foodSetupContinue => 'Continue setup';

  @override
  String get foodSetupPartial => 'Setup in progress';

  @override
  String get foodSetupComplete => 'Setup complete';

  @override
  String get noAvoidedFoods => 'No ingredients avoided';

  @override
  String get formNotSetUp => 'Not set up';

  @override
  String get setupReminderTitle => 'Make suggestions fit your kitchen';

  @override
  String get setupWeeklyForm => 'Personalize your weekly menu';

  @override
  String get setupLater => 'Later';

  @override
  String get nutritionMeasurements => 'Height · Weight';

  @override
  String get nutritionMeasurementMissing => 'Not updated';

  @override
  String get nutritionNoKnownAllergies => 'No known allergies';

  @override
  String get nutritionNoHealthNotes => 'No special considerations';

  @override
  String get nutritionProfileHouseholdTitle => 'Household size';

  @override
  String get nutritionProfileHouseholdHint =>
      'Servings selected when you open a recipe to cook. You can change them for that meal.';

  @override
  String nutritionProfileHouseholdValue(int count) {
    return '$count servings';
  }

  @override
  String get nutritionProfileDietTitle => 'Diet style';

  @override
  String get nutritionProfileDietHint =>
      'Vegetarian is a hard filter; other options boost matching dishes in ranking.';

  @override
  String get nutritionProfileHardFilterTag => 'Hard filter';

  @override
  String get nutritionProfileHealthTitle => 'Health conditions';

  @override
  String get nutritionProfileHealthHint =>
      'Select all that apply. Non-compliant dishes are filtered out automatically.';

  @override
  String get nutritionProfileAllergiesTitle => 'Food allergies';

  @override
  String get nutritionProfileAllergiesHint =>
      'Safety first: uncertain dishes are excluded rather than risked.';

  @override
  String get nutritionProfileDislikedTitle => 'Disliked dishes or ingredients';

  @override
  String get nutritionProfileDislikedHint =>
      'Type to pick from the catalog or add any ingredient name.';

  @override
  String get nutritionProfileDislikedFieldHint =>
      'e.g., cilantro, onion, shrimp paste…';

  @override
  String get nutritionProfileDislikedAdd => 'Add';

  @override
  String get nutritionProfileDislikedEmpty => 'No excluded ingredients yet.';

  @override
  String get nutritionProfileDislikedLimit =>
      'Maximum of 50 excluded ingredients.';

  @override
  String get healthCondDiabetes => 'Diabetes';

  @override
  String get healthCondDiabetesDesc => 'Sugar < 10g & carbs < 45g / serving';

  @override
  String get healthCondHypertension => 'Hypertension';

  @override
  String get healthCondHypertensionDesc => 'Sodium < 1,000 mg / serving';

  @override
  String get healthCondGout => 'Gout';

  @override
  String get healthCondGoutDesc =>
      'Excludes high-purine red meat, organs & seafood';

  @override
  String get healthCondGastritis => 'Gastritis';

  @override
  String get healthCondGastritisDesc => 'Excludes deep-fried dishes';

  @override
  String get healthCondKetoLowCarb => 'Keto / low-carb';

  @override
  String get healthCondKetoLowCarbDesc => 'Carbs ≤ 20g / serving';

  @override
  String get healthCondKidneyStone => 'Kidney stone';

  @override
  String get healthCondKidneyStoneDesc =>
      'Limit high-oxalate foods, excess sodium, and organ meats';

  @override
  String get chipAdaptableDish => 'Adaptable';

  @override
  String get adaptationCardTitle => 'Cooking adjustments';

  @override
  String adaptationCardCount(int count) {
    return '$count items';
  }

  @override
  String get adaptationCardExpand => 'Details';

  @override
  String get adaptationCardCollapse => 'Collapse';

  @override
  String get adaptationCardReadOnlyHint =>
      'Applies while cooking only — pantry stock & shopping quantities stay unchanged.';

  @override
  String get adaptationActionReduce => 'Reduce';

  @override
  String get adaptationActionSubstitute => 'Substitute';

  @override
  String get adaptationActionOmit => 'Omit';

  @override
  String get adaptationActionNote => 'Note';

  @override
  String get adaptationBadgeReduceStrong => '↓ Cut 50–70%';

  @override
  String get adaptationBadgeReduceLight => '↓ Use less';

  @override
  String get adaptationBadgeOmit => '✕ Omit';

  @override
  String get adaptationBadgeSubstitute => '⇄ Swap vegan';

  @override
  String get allergyShellfish => 'Shellfish';

  @override
  String get allergyShellfishExamples =>
      'Shrimp, crab, clams, mussels, snails, squid';

  @override
  String get allergyFish => 'Fish';

  @override
  String get allergyFishExamples => 'Fish, fish sauce, fish cakes';

  @override
  String get allergyPeanut => 'Peanuts';

  @override
  String get allergyPeanutExamples => 'Peanuts, peanut butter';

  @override
  String get allergyEgg => 'Eggs';

  @override
  String get allergyEggExamples => 'Chicken, duck and quail eggs';

  @override
  String get allergyDairy => 'Dairy';

  @override
  String get allergyDairyExamples => 'Milk, cheese, butter, cream';

  @override
  String get allergySoy => 'Soy';

  @override
  String get allergySoyExamples => 'Tofu, soy milk, soy sauce';

  @override
  String get allergyGluten => 'Gluten';

  @override
  String get allergyGlutenExamples => 'Wheat flour, bread, wheat noodles';

  @override
  String get allergySesame => 'Sesame';

  @override
  String get allergySesameExamples => 'Sesame seeds, sesame oil';

  @override
  String get suggestionsFitReasonsTitle => 'Why this fits your profile';

  @override
  String get suggestionsEmptyFilteredTitle =>
      'No dishes match your nutrition profile';

  @override
  String get suggestionsEmptyFilteredBody =>
      'No matching dishes could be returned for your pantry and saved preferences. Try adding ingredients; keep your allergy information accurate.';

  @override
  String get suggestionsReviewProfileCta => 'Review nutrition profile';

  @override
  String get homeKitchenHealth => 'Kitchen pulse';

  @override
  String homeFreshCount(int count) {
    return '$count fresh';
  }

  @override
  String homeNearExpiryCta(int count) {
    return 'Cook to save $count soon';
  }

  @override
  String get homeAllFreshTitle => 'Your pantry looks fresh!';

  @override
  String get homeQuickActionsLabel => 'Quick actions';

  @override
  String get pantrySwipeConsume => 'Used up';

  @override
  String get pantrySwipeAdjust => 'Adjust';

  @override
  String get pantryFreshnessCheckCta => 'Run FreshCheck now';

  @override
  String get pantryFreshnessCheckSub =>
      'Answer 2–3 quick questions to estimate safe shelf life';

  @override
  String pantryRestored(String name) {
    return 'Restored $name to pantry';
  }

  @override
  String get suggestionsFilterAll => 'All';

  @override
  String get suggestionsFilterNearExpiry => 'Save near expiry';

  @override
  String get suggestionsFilterReadyToCook => 'Ready to cook';

  @override
  String get suggestionsFilterQuick => '≤ 20 min';

  @override
  String get dishGuidedCookCta => 'Guided step-by-step cook';

  @override
  String dishStepOf(int current, int total) {
    return 'Step $current/$total';
  }

  @override
  String dishTimerStart(int minutes) {
    return 'Start ${minutes}m timer';
  }

  @override
  String get dishTimerPause => 'Pause';

  @override
  String get dishTimerResume => 'Resume';

  @override
  String get dishTimerDone => 'Time\'s up!';

  @override
  String get dishNextStep => 'Next step';

  @override
  String get dishPrevStep => 'Back';

  @override
  String get dishFinishCooking => 'Finish & update pantry';

  @override
  String get dishTabIngredients => 'Ingredients';

  @override
  String get dishTabSteps => 'Steps';

  @override
  String get dishTabNutrition => 'Nutrition';

  @override
  String shoppingProgressLabel(int bought, int total) {
    return 'Bought $bought/$total items';
  }

  @override
  String shoppingRemainingLabel(int count) {
    return '$count items left to buy';
  }

  @override
  String get mealPlanDayEmpty => 'No dish planned';

  @override
  String mealPlanDayNutrition(int kcal) {
    return 'Day estimate · $kcal kcal';
  }

  @override
  String purchasePresetDays(int days) {
    return '+${days}d';
  }

  @override
  String get paywallCompareFree => 'Current · Free';

  @override
  String get paywallComparePro => 'Premium · Coming soon';

  @override
  String settingsCookedStats(int count) {
    return '$count cooked';
  }

  @override
  String settingsSavedStats(int count) {
    return '$count saved';
  }

  @override
  String get passportSavedMass => 'Food saved';

  @override
  String get passportOnTime => 'On time';

  @override
  String get passportMeals => 'Meals cooked';

  @override
  String passportFavoritesCount(int count) {
    return '$count saved';
  }

  @override
  String get safetySyncPending =>
      'Your changes are not confirmed by the server. Connect and retry before using recommendations or meal planning.';

  @override
  String get safetySyncLoading =>
      'Checking safety preferences. Recommendations and meal planning are unavailable until this finishes.';

  @override
  String get safetySyncConflict =>
      'Your device and server preferences differ. Review the values before choosing which to keep.';

  @override
  String get safetySyncRetry => 'Retry';

  @override
  String get safetySyncReview => 'Review differences';

  @override
  String get safetySyncServer => 'Server';

  @override
  String get safetySyncDevice => 'This device';

  @override
  String get safetySyncMissing => '(not set)';

  @override
  String get safetySyncUseServer => 'Use server values';

  @override
  String get safetySyncKeepDevice => 'Keep device values';

  @override
  String get safetySyncClose => 'Close';

  @override
  String get mealPlanNoDates =>
      'No selected days remain in this week after your chosen start date.';

  @override
  String get mealTimePassed => 'Meal time has passed';

  @override
  String get mealSlotsAllPassed =>
      'All selected meals have passed. Choose another meal or next week.';

  @override
  String get mealProposalExpired =>
      'A meal in this proposal has passed. Generate a new proposal for the remaining meals.';

  @override
  String get safetySyncDiet => 'Diet';

  @override
  String get safetySyncAllergies => 'Allergies';

  @override
  String get safetySyncConditions => 'Health conditions';

  @override
  String get safetySyncHousehold => 'Household size';

  @override
  String get safetySyncDisliked => 'Disliked ingredients';

  @override
  String get safetySyncNull => '(null)';

  @override
  String get safetySyncError =>
      'Could not complete this action. Check your connection and try again.';

  @override
  String get safetySyncDiscardPending => 'Discard device changes and refresh';

  @override
  String get safetySyncUnpatchedNotice =>
      'Other safety preferences not changed on this device may have changed on the server and will retain the server values.';

  @override
  String get safetyAllergyQuestion => 'Do you have food allergies?';

  @override
  String get safetyAllergyExplanation =>
      'We filter known allergens using available ingredient data. Missing or incomplete data cannot establish safety; always check ingredients.';

  @override
  String get safetyNoAllergies => 'No known allergies';

  @override
  String get safetyNoAllergiesDescription => 'No allergy groups selected';

  @override
  String get mealPlanNoAccountableRecipes =>
      'No recipes could be verified against your safety preferences with the available ingredient data.';

  @override
  String get mealPlanPartialNutrition =>
      'Some nutrition information is missing. Totals may be incomplete.';

  @override
  String get safetyCookUnavailable =>
      'Could not verify this dish for your safety preferences. Check your connection and try again.';

  @override
  String get findPantryAlternative => 'Find another dish from this pantry';

  @override
  String get noPantryAlternative => 'No eligible alternative found';

  @override
  String get noPantryAlternativeBody =>
      'With these pantry ingredients and your restrictions, there is not enough evidence to suggest another dish.';

  @override
  String get safetyDiagnosticIntro =>
      'No matching dishes from your current pantry';

  @override
  String get safetyEmptySubtitle =>
      'Dishes matching your pantry conflict with your dietary profile.';

  @override
  String get safetyDiagnosticSummaryTitle => 'Profile filter summary';

  @override
  String safetyDiagnosticCount(int count) {
    return '$count filters';
  }

  @override
  String safetyDiagnosticAllergyPrefix(String name) {
    return '$name allergy';
  }

  @override
  String get safetyDiagnosticInSteps => 'Mentioned in steps';

  @override
  String get safetyDiagnosticFooterNote =>
      'Automated filter based on recipe data; does not certify allergen safety.';

  @override
  String get safetyDiagnosticConstraint => 'Restriction';

  @override
  String get safetyDiagnosticConflict =>
      'A recipe ingredient conflicts with this restriction.';

  @override
  String get safetyDiagnosticUnknown =>
      'There is not enough reviewed evidence to assess this restriction.';

  @override
  String get safetyDiagnosticIngredient => 'Ingredient in the recipe';

  @override
  String get allergyUnverifiedWarning =>
      'Allergy warning: Recipes are checked only against available information and are not guaranteed safe. Check product labels, ingredients and cross-contact before buying or eating.';

  @override
  String get fridgeReviewTitle => 'Review ingredients';

  @override
  String get fridgeReviewMissingDetails =>
      'Enter a name and quantity for each selected item.';

  @override
  String get fridgeReviewMissingQuantity => 'No quantity yet';

  @override
  String get fridgeReviewIdentityHint =>
      'Select a catalog ingredient or enter a name manually.';

  @override
  String get fridgeReviewUseManual => 'Use this name manually';

  @override
  String homeGreetingWithCount(String greeting, int count) {
    return '$greeting · $count items in pantry';
  }

  @override
  String homeNearExpiryTitle(int count) {
    return '$count items expiring within 2 days';
  }

  @override
  String homeNearExpiryExtra(int count) {
    return ' · +$count more';
  }

  @override
  String get homeRescueNowCta => 'Rescue now';

  @override
  String get homeOpenPantryCta => 'Open pantry ›';

  @override
  String get homeFindFromPantryCta => 'Find dishes from your pantry ›';

  @override
  String homeCookNowCountCta(int count) {
    return 'Cook $count dishes now from your pantry ›';
  }

  @override
  String get homeUpcomingMealTitle => 'Upcoming meal';

  @override
  String get homeFullWeekScheduleCta => 'Full week';

  @override
  String homeMealMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String homeMealServings(num servings) {
    final intl.NumberFormat servingsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String servingsString = servingsNumberFormat.format(servings);

    return '$servingsString servings';
  }

  @override
  String get homeMealUnscheduled => 'Not scheduled yet';

  @override
  String get homeMealSelectedFallback => 'Selected dish';

  @override
  String get homeMealUnscheduledHint =>
      'Pick a dish from your pantry ingredients';

  @override
  String homeMealPickForSlotCta(String slot) {
    return 'Pick a dish for $slot';
  }

  @override
  String get homeMealViewRecipeAgainCta => 'View recipe again';

  @override
  String get homeMealViewCookGuideCta => 'View cooking guide';

  @override
  String get homeWeeklyPlanTitle => 'This week\'s plan';

  @override
  String get homeWeeklyPlanSetupTitle => 'Set up weekly meal plan';

  @override
  String homeWeeklyPlanTargetSummary(String kcal, int protein) {
    return '$kcal kcal · ${protein}g protein/day';
  }

  @override
  String get homeWeeklyPlanSetupHint =>
      'Personalize calories & prioritize near-expiry items';

  @override
  String get homeWeeklyPlanMealsUnit => 'meals';

  @override
  String get homeWeekDayShortMon => 'Mon';

  @override
  String get homeWeekDayShortTue => 'Tue';

  @override
  String get homeWeekDayShortWed => 'Wed';

  @override
  String get homeWeekDayShortThu => 'Thu';

  @override
  String get homeWeekDayShortFri => 'Fri';

  @override
  String get homeWeekDayShortSat => 'Sat';

  @override
  String get homeWeekDayShortSun => 'Sun';

  @override
  String homeWeekDotSemantic(String day, String todayPrefix, String status) {
    return '$day, $todayPrefix$status';
  }

  @override
  String get homeWeekDotTodayPrefix => 'today, ';

  @override
  String get homeWeekDotCooked => 'cooked';

  @override
  String get homeWeekDotNotCooked => 'not cooked';

  @override
  String get homeRescueLogTitle => 'Rescue log';

  @override
  String get homeDetailsCta => 'Details ›';

  @override
  String homeMonthLabel(int month) {
    return 'Month $month';
  }

  @override
  String get homeReportUnavailable => 'Unable to load report right now.';

  @override
  String get homeReportEmptyHint =>
      'Use near-expiry ingredients to start tracking this month\'s impact.';

  @override
  String get homeRescueSavedLabel => 'Saved';

  @override
  String get homeRescueOnTimeLabel => 'On time';

  @override
  String get homeRescueItemsLabel => 'Items saved';

  @override
  String homeRescueItemsValue(int count) {
    return '$count items';
  }

  @override
  String get persBackSemantics => 'Back';

  @override
  String persStepProgressSemantics(int current, int total) {
    return 'Step $current of $total';
  }

  @override
  String get persQuickSheetTitle => 'Smart weekly meal plan';

  @override
  String get persQuickSheetSubtitle =>
      'Prioritizes expiring fridge ingredients aligned with your goals.';

  @override
  String get persQuickSheetOnePerson => '1 person';

  @override
  String persQuickSheetKcalPerDay(int kcal) {
    return '$kcal kcal/day';
  }

  @override
  String persQuickSheetProtein(int protein) {
    return '${protein}g protein';
  }

  @override
  String persQuickSheetDays(int days) {
    return '$days days';
  }

  @override
  String get persQuickSheetGenerateCta => 'Generate meal plan now';

  @override
  String get persRepeatVarietyHigh => 'Maximum variety';

  @override
  String get persRepeatVarietyHighDesc =>
      'No dish repeats more than twice all week. Most varied.';

  @override
  String get persRepeatBalanced => 'Balanced convenience';

  @override
  String get persRepeatBalancedDesc => 'A few easy 2x lunches, varied dinners.';

  @override
  String get persRepeatBatchHeavy => 'Cook once, eat multiple';

  @override
  String get persRepeatBatchHeavyTitle => 'Batch cook for multiple meals';

  @override
  String get persRepeatBatchHeavyDesc =>
      'Cook one big pot for multiple lunches. Least time in kitchen.';

  @override
  String get persBasicsTitle => 'Your basic info';

  @override
  String get persBasicsSubtitle =>
      'Helps SweepFood tailor portions and nutrition to your body.';

  @override
  String get persSexMale => 'Male';

  @override
  String get persSexFemale => 'Female';

  @override
  String get persAgeLabel => 'Age';

  @override
  String get persAgeUnit => 'yrs';

  @override
  String get persHeightWeightTitle => 'Height & Weight';

  @override
  String get persHeightWeightSubtitle =>
      'Scroll to pick height and slide the weight ruler.';

  @override
  String get persHeightLabel => 'Height';

  @override
  String get persWeightLabel => 'Weight';

  @override
  String get persDietHealthTitle => 'Any diet or restrictions?';

  @override
  String get persDietHealthSubtitle =>
      'We suggest all dishes by default. Select if you need specific filters.';

  @override
  String get persDietBalancedTitle => 'Balanced diet';

  @override
  String get persDietBalancedSubtitle =>
      'No special restrictions — all pantry ingredients';

  @override
  String get persDietPrioritySection => 'Preferred diet';

  @override
  String get persHealthNotesSection => 'Health notes (multi-select)';

  @override
  String get persTargetProteinUnit => 'g protein / day';

  @override
  String get persTargetKcalUnit => 'kcal / day';

  @override
  String get persTargetEditProteinTitle => 'Edit protein target (g)';

  @override
  String get persTargetEditKcalTitle => 'Edit calorie target (kcal)';

  @override
  String get persTargetCustomHint =>
      'Using your custom numbers (tap a number to edit)';

  @override
  String get persTargetAutoHint =>
      'Calculated by formula · tap a number to edit manually';

  @override
  String get persTargetResetCta => 'Reset';

  @override
  String persTargetValidRange(int min, int max) {
    return 'Valid range from $min to $max';
  }

  @override
  String get persTargetApplyCta => 'Apply';

  @override
  String get persFormulaTitle => 'Transparent formula';

  @override
  String get persFormulaCustomNote =>
      'You are using custom targets. Tap \"Reset\" above to recalculate using Mifflin-St Jeor.';

  @override
  String get persFormulaBmrLabel => 'Basal metabolic rate (Mifflin-St Jeor)';

  @override
  String persFormulaGoalDeltaLabel(String sign) {
    return '$sign goal adjustment';
  }

  @override
  String persFormulaMinProteinLabel(String factor, int weight) {
    return 'Minimum protein (${factor}g × $weight kg)';
  }

  @override
  String persMilestoneBefore(int count) {
    return '$count times a week deciding what to eat.';
  }

  @override
  String get persMilestoneAfter =>
      'Now just 1 tidy plan — prioritizing expiring items in your fridge.';

  @override
  String get persActivityTitle => 'How active are you?';

  @override
  String get persActivitySubtitle =>
      'Include both exercise and daily movement at work.';

  @override
  String get persActivitySedentary => 'Sedentary';

  @override
  String get persActivitySedentaryDesc => 'Mostly desk work, little exercise';

  @override
  String get persActivityLight => 'Lightly active';

  @override
  String get persActivityLightDesc =>
      'Light workouts 1–2 days/week or regular walking';

  @override
  String get persActivityModerate => 'Moderately active';

  @override
  String get persActivityModerateDesc => 'Sports or workouts 3–4 days/week';

  @override
  String get persActivityVery => 'Very active';

  @override
  String get persActivityVeryDesc => 'Intense training 5–6 days/week';

  @override
  String get persActivityAthlete => 'High intensity';

  @override
  String get persActivityAthleteDesc =>
      'Daily training or physically demanding job';

  @override
  String get persTargetsTitle => 'Your daily targets';

  @override
  String get persTargetsSubtitle =>
      'Your weekly meal plan will aim close to these two numbers each day.';

  @override
  String persTargetsActivityMultiplier(String factor) {
    return '× $factor activity level';
  }

  @override
  String get persStyleTitle => 'Your weekly cooking style?';

  @override
  String get persStyleSubtitle =>
      'Pick up to 3 styles and add ingredients you love or want to avoid.';

  @override
  String get persStyleHomeRice => 'Classic home meals';

  @override
  String get persStyleHomeRiceDesc => 'Savory dish, soup, veggies';

  @override
  String get persStyleQuickEasy => 'Quick & easy';

  @override
  String get persStyleQuickEasyDesc => 'Fewer steps';

  @override
  String get persStyleBatch => 'Cook once, eat multiple';

  @override
  String get persStyleBatchDesc => 'Save time in the kitchen';

  @override
  String get persStyleSpicy => 'Bold & spicy';

  @override
  String get persStyleSpicyDesc => 'Pepper braised, lemongrass chili';

  @override
  String get persStyleLightVeggie => 'Light & veggie-rich';

  @override
  String get persStyleLightVeggieDesc => 'Boiled, steamed, broths';

  @override
  String get persStyleEatClean => 'Eat Clean';

  @override
  String get persStyleEatCleanDesc => 'Low oil';

  @override
  String get persStyleNoodleSoup => 'Noodle soups';

  @override
  String get persStyleNoodleSoupDesc => 'Bun, pho, glass noodles';

  @override
  String get persStyleBudget => 'Budget friendly';

  @override
  String get persStyleBudgetDesc => 'Affordable ingredients';

  @override
  String get persAvoidIngredientsTitle => 'Ingredients to avoid';

  @override
  String get persAvoidIngredientsSubtitle =>
      'Will be excluded from your weekly meal plan.';

  @override
  String get persAvoidIngredientsHint => 'Search ingredients';

  @override
  String get persLovedIngredientsTitle => 'Favorite ingredients';

  @override
  String get persLovedIngredientsSubtitle =>
      'Prioritized more often when suitable.';

  @override
  String get persLovedIngredientsHint => 'Search ingredients';

  @override
  String get persTasteNotAllergyNote =>
      'This only tunes taste preferences — it does not replace safety Allergy settings.';

  @override
  String get persScheduleTitle => 'Which meals and days to plan?';

  @override
  String get persScheduleSubtitle =>
      'Turn off meals you eat out so your plan stays realistic.';

  @override
  String get persSlotBreakfast => 'Breakfast';

  @override
  String get persSlotLunch => 'Lunch';

  @override
  String get persSlotDinner => 'Dinner';

  @override
  String get persBreakfastSkip => 'I skip breakfast';

  @override
  String get persBreakfastSelfManaged => 'I handle breakfast myself';

  @override
  String get persSnackMorning => 'Morning snack';

  @override
  String get persSnackAfternoon => 'Afternoon snack';

  @override
  String get persPlannedDaysSection => 'Planned days';

  @override
  String get persStartDateSection => 'Start date';

  @override
  String get persWeekdayMon => 'Mon';

  @override
  String get persWeekdayTue => 'Tue';

  @override
  String get persWeekdayWed => 'Wed';

  @override
  String get persWeekdayThu => 'Thu';

  @override
  String get persWeekdayFri => 'Fri';

  @override
  String get persWeekdaySat => 'Sat';

  @override
  String get persWeekdaySun => 'Sun';

  @override
  String get persToday => 'Today';

  @override
  String get persTomorrow => 'Tomorrow';

  @override
  String get persRepeatTitle =>
      'How comfortable are you with repeating dishes?';

  @override
  String get persRepeatSubtitle =>
      'Cooking once for 2–3 meals saves time, while some prefer constant variety.';

  @override
  String get scoreCoreCoverage => 'Core coverage by weight';

  @override
  String get scoreSecondaryCoverage => 'Secondary coverage by weight';

  @override
  String get persIngredientScallion => 'Scallion';

  @override
  String get persIngredientCilantro => 'Cilantro';

  @override
  String get persIngredientMushroom => 'Mushroom';

  @override
  String get persIngredientTofu => 'Tofu';

  @override
  String get persIngredientChili => 'Chili';

  @override
  String get persIngredientBitterMelon => 'Bitter melon';

  @override
  String get persIngredientChicken => 'Chicken';

  @override
  String get persIngredientBeef => 'Beef';

  @override
  String get persIngredientPork => 'Pork';

  @override
  String get persIngredientShrimp => 'Shrimp';

  @override
  String get persIngredientEgg => 'Egg';

  @override
  String get persIngredientSweetPotato => 'Sweet potato';

  @override
  String get nutritionDisclaimerCompact =>
      'Suggestions do not replace medical advice.';

  @override
  String get freshcheckImagesUnavailable =>
      'Illustrations are unavailable for this questionnaire. You can still answer using the descriptions.';

  @override
  String get onbFoodProfileTitle => 'Meals that suit you';

  @override
  String get onbFoodProfileBody =>
      'Tell SweepFood about your eating habits for meal ideas that suit you.';

  @override
  String get onbFoodProfileEditHint =>
      'You can change your answers later in Settings.';

  @override
  String get persKeepOneMeal => 'Keep at least one main meal.';

  @override
  String get persKeepOneDay => 'Keep at least one day.';

  @override
  String get persMonShort => 'Mon';

  @override
  String get persTueShort => 'Tue';

  @override
  String get persWedShort => 'Wed';

  @override
  String get persThuShort => 'Thu';

  @override
  String get persFriShort => 'Fri';

  @override
  String get persSatShort => 'Sat';

  @override
  String get persSunShort => 'Sun';

  @override
  String get persIngredientSearchUnavailable =>
      'Suggestions could not load. Enter a name and tap +.';

  @override
  String get persProfileCompleteTitle => 'Your food profile is ready';

  @override
  String get persProfileCompleteBody =>
      'Your choices have been saved. SweepFood will use your profile to suggest meals that suit you.';

  @override
  String get allergyNoticeTitle => 'Allergy reminder';

  @override
  String get allergyCheckRequiredTitle => 'Allergen check required';

  @override
  String get allergyBannerSummary => 'Check labels and ingredients.';

  @override
  String get allergyNoticeDetails => 'View details';

  @override
  String get cookAllReviewTitle => 'Use up these batches?';

  @override
  String get cookAllReviewBody =>
      'The full remaining amounts below will be deducted, including any amount beyond the recipe requirements. Confirm only if you actually used them all.';

  @override
  String get cookReviewAgain =>
      'The pantry update could not be confirmed. Close this sheet and check your pantry and cooking history before trying again.';

  @override
  String get mealChooseDestination => 'Choose a date and meal';

  @override
  String get mealDestinationHint => 'Add a dish or replace an uncooked dish.';

  @override
  String get mealUsePlannedDish => 'Use the dish already planned';

  @override
  String get mealAddDish => 'Add a dish to this meal';

  @override
  String get mealReplaceDish => 'Replace dish';

  @override
  String get mealCompletedPreserved =>
      'Cooked dishes are kept in your history.';

  @override
  String get mealAddToPlan => 'Add to meal plan';

  @override
  String get mealSaved => 'Meal plan updated';

  @override
  String get mealStatusPlanned => 'Planned';

  @override
  String get mealItemUnavailable =>
      'The scheduled dish has changed or is unavailable. Open the meal plan again.';

  @override
  String get mealStatusCompleted => 'Cooked';

  @override
  String get mealStatusSkipped => 'Skipped';

  @override
  String get mealRemove => 'Remove from meal plan';

  @override
  String mealRemoveConfirm(Object dish) {
    return 'Remove “$dish” from this meal?';
  }

  @override
  String mealRemoved(Object dish) {
    return 'Removed “$dish” from this meal.';
  }

  @override
  String get mealRemoveFailed => 'Couldn’t remove the dish. Please try again.';

  @override
  String get mealSkip => 'Skip this dish';

  @override
  String get mealRestore => 'Plan again';

  @override
  String get mealMove => 'Change date / meal';

  @override
  String get mealNutritionBasis =>
      'Nutrition is per person; ingredients follow cooking servings.';

  @override
  String get mealAlreadyPlanned =>
      'These meals are already planned. Add or change individual dishes in your meal plan.';

  @override
  String get correctionTitle => 'Correct amount used';

  @override
  String get correctionHint =>
      'Enter the total actually used from this batch. Inventory and statistics will be adjusted; the original record stays in history.';

  @override
  String get correctionCurrent => 'Recorded amount used';

  @override
  String get correctionStock => 'Currently in inventory';

  @override
  String get correctionActual => 'Actual amount used';

  @override
  String get correctionInvalid =>
      'Enter a non-negative amount different from the current amount, within the available total.';

  @override
  String get correctionFailed =>
      'The change could not be confirmed. Retry the same amount or close and check history before editing again.';

  @override
  String get correctionSaved => 'Amount used corrected';

  @override
  String get correctionLoadFailed =>
      'Could not load the information needed to correct this amount.';

  @override
  String get correctionOriginalHint =>
      'These are the original recorded amounts. Select edit to view or change the current actual amount.';

  @override
  String get shoppingScopeTitle => 'Choose meals to shop for';

  @override
  String get shoppingScopeAll => 'Select the whole week';

  @override
  String get shoppingScopeHint =>
      'Choose days or meals, then preview your ingredients.';

  @override
  String get shoppingScopePreserve =>
      'Generated items will be updated. Manual, selected and purchased items will be kept.';

  @override
  String get shoppingPreviewButton => 'Preview';

  @override
  String get shoppingConfirmButton => 'Update shopping list';

  @override
  String get shoppingPreviewEmpty =>
      'No ingredients are needed for the selected meals.';

  @override
  String get shoppingPreviewRequired => 'Needed';

  @override
  String get shoppingPreviewStock => 'From pantry for selected meals';

  @override
  String get shoppingPreviewCart => 'Already in cart';

  @override
  String get shoppingPreviewMissing => 'Still to buy';

  @override
  String get shoppingSelectMeal => 'Select at least one meal to continue.';

  @override
  String get ledgerCorrectionReason => 'Cooking consumption correction';

  @override
  String get ledgerCookReason => 'Cooking session completion';

  @override
  String get ledgerShoppingReason => 'Shopping item purchase';

  @override
  String get dishNoDeduction => 'Meal recorded without deducting ingredients.';

  @override
  String get usageFull => 'Use suggested amount';

  @override
  String get usageEdit => 'Enter amount used';

  @override
  String get usageRange => 'Enter 0 up to the suggested amount';

  @override
  String get itemNameMissing => 'Enter an item name';

  @override
  String get itemAmountMissing => 'Enter a positive number';

  @override
  String get itemSaveFailed => 'Could not save. Please retry.';

  @override
  String get pantryKinds => 'types';

  @override
  String get pantryLots => 'batches';

  @override
  String get weeklySavedMass => 'Weekly weight';

  @override
  String get savedFoods => 'Ingredients used in time';

  @override
  String get mealPortions => 'servings';

  @override
  String get filterClear => 'Clear filter';

  @override
  String get pastExpiry => 'Past expiry · review';

  @override
  String get selectIngredientHint => 'Tap an icon to select';

  @override
  String get rescueAction => 'Find recipes for food expiring soon';

  @override
  String get homeKitchenSoon => 'Use soon';

  @override
  String get homeCheckExpired => 'Review expired or spoiled batches';

  @override
  String overdueBatchReminderTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count food batches are past their use-by dates',
      one: '1 food batch is past its use-by date',
    );
    return '$_temp0';
  }

  @override
  String get overdueBatchReminderBody =>
      'Would you like to review these batches for disposal? Nothing is removed until you confirm each batch.';

  @override
  String get reviewOverdueBatches => 'Review expired batches';

  @override
  String get stockRescue => 'Use first';

  @override
  String get stockShortage => 'Still needed';

  @override
  String get stockReady => 'On hand';

  @override
  String get weekHighlights => 'This week in your kitchen';

  @override
  String get monthHighlights => 'This month in your kitchen';

  @override
  String get noSavedWeight =>
      'Your meals were recorded. No saved weight was recorded for this period.';

  @override
  String get mostSavedIngredient => 'Most saved by weight';

  @override
  String get restartTimer => 'Reset timer';

  @override
  String get cookedCount => 'Dishes cooked';

  @override
  String get pantrySelectItem => 'Select';

  @override
  String get pantryDeselectItem => 'Deselect';

  @override
  String get readyStockUnknown => 'Ingredients not yet confirmed';

  @override
  String get pantryExpiredCount => 'Expired';

  @override
  String get noUrgentStock => 'No batches to use soon';

  @override
  String get planTodayLabel => 'Today’s menu';

  @override
  String get timerChoose => 'Set a timer';

  @override
  String get homeBrowse => 'Explore more';

  @override
  String get homeRecipe => 'View recipe';

  @override
  String get homeSoon => 'due soon';

  @override
  String get homePicks => 'ideas';

  @override
  String get homeInStock => 'in stock';

  @override
  String get profileDaily => 'Daily targets';

  @override
  String get profileEnergy => 'Energy';

  @override
  String get profileProtein => 'Protein';

  @override
  String get profileBasis =>
      'Targets are per person, regardless of how many servings you cook.';

  @override
  String get profileHealth => 'Health and allergies';

  @override
  String get profileTaste => 'Your preferences';

  @override
  String get profileStyle => 'Cooking styles';

  @override
  String get profileLoved => 'Favorite ingredients';

  @override
  String get profileHabits => 'Eating habits';

  @override
  String get profileSchedule => 'Weekly schedule';

  @override
  String get profileRepeat => 'Meal variety';

  @override
  String get profileAbout => 'Measurements and activity';

  @override
  String profileExtra(int count) {
    return 'and $count more';
  }

  @override
  String get freshCompare => 'Compare';

  @override
  String get freshComparePhotos => 'Compare photos';

  @override
  String get freshHint =>
      'Tap a photo to enlarge it or a description to select it.';

  @override
  String get freshFit => 'Fit';

  @override
  String get freshZoomIn => 'Zoom in';

  @override
  String get freshZoomOut => 'Zoom out';

  @override
  String get freshPick => 'Select this condition';

  @override
  String freshPickSide(String side) {
    return 'Choose $side';
  }

  @override
  String get freshReset => 'Reset';

  @override
  String get freshPairHint => 'Double tap or pinch each photo to zoom.';

  @override
  String get freshError => 'Could not load image.';

  @override
  String get freshView => 'View photo';

  @override
  String get allergyIngredientHint => 'Check ingredients on the label';
}
