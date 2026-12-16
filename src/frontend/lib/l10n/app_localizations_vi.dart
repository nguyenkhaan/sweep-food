// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppL10nVi extends AppL10n {
  AppL10nVi([String locale = 'vi']) : super(locale);

  @override
  String get mealWeekdaySettings => 'Chọn bữa theo từng thứ';

  @override
  String get mealScheduleOff => 'Bỏ qua theo lịch cá nhân';

  @override
  String get mealProjectedEnough =>
      'Đủ nguyên liệu chính sau khi giữ phần cho các bữa khác';

  @override
  String mealProjectedMissing(int count) {
    return 'Cần mua thêm $count nguyên liệu';
  }

  @override
  String get fridgeCaptureTitle => 'Chụp tủ lạnh';

  @override
  String get fridgeCaptureSubtitle =>
      'Chụp một ngăn tủ hoặc chọn ảnh có sẵn. Bạn duyệt từng món trước khi nhập kho.';

  @override
  String get fridgeCaptureMode => 'Tủ lạnh';

  @override
  String get fridgeCaptureGuide =>
      'Chụp ngang tầm một ngăn tủ, để từng món nhìn rõ trong khung.';

  @override
  String get fridgeCaptureBusy => 'Đang nhận diện nguyên liệu…';

  @override
  String get fridgeCaptureFailed => 'Chưa thể phân tích ảnh';

  @override
  String get fridgeServiceUnavailable => 'Nhận diện đang gián đoạn';

  @override
  String get fridgeServiceHint =>
      'Chưa thể kết nối dịch vụ nhận diện. Thử lại sau hoặc nhập nguyên liệu bằng tay.';

  @override
  String get fridgeNothingAdded => 'Ảnh này chưa làm thay đổi kho.';

  @override
  String get fridgeAiUnsure => 'AI chưa chắc · Kiểm tra tên';

  @override
  String get fridgeOpaque =>
      'Không nhìn thấy đồ trong hộp kín. Chạm để thêm tay.';

  @override
  String get fridgeCropTitle => 'Cắt ảnh';

  @override
  String get fridgeCropHelp => 'Kéo để di chuyển, chụm hai ngón để thu phóng.';

  @override
  String get fridgeCropSave => 'Dùng ảnh này';

  @override
  String get fridgeCropRemove => 'Bỏ ảnh';

  @override
  String get fridgeCropError => 'Không thể mở ảnh. Hãy thử chụp lại.';

  @override
  String get fridgeCropHint =>
      'Chạm vào ảnh từng món để chỉnh khung trước khi nhập kho.';

  @override
  String get fridgeCropReset => 'Đặt lại khung';

  @override
  String get fridgeCropZoom => 'Thu phóng';

  @override
  String get fridgeReviewIntro =>
      'Chọn những món muốn nhập kho. Chạm bút chì để sửa tên hoặc lượng thực có.';

  @override
  String get fridgeCaptureRetryHint =>
      'Kiểm tra kết nối rồi thử lại, hoặc nhập tay. Chưa có món nào được thêm vào kho.';

  @override
  String get availabilityRequired => 'Cần';

  @override
  String get availabilityPantry => 'Trong tủ';

  @override
  String get availabilityMissing => 'Thiếu';

  @override
  String get availabilityUnknown => 'Chưa xác định';

  @override
  String get dishVegetarianConflict => 'Món không phù hợp với chế độ ăn chay';

  @override
  String get availabilitySufficient => 'Đủ';

  @override
  String get availabilityShortage => 'Thiếu nguyên liệu';

  @override
  String get availabilityDemo => 'Dữ liệu minh họa — không phải tủ thực tế';

  @override
  String dishReadyCount(int ready, int total) {
    return 'Đủ $ready/$total nguyên liệu chính';
  }

  @override
  String dishStockOnHand(String amount) {
    return 'Có $amount';
  }

  @override
  String get dishStockAbsent => 'Chưa có';

  @override
  String dishSeasoningCount(int count) {
    return 'Gia vị & rau thơm ($count)';
  }

  @override
  String get appName => 'SweepFood';

  @override
  String get navHome => 'Trang chủ';

  @override
  String get navPantry => 'Kho';

  @override
  String get navSuggestions => 'Gợi ý';

  @override
  String get navShopping => 'Mua sắm';

  @override
  String get navProfile => 'Cá nhân';

  @override
  String get commonRetry => 'Thử lại';

  @override
  String get commonUndo => 'Hoàn tác';

  @override
  String get commonRecommended => 'Gợi ý';

  @override
  String get commonAllow => 'Cho phép';

  @override
  String get commonNotNow => 'Không phải bây giờ';

  @override
  String get commonCancel => 'Hủy';

  @override
  String get commonSave => 'Lưu';

  @override
  String get commonDone => 'Xong';

  @override
  String get commonClose => 'Đóng';

  @override
  String get commonDelete => 'Xoá';

  @override
  String get commonEdit => 'Sửa';

  @override
  String get commonContinue => 'Tiếp tục';

  @override
  String get commonSkip => 'Bỏ qua';

  @override
  String get tierEatSoon => 'Nhiệt độ phòng';

  @override
  String get tierEatSoonShort => 'Nhiệt độ phòng';

  @override
  String leftoverLimit(String count) {
    return 'Đã nấu $count phần. Chỉ lưu số phần còn lại.';
  }

  @override
  String get cookedOnly => 'Đã nấu';

  @override
  String get tierFridge => 'Ngăn mát';

  @override
  String get tierFreezer => 'Ngăn đông';

  @override
  String get tierPantryShelf => 'Kệ đồ khô';

  @override
  String get pantrySortPriority => 'Cận hạn';

  @override
  String get pantrySortName => 'Tên A–Z';

  @override
  String get pantrySortRecent => 'Mới thêm';

  @override
  String get pantrySourceLabelScan => 'Quét tem nhãn';

  @override
  String get pantrySourceReceiptScan => 'Quét hóa đơn';

  @override
  String get pantrySourceVoice => 'Nhập bằng giọng nói';

  @override
  String get pantrySourceManual => 'Nhập tay';

  @override
  String get pantrySourceCooked => 'Thức ăn đã nấu';

  @override
  String get cookModeExact => 'Dùng đúng định lượng';

  @override
  String get cookModeExactDesc => 'Trừ kho theo công thức';

  @override
  String get cookModeHalf => 'Dùng một nửa';

  @override
  String get cookModeHalfDesc => 'Trừ 50% lượng dự kiến';

  @override
  String get cookModeAll => 'Dùng hết những gì đang có';

  @override
  String get cookModeAllDesc => 'Đưa các nguyên liệu này về 0';

  @override
  String get cookModeCustom => 'Tự điều chỉnh';

  @override
  String get cookModeCustomDesc => 'Chỉnh từng nguyên liệu';

  @override
  String get mealSlotBreakfast => 'Sáng';

  @override
  String get mealSlotLunch => 'Trưa';

  @override
  String get mealSlotDinner => 'Tối';

  @override
  String get mealSlotSnack => 'Ăn vặt';

  @override
  String get mealTypeBreakfast => 'Bữa sáng';

  @override
  String get mealTypeLunch => 'Bữa trưa';

  @override
  String get mealTypeDinner => 'Bữa tối';

  @override
  String get reportPeriodWeek => 'Tuần này';

  @override
  String get reportPeriodMonth => 'Tháng này';

  @override
  String get dietBalanced => 'Cân bằng';

  @override
  String get dietBalancedDesc => 'Đủ nhóm chất, không thiên lệch';

  @override
  String get dietHighProtein => 'Nhiều protein';

  @override
  String get dietHighProteinDesc => 'Ưu tiên thịt, cá, trứng, đậu';

  @override
  String get dietLowCalorie => 'Ít năng lượng';

  @override
  String get dietLowCalorieDesc => 'Ưu tiên món dưới 400 kcal / khẩu phần';

  @override
  String get dietMoreVeg => 'Nhiều rau';

  @override
  String get dietMoreVegDesc => 'Ưu tiên món giàu rau củ, chất xơ';

  @override
  String get macroEnergy => 'Năng lượng';

  @override
  String get macroProtein => 'Đạm';

  @override
  String get macroCarb => 'Tinh bột';

  @override
  String get macroFat => 'Chất béo';

  @override
  String macroKcal(int kcal) {
    return '$kcal kcal';
  }

  @override
  String macroGrams(int grams) {
    return '${grams}g';
  }

  @override
  String get scoreBadgeLabel => 'ĐIỂM GỢI Ý';

  @override
  String get confidenceNeedsReview => 'Cần kiểm tra';

  @override
  String get wastePillPeriodThisMonth => 'tháng này';

  @override
  String wastePillCount(int count) {
    return '$count nguyên liệu';
  }

  @override
  String wastePillUsedBeforeExpiry(String period) {
    return '\nđã dùng trước hạn $period';
  }

  @override
  String wastePillUsedBeforeExpiryWithKg(String period, String kg) {
    return '\nđã dùng trước hạn $period · ≈ $kg kg tránh bỏ phí';
  }

  @override
  String get expiryNone => 'Không có hạn';

  @override
  String expiryOverdueDays(int days) {
    return 'Quá hạn $days ngày';
  }

  @override
  String get expiryToday => 'Hôm nay';

  @override
  String expiryInDays(int days) {
    return 'Còn $days ngày';
  }

  @override
  String expiryInMonths(int months) {
    return 'Còn $months tháng';
  }

  @override
  String expiryInYears(int years) {
    return 'Còn $years năm';
  }

  @override
  String get failNetwork => 'Không có kết nối mạng. Kiểm tra lại và thử lại.';

  @override
  String get failTimeout => 'Máy chủ phản hồi quá lâu. Vui lòng thử lại.';

  @override
  String get failUnauthorized =>
      'Thông tin đăng nhập không hợp lệ. Đăng nhập lại nhé.';

  @override
  String get failForbidden => 'Bạn không có quyền thực hiện thao tác này.';

  @override
  String get failQuota => 'Bạn đã dùng hết lượt cho tính năng này trong tháng.';

  @override
  String get failParse => 'Dữ liệu trả về không đúng định dạng.';

  @override
  String get failUnknown => 'Đã xảy ra lỗi không mong muốn.';

  @override
  String get failUnsupportedIngredient => 'Thực phẩm này app chưa hỗ trợ';

  @override
  String get ingredientUnsupportedRetry =>
      'Thực phẩm này app chưa hỗ trợ, thử lại sau';

  @override
  String get scanRemoveUnsupportedHint =>
      'Bỏ các thực phẩm chưa hỗ trợ để tiếp tục';

  @override
  String get permCameraTitle => 'Cho phép dùng máy ảnh';

  @override
  String get permMicTitle => 'Cho phép dùng micro';

  @override
  String get permCameraDesc =>
      'SweepFood cần máy ảnh để quét tem nhãn và hóa đơn. Ảnh chỉ dùng để trích xuất thông tin nguyên liệu, không lưu lại nếu bạn không xác nhận.';

  @override
  String get permMicDesc =>
      'SweepFood cần micro để nhận diện giọng nói khi bạn đọc danh sách nguyên liệu. Âm thanh chỉ được xử lý để bóc tách thông tin.';

  @override
  String get permCameraSettingsHint =>
      'Hãy bật quyền Máy ảnh trong Cài đặt để quét.';

  @override
  String get permMicSettingsHint => 'Hãy bật quyền Micro trong Cài đặt để nói.';

  @override
  String get permCameraRetryHint =>
      'Chưa cấp quyền Máy ảnh — hãy thử lại và chọn \"Cho phép\".';

  @override
  String get permMicRetryHint =>
      'Chưa cấp quyền Micro — hãy thử lại và chọn \"Cho phép\".';

  @override
  String get permOpenSettings => 'Mở Cài đặt';

  @override
  String get permFinePrint => 'Bạn có thể đổi trong Cài đặt bất cứ lúc nào.';

  @override
  String get commonConfirm => 'Xác nhận';

  @override
  String get commonBuyShort => '+ Mua';

  @override
  String get cookUpdateFailed => 'Không cập nhật được kho. Thử lại.';

  @override
  String cookConfirmTitle(String name) {
    return 'Bạn đã nấu “$name”?';
  }

  @override
  String get cookConfirmSubtitle =>
      'Bên dưới là lượng theo công thức. Chọn lượng thực tế đã dùng để trừ kho.';

  @override
  String cookExactWithServings(num servings) {
    final intl.NumberFormat servingsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String servingsString = servingsNumberFormat.format(servings);

    return 'Trừ kho theo công thức ($servingsString phần)';
  }

  @override
  String get customUsageTitle => 'Điều chỉnh lượng đã dùng';

  @override
  String get cookPartialStockNotice =>
      'Kho chưa đủ theo công thức. Chọn lượng thực tế đã dùng; nguyên liệu không có trong kho sẽ không bị trừ.';

  @override
  String get cookNoTrackedStock =>
      'Không có lô nguyên liệu phù hợp trong kho. Xác nhận chỉ ghi nhận món đã nấu, không trừ kho.';

  @override
  String get cookPreviewUnavailable =>
      'Không tải được nguyên liệu để cập nhật kho. Hãy thử lại.';

  @override
  String get leftoverTitle => 'Còn dư món ăn?';

  @override
  String get leftoverSubtitle =>
      'Lưu món đã nấu vào ngăn mát và chọn hạn dùng.';

  @override
  String get leftoverServingsLabel => 'Số khẩu phần còn';

  @override
  String servingsCount(int count) {
    return '$count phần';
  }

  @override
  String get leftoverReminderLabel => 'Hạn dùng dự kiến';

  @override
  String leftoverReminderInDays(int days) {
    return 'Sau $days ngày';
  }

  @override
  String get leftoverSafetyNote =>
      'Thức ăn đã nấu nên dùng trong 1–2 ngày. Kiểm tra mùi và trạng thái trước khi ăn.';

  @override
  String get leftoverSaveCta => 'Lưu phần thừa';

  @override
  String get leftoverSaved => 'Đã lưu phần thừa vào kho';

  @override
  String get leftoverSaveFailed => 'Không lưu được. Thử lại.';

  @override
  String get cookResultTitle => 'Đã cập nhật kho';

  @override
  String get cookResultSaveLeftovers => 'Lưu phần ăn thừa';

  @override
  String get cookResultViewPantry => 'Xem kho';

  @override
  String cookResultWasteKgSuffix(String kg) {
    return ' · $kg thực phẩm';
  }

  @override
  String get cookResultUsedNearExpiryPrefix => 'Bạn vừa tận dụng ';

  @override
  String cookResultUsedNearExpiryCount(int count) {
    return '$count nguyên liệu cận hạn';
  }

  @override
  String get cookResultChangesHeader => 'THAY ĐỔI TRONG KHO';

  @override
  String cookResultLowStock(String names) {
    return '$names sắp hết';
  }

  @override
  String get commonNotChosen => 'Chưa chọn';

  @override
  String daysCount(int days) {
    return '$days ngày';
  }

  @override
  String daysApprox(int days) {
    return '~$days ngày';
  }

  @override
  String get tierAll => 'Tất cả';

  @override
  String get pantryTitle => 'Kho thực phẩm';

  @override
  String pantrySortPrefix(String label) {
    return 'Sắp xếp: $label';
  }

  @override
  String get pantryAddIngredient => 'Thêm nguyên liệu';

  @override
  String get pantrySearchHint => 'Tìm trong tủ bếp…';

  @override
  String get pantryNoResults => 'Không có kết quả';

  @override
  String get pantryNoResultsBody => 'Thử đổi bộ lọc hoặc từ khóa khác.';

  @override
  String get pantryEmptyTitle => 'Tủ bếp đang trống';

  @override
  String get pantryEmptyBody => 'Thêm nguyên liệu đầu tiên để nhận gợi ý món.';

  @override
  String get pantrySectionNear => 'Cần dùng sớm';

  @override
  String get pantrySectionAll => 'Tất cả';

  @override
  String get pantrySectionRest => 'Còn hạn';

  @override
  String pantryConsumedAll(String name) {
    return 'Đã dùng hết $name';
  }

  @override
  String get pantryUpdateFailed => 'Không cập nhật được. Thử lại.';

  @override
  String get pantryDeleteTitle => 'Xóa nguyên liệu?';

  @override
  String pantryDeleteBody(String name) {
    return '“$name” sẽ bị xóa khỏi kho.';
  }

  @override
  String pantryDeleted(String name) {
    return 'Đã xóa $name';
  }

  @override
  String get pantryDeleteFailed => 'Không xóa được. Thử lại.';

  @override
  String get pantryNotFoundTitle => 'Không tìm thấy nguyên liệu';

  @override
  String get pantryNotFoundBody =>
      'Có thể nó đã được dùng hết hoặc đã xóa khỏi kho.';

  @override
  String get pantryDeleteMenu => 'Xóa khỏi kho';

  @override
  String get pantryStatQuantity => 'Số lượng';

  @override
  String get pantryStatExpiry => 'Hạn dùng';

  @override
  String get pantryStatPrice => 'Giá';

  @override
  String get pantryStatStorage => 'Bảo quản';

  @override
  String get pantryFindDishes => 'Tìm món nấu từ nguyên liệu này';

  @override
  String get pantryDetailLocation => 'Vị trí bảo quản';

  @override
  String get pantryDetailAdded => 'Ngày thêm';

  @override
  String get pantryDetailPacked => 'Ngày đóng gói / mua';

  @override
  String get pantryDetailSource => 'Nguồn nhập';

  @override
  String get pantryDetailShelfRef => 'Bảo quản tham khảo';

  @override
  String get pantryDetailCardTitle => 'Chi tiết';

  @override
  String get pantryAdjust => 'Điều chỉnh';

  @override
  String get pantryConsumeAll => 'Đã dùng hết';

  @override
  String pantryItemUpdated(String name) {
    return 'Đã cập nhật $name';
  }

  @override
  String pantryItemAdded(String name) {
    return 'Đã thêm $name vào kho';
  }

  @override
  String get pantrySaveFailed => 'Không lưu được. Kiểm tra lại thông tin.';

  @override
  String get pantryEditTitle => 'Sửa nguyên liệu';

  @override
  String get pantryAddTitle => 'Thêm nguyên liệu';

  @override
  String get pantryFieldName => 'Tên nguyên liệu';

  @override
  String get pantryFieldNameHint => 'VD: Cà chua bi';

  @override
  String get pantryFieldCategory => 'Nhóm thực phẩm';

  @override
  String get pantryFieldCategoryHint => 'VD: Rau củ';

  @override
  String get pantryFieldCategoryAuto =>
      'Tự động nhận diện khi thực phẩm được hỗ trợ';

  @override
  String get pantryFieldStorage => 'Nơi bảo quản';

  @override
  String get pantryFieldExpiry => 'Hạn sử dụng';

  @override
  String get pantryFieldPrice => 'Giá (tùy chọn)';

  @override
  String get pantrySaveChanges => 'Lưu thay đổi';

  @override
  String get pantryAddToPantry => 'Thêm vào kho';

  @override
  String adjustQtyTitle(String name) {
    return 'Cập nhật số lượng — $name';
  }

  @override
  String adjustQtySubtitle(String qty, String tier) {
    return 'Hiện có: $qty · $tier';
  }

  @override
  String get adjustQtyPartial => 'Dùng một phần';

  @override
  String get adjustQtyAll => 'Dùng hết';

  @override
  String get adjustQtyRemaining => 'Còn lại sau khi dùng';

  @override
  String get onbDietTitle => 'Bạn muốn ăn theo hướng nào?';

  @override
  String get onbDietSubtitle =>
      'Dùng để xếp hạng gợi ý món. Có thể đổi bất cứ lúc nào trong Cài đặt.';

  @override
  String get onbLater => 'Để sau';

  @override
  String get onbMethodScan => 'Quét';

  @override
  String get onbMethodVoice => 'Nói';

  @override
  String get onbMethodManual => 'Nhập tay';

  @override
  String get onbPantryTitle => 'Thêm nguyên liệu chỉ trong vài giây';

  @override
  String get onbPantryBody =>
      'Quét tem nhãn hoặc hóa đơn để lấy sẵn tên, khối lượng, hạn dùng. Bận tay thì đọc bằng giọng nói. Không có bao bì thì nhập tay thật nhanh.';

  @override
  String get onbPantryCta => 'Thêm nguyên liệu đầu tiên';

  @override
  String get suggestionsTitle => 'Gợi ý cho bạn';

  @override
  String get suggestionsEmptyTitle => 'Chưa đủ nguyên liệu để gợi ý';

  @override
  String get suggestionsEmptyBody =>
      'Thêm vài nguyên liệu vào kho để nhận 3–5 gợi ý món.';

  @override
  String suggestionsCaption(int count) {
    return '$count món hợp nhất với tủ bếp hiện tại · ưu tiên đồ cận hạn';
  }

  @override
  String suggestionsFilteredCaption(int visible, int total, String filter) {
    String _temp0 = intl.Intl.selectLogic(filter, {
      'readyToCook': 'đủ nấu ngay',
      'nearExpiry': 'dùng đồ cận hạn',
      'quick': 'nấu trong ≤ 20 phút',
      'other': 'phù hợp',
    });
    return '$visible/$total món $_temp0';
  }

  @override
  String get suggestionsWhyScore => 'Vì sao điểm này?';

  @override
  String chipUseNearExpiry(int count) {
    return 'Dùng $count đồ cận hạn';
  }

  @override
  String chipAvailable(int percent) {
    return 'Có sẵn $percent%';
  }

  @override
  String chipToBuy(int count) {
    return 'Ước tính thiếu $count';
  }

  @override
  String get chipNoBuy => 'Không cần mua';

  @override
  String scoreSheetTitle(String name, int score) {
    return 'Vì sao “$name” đạt $score điểm?';
  }

  @override
  String get scoreFormula => 'Điểm = 0.4·E + 0.3·A + 0.2·P + 0.1·U';

  @override
  String get scoreCompE => 'Dùng đồ cận hạn';

  @override
  String get scoreCompA => 'Tỉ lệ nguyên liệu có sẵn';

  @override
  String get scoreCompP => 'Hợp khẩu phần và sở thích';

  @override
  String get scoreCompU => 'Ít phải mua thêm';

  @override
  String get scoreReasonENone => 'Không dùng nguyên liệu cận hạn nào';

  @override
  String scoreReasonE(int count, String list) {
    return 'Dùng $count nguyên liệu cận hạn: $list';
  }

  @override
  String scoreReasonA(int percent) {
    return '$percent% nguyên liệu đã có trong tủ bếp';
  }

  @override
  String scoreReasonP(int servings, int kcal, int minutes) {
    return '$servings khẩu phần · $kcal kcal · $minutes phút';
  }

  @override
  String get scoreReasonUNone => 'Không phải mua thêm nguyên liệu nào';

  @override
  String scoreReasonU(int count) {
    return 'Chỉ cần mua thêm $count nguyên liệu';
  }

  @override
  String get dishDetailTitle => 'Chi tiết món';

  @override
  String dishIngredientsWithServings(int servings) {
    return 'Nguyên liệu · $servings phần';
  }

  @override
  String get dishSeasonings => 'Gia vị';

  @override
  String get dishHowTo => 'Cách làm';

  @override
  String get dishServingsLabel => 'Khẩu phần';

  @override
  String get dishCookedThis => 'Đã nấu món này';

  @override
  String get cartCovered => 'Giỏ đã đủ lượng cần mua cho khẩu phần này.';

  @override
  String get cartPartial => 'Giỏ đã có một phần. Chỉ bổ sung lượng còn thiếu.';

  @override
  String get cartSaving => 'Đang thêm vào giỏ…';

  @override
  String get cartOpen => 'Xem giỏ';

  @override
  String get cartChecking => 'Đang kiểm tra giỏ…';

  @override
  String get cartCheckFailed =>
      'Chưa xác nhận được giỏ. Bạn có thể thử lại mà không thêm trùng.';

  @override
  String cartTopUp(int count) {
    return 'Bổ sung $count món vào giỏ';
  }

  @override
  String dishAddMissing(int count) {
    return 'Thêm $count món thiếu vào giỏ';
  }

  @override
  String get checklistNearExpiry => 'cận hạn';

  @override
  String get checklistToBuy => 'cần mua';

  @override
  String get macroEstimateNote =>
      'Ước tính theo 1 khẩu phần · nguồn Viện Dinh dưỡng Quốc gia';

  @override
  String get macroCatalogEstimateNote =>
      'Ước tính cho 1 khẩu phần theo công thức. Năng lượng thực tế có thể thay đổi theo định lượng.';

  @override
  String get macroMissingBreakdown =>
      'Có số liệu năng lượng, nhưng chưa đủ dữ liệu để chia theo đạm, tinh bột và chất béo.';

  @override
  String get macroUnavailable =>
      'Chưa có dữ liệu để ước tính năng lượng của món này.';

  @override
  String ingredientCount(int count) {
    return '$count nguyên liệu';
  }

  @override
  String get seeAll => 'Xem tất cả';

  @override
  String get greetingMorning => 'Chào buổi sáng';

  @override
  String get greetingNoon => 'Chào buổi trưa';

  @override
  String get greetingAfternoon => 'Chào buổi chiều';

  @override
  String get greetingEvening => 'Chào buổi tối';

  @override
  String get homeWhatToEat => 'Hôm nay ăn gì?';

  @override
  String get homePantryTitle => 'Trong kho';

  @override
  String get homeMealCooked => 'Đã nấu';

  @override
  String homeMealStockPercent(int percent) {
    return 'Đủ $percent% nguyên liệu chính';
  }

  @override
  String get suggestionNoRescue => 'Món này không dùng lô nào sắp hạn.';

  @override
  String get homeEmptyTitle => 'Kho của bạn đang trống';

  @override
  String get homeEmptyBody =>
      'Thêm vài nguyên liệu để nhận gợi ý món và nhắc hạn sử dụng.';

  @override
  String get homeAddFirst => 'Thêm nguyên liệu đầu tiên';

  @override
  String get homeTileSuggestDish => 'Gợi ý món';

  @override
  String homeSuggestionCount(int count) {
    return '$count món phù hợp';
  }

  @override
  String get homeSuggestFallback => 'Món hợp tủ bếp';

  @override
  String get homeQuickAdd => 'Thêm nhanh';

  @override
  String get homeQuickAddSub => 'Tem · Hóa đơn · Giọng nói';

  @override
  String get homeUseSoon => 'Cần dùng sớm';

  @override
  String get homeNoNearExpiry =>
      'Không có nguyên liệu nào cận hạn. Tủ bếp của bạn rất tươi tốt!';

  @override
  String get homeSuggestionsLoadFail =>
      'Chưa tải được gợi ý. Kéo xuống để làm mới.';

  @override
  String get wdMon => 'T2';

  @override
  String get wdTue => 'T3';

  @override
  String get wdWed => 'T4';

  @override
  String get wdThu => 'T5';

  @override
  String get wdFri => 'T6';

  @override
  String get wdSat => 'T7';

  @override
  String get wdSun => 'CN';

  @override
  String get mealPlanTitle => 'Thực đơn tuần';

  @override
  String get mealPlanGenerateShopping => 'Tạo danh sách mua sắm';

  @override
  String get mealPlanProposalButton => 'Đề xuất thực đơn tuần';

  @override
  String get mealPlanProposalTitle => 'Thực đơn đề xuất';

  @override
  String get mealPlanProposalReview =>
      'Kiểm tra trước khi xác nhận. Các bữa đã có món sẽ không bị thay thế.';

  @override
  String get mealPlanProposalInfeasible =>
      'Không tìm được thực đơn đáp ứng các điều kiện. Một số yêu cầu dị ứng hoặc sức khỏe có thể chưa đủ dữ liệu để xác minh.';

  @override
  String get mealPlanCatalogBlocked =>
      'Chưa thể thêm vì dữ liệu công thức chưa đầy đủ hoặc chưa được xác minh.';

  @override
  String get mealPlanProfileBlocked =>
      'Chưa thể thêm theo các hạn chế trong hồ sơ ăn uống.';

  @override
  String get mealPlanProposalUnknown =>
      'Chưa thể tạo đề xuất lúc này. Hãy thử lại.';

  @override
  String get mealPlanProposalWarnings =>
      'Một số dữ liệu chưa đủ để đánh giá. Hãy kiểm tra kỹ trước khi xác nhận.';

  @override
  String get mealPlanProposalConfirm => 'Xác nhận thực đơn';

  @override
  String get mealPlanPickDish => 'Chọn món';

  @override
  String get mealPlanPickDishSub =>
      'Chọn từ gợi ý theo kho hoặc tìm trong thư viện món.';

  @override
  String get dishLibrary => 'Thư viện món';

  @override
  String get dishLibrarySuggestions => 'Gợi ý AI';

  @override
  String get dishLibrarySearch => 'Tìm theo tên món';

  @override
  String get dishLibraryMain => 'Món chính';

  @override
  String get dishLibrarySoup => 'Canh';

  @override
  String get dishLibraryStarter => 'Khai vị / Gỏi';

  @override
  String get dishLibrarySnack => 'Ăn vặt';

  @override
  String get dishLibraryEmpty => 'Không có món nào khớp với lựa chọn này.';

  @override
  String get dishLibraryClear => 'Xóa bộ lọc và từ khóa';

  @override
  String dishLibraryPage(int page, int pages) {
    return 'Trang $page/$pages';
  }

  @override
  String get mealSlotChosen => 'Món đã chọn';

  @override
  String get mealSlotAdd => '+ Thêm';

  @override
  String get reportsTitle => 'Chống lãng phí';

  @override
  String get reportsEmptyTitle => 'Chưa có dữ liệu';

  @override
  String get reportsEmptyBody =>
      'Nấu vài món dùng nguyên liệu cận hạn để xem bạn tiết kiệm được bao nhiêu.';

  @override
  String get reportsWeeklyCard => 'Nguyên liệu cứu được theo tuần';

  @override
  String get reportsByCategoryCard => 'Theo nhóm thực phẩm';

  @override
  String reportsHeroPeriod(String period) {
    return '$period · nguyên liệu dùng trước hạn';
  }

  @override
  String reportsHeroDetail(String kg, int dishes) {
    return '≈ $kg thực phẩm tránh bị bỏ phí · $dishes món đã nấu';
  }

  @override
  String get prefsTitle => 'Tùy chọn';

  @override
  String get prefsGroupMeal => 'Bữa ăn';

  @override
  String get prefsDietary => 'Ưu tiên dinh dưỡng';

  @override
  String get prefsUnit => 'Đơn vị đo mặc định';

  @override
  String get prefsCurrency => 'Tiền tệ hiển thị';

  @override
  String get prefsCurrencyValue => 'VND (đ)';

  @override
  String get prefsGroupAppearance => 'Giao diện';

  @override
  String get prefsLanguage => 'Ngôn ngữ';

  @override
  String get langVi => 'Tiếng Việt';

  @override
  String get langEn => 'English';

  @override
  String get prefsTheme => 'Chủ đề';

  @override
  String get themeLight => 'Sáng';

  @override
  String get themeDark => 'Tối';

  @override
  String get themeSystem => 'Theo hệ thống';

  @override
  String get catVegetables => 'Rau củ';

  @override
  String get catMeatSeafood => 'Thịt và Hải sản';

  @override
  String get catSpices => 'Gia vị';

  @override
  String get catDairyEgg => 'Trứng và Sữa';

  @override
  String get catDryGoods => 'Đồ khô';

  @override
  String get catOther => 'Khác';

  @override
  String scanSaveError(String error) {
    return 'Lỗi lưu nguyên liệu: $error';
  }

  @override
  String scanAddedToPantry(String name) {
    return 'Đã thêm $name vào kho!';
  }

  @override
  String scanAddedCountToPantry(int count) {
    return 'Đã thêm $count nguyên liệu vào kho!';
  }

  @override
  String get scanNoName => 'Chưa rõ tên';

  @override
  String get scanNeedsCheckShort => 'Kiểm tra';

  @override
  String get scanAddRow => 'Thêm dòng';

  @override
  String get chooserScanOcr => 'Quét tem / Hóa đơn';

  @override
  String get chooserScanOcrSub => 'Chụp nhãn cân hoặc hóa đơn mua sắm';

  @override
  String get chooserScanBarcode => 'Quét mã vạch';

  @override
  String get chooserScanBarcodeSub => 'Quét barcode trên bao bì đóng gói';

  @override
  String get chooserScanLabel => 'Quét tem nhãn';

  @override
  String get chooserScanLabelSub => 'Chụp nhãn cân trên sản phẩm đóng gói';

  @override
  String get chooserScanReceipt => 'Quét hóa đơn';

  @override
  String get chooserScanReceiptSub => 'Chụp hóa đơn, thêm nhiều mục một lúc';

  @override
  String get chooserVoice => 'Nói';

  @override
  String get chooserVoiceSub => 'Đọc tên nguyên liệu và số lượng';

  @override
  String get chooserManual => 'Nhập tay';

  @override
  String get chooserManualSub => 'Tự chọn từ danh mục nguyên liệu';

  @override
  String get camModeLabel => 'Tem nhãn';

  @override
  String get camModeReceipt => 'Hóa đơn';

  @override
  String get camModeBarcode => 'Mã vạch';

  @override
  String camScanTitle(String kind) {
    return 'Quét $kind';
  }

  @override
  String get camNoCamera => 'Thiết bị không có máy ảnh.';

  @override
  String camOpenError(String error) {
    return 'Không mở được máy ảnh: $error';
  }

  @override
  String get camNoFlash => 'Đèn flash không khả dụng trên thiết bị này.';

  @override
  String camShootError(String error) {
    return 'Không chụp được: $error';
  }

  @override
  String camGalleryError(String error) {
    return 'Không mở được thư viện ảnh: $error';
  }

  @override
  String get camReading => 'Đang đọc thông tin…';

  @override
  String get camCaptured => 'Đã chụp ảnh';

  @override
  String get camOpening => 'Đang mở máy ảnh…';

  @override
  String get camGuideLabel => 'Đưa nhãn cân vào khung, giữ máy thẳng';

  @override
  String get camGuideReceipt => 'Đưa toàn bộ hóa đơn vào khung';

  @override
  String get camGuideBarcode => 'Đưa mã vạch vào giữa khung, giữ máy thẳng';

  @override
  String get camPermissionNeeded => 'Cần quyền máy ảnh để quét trực tiếp.';

  @override
  String get camGrantPermission => 'Cấp quyền máy ảnh';

  @override
  String get camUseGallery => 'Dùng ảnh có sẵn';

  @override
  String get reviewLabelTitle => 'Kiểm tra thông tin';

  @override
  String reviewFieldsRead(int count) {
    return 'Đã đọc được $count trường. Kiểm tra lại trường được đánh dấu trước khi lưu.';
  }

  @override
  String get reviewNetWeight => 'Khối lượng tịnh';

  @override
  String get reviewPackedDate => 'Ngày đóng gói';

  @override
  String get reviewStorageTier => 'Tầng bảo quản';

  @override
  String get reviewCategory => 'Danh mục';

  @override
  String get reviewNameHint => 'Nhập tên nguyên liệu';

  @override
  String get reviewUnit => 'Đơn vị';

  @override
  String get reviewPurchasePrice => 'Giá mua (VNĐ)';

  @override
  String get reviewPriceHint => 'Ví dụ: 18000';

  @override
  String get reviewPickCategory => 'Chọn danh mục';

  @override
  String get reviewLabelPhoto => 'Ảnh tem nhãn';

  @override
  String get reviewBarcodePhoto => 'Ảnh mã vạch';

  @override
  String get reviewRetake => 'Chụp lại';

  @override
  String reviewReceiptTitle(int count) {
    return 'Hóa đơn — $count mục';
  }

  @override
  String get reviewReceiptPartialTitle => 'Chưa tách được nguyên liệu';

  @override
  String get reviewReceiptPartialBody =>
      'AI đã xử lý ảnh nhưng chưa tạo được danh sách nguyên liệu. Bạn có thể chụp lại rõ hơn hoặc nhập tay.';

  @override
  String get reviewReceiptRawText => 'Nội dung AI đọc được';

  @override
  String reviewSelectedOf(int count) {
    return ' / $count mục được chọn';
  }

  @override
  String get reviewDeselectAll => 'Bỏ chọn tất cả';

  @override
  String get reviewSelectAll => 'Chọn tất cả';

  @override
  String reviewAddCount(int count) {
    return 'Thêm $count mục vào kho';
  }

  @override
  String get reviewPickAtLeastOne => 'Chọn ít nhất 1 mục';

  @override
  String get reviewEditItem => 'Chỉnh sửa nguyên liệu';

  @override
  String get reviewRemoveItem => 'Xóa mục này';

  @override
  String get voiceCaptureTitle => 'Nói để thêm';

  @override
  String get voiceCapturePrompt => 'Đọc tên nguyên liệu và số lượng';

  @override
  String get voiceCaptureExample =>
      'VD: “2 lạng thịt bò, 1 bó cải bó xôi, 3 quả trứng”';

  @override
  String get voiceListening => 'Đang nghe…';

  @override
  String get voiceMicOff => 'Chưa bật được micro — cứ đọc rồi kiểm tra';

  @override
  String get voiceStopReview => 'Dừng và Kiểm tra';

  @override
  String get voiceReviewTitle => 'Kiểm tra kết quả';

  @override
  String get voiceRerecord => 'Ghi lại';

  @override
  String voiceParsedCount(int count) {
    return 'Đã bóc tách $count nguyên liệu';
  }

  @override
  String voiceAddCount(int count) {
    return 'Thêm $count nguyên liệu';
  }

  @override
  String get scanFailLabelTitle => 'Không đọc được nhãn';

  @override
  String get scanFailReceiptTitle => 'Không đọc được hóa đơn';

  @override
  String get scanFailVoiceTitle => 'Không nghe rõ';

  @override
  String get scanFailVoiceReason1 => 'Môi trường quá ồn';

  @override
  String get scanFailVoiceReason2 => 'Nói quá nhanh hoặc quá nhỏ';

  @override
  String get scanFailVoiceReason3 => 'Micro bị che';

  @override
  String get scanFailImgReason1 => 'Ảnh bị mờ hoặc chụp nghiêng';

  @override
  String get scanFailImgReason2 => 'Nhãn bị rách hoặc phai mực';

  @override
  String get scanFailImgReason3 => 'Thiếu sáng khi chụp';

  @override
  String get scanFailRerecord => 'Thu lại';

  @override
  String featureComingInMilestone(String milestone) {
    return 'Sẽ hiện thực ở $milestone';
  }

  @override
  String get authSignIn => 'Đăng nhập';

  @override
  String get authSignUp => 'Đăng ký';

  @override
  String get authCreateAccount => 'Tạo tài khoản';

  @override
  String get authEmail => 'Email';

  @override
  String get authPassword => 'Mật khẩu';

  @override
  String get authFullName => 'Họ và tên';

  @override
  String get authFullNameHint => 'Nguyễn Văn A';

  @override
  String get authPasswordHint => 'Ít nhất 8 ký tự';

  @override
  String get authForgotQ => 'Quên mật khẩu?';

  @override
  String get authForgotTitle => 'Quên mật khẩu';

  @override
  String get authInvalidEmail => 'Email không hợp lệ';

  @override
  String get authEnterPassword => 'Nhập mật khẩu';

  @override
  String get authEnterName => 'Nhập họ và tên';

  @override
  String get authPasswordTooShort => 'Ít nhất 8 ký tự';

  @override
  String get authPhone => 'Số điện thoại';

  @override
  String get authInvalidPhone => 'Số điện thoại không hợp lệ';

  @override
  String get authOtpTitle => 'Nhập mã xác thực';

  @override
  String authOtpSubtitle(String email) {
    return 'Mã gồm 6 chữ số đã được gửi tới email $email.';
  }

  @override
  String get authOtpLabel => 'Mã xác thực';

  @override
  String get authOtpInvalid => 'Mã gồm 6 chữ số';

  @override
  String get authOtpConfirm => 'Xác nhận';

  @override
  String get authOtpResendCta => 'Gửi lại mã';

  @override
  String get authOtpWait =>
      'Hãy dùng mã vừa nhận hoặc đợi một chút rồi gửi lại.';

  @override
  String get authOtpResent => 'Đã gửi lại mã.';

  @override
  String get authOtpMissingArgs => 'Thiếu thông tin. Quay lại và thử lại.';

  @override
  String get welcomeSlide1Title => 'Biến nguyên liệu đang có thành bữa ăn';

  @override
  String get welcomeSlide1Body =>
      'SweepFood theo dõi hạn dùng và luôn đẩy những món cần dùng sớm lên đầu.';

  @override
  String get welcomeSlide2Title => 'Gợi ý món hợp tủ bếp của bạn';

  @override
  String get welcomeSlide2Body =>
      '3–5 món mỗi lần, chấm điểm theo nguyên liệu sẵn có và đồ sắp hết hạn.';

  @override
  String get welcomeSlide3Title => 'Nấu hết đồ, bớt lãng phí';

  @override
  String get welcomeSlide3Body =>
      'Xem bạn đã dùng kịp bao nhiêu nguyên liệu trước hạn — tính bằng kg tránh bỏ phí.';

  @override
  String get welcomeStart => 'Bắt đầu';

  @override
  String get welcomeHaveAccount => 'Đã có tài khoản? Đăng nhập';

  @override
  String get loginSubtitle => 'Tiếp tục quản lý tủ bếp của bạn';

  @override
  String get loginNoAccount => 'Chưa có tài khoản? ';

  @override
  String get loginFailed => 'Đăng nhập không thành công. Thử lại nhé.';

  @override
  String get registerSubtitle => 'Bắt đầu tiết kiệm thực phẩm cùng SweepFood';

  @override
  String get registerHaveAccount => 'Đã có tài khoản? ';

  @override
  String get registerVerifyOriginalEmail =>
      'Hãy xác minh bằng email đã đăng ký trước khi đổi email. Nếu không còn truy cập được, hãy liên hệ hỗ trợ.';

  @override
  String get registerMissingEmail =>
      'Tài khoản này chưa có email. Hãy liên hệ hỗ trợ để xác minh quyền sở hữu.';

  @override
  String get registerDuplicate => 'Số điện thoại hoặc email đã được đăng ký.';

  @override
  String get registerNeedTerms => 'Cần đồng ý với Điều khoản để tiếp tục.';

  @override
  String get termsPrefix => 'Tôi đồng ý với ';

  @override
  String get termsOfUse => 'Điều khoản sử dụng';

  @override
  String get termsAnd => ' và ';

  @override
  String get termsPrivacy => 'Chính sách bảo mật';

  @override
  String get forgotSubtitle =>
      'Nhập số điện thoại tài khoản, chúng tôi sẽ gửi mã đặt lại mật khẩu.';

  @override
  String get forgotSendLink => 'Gửi liên kết';

  @override
  String get forgotSendCode => 'Gửi mã';

  @override
  String get forgotBackToLogin => 'Quay lại đăng nhập';

  @override
  String get resetPasswordTitle => 'Đặt lại mật khẩu';

  @override
  String resetPasswordSubtitle(String phone) {
    return 'Nhập mã đã gửi tới $phone và mật khẩu mới.';
  }

  @override
  String get resetPasswordNewLabel => 'Mật khẩu mới';

  @override
  String get resetPasswordCta => 'Đặt lại mật khẩu';

  @override
  String get resetPasswordDone => 'Đã đặt lại mật khẩu. Đăng nhập lại nhé.';

  @override
  String forgotSentTo(String email) {
    return 'Đã gửi tới $email';
  }

  @override
  String get forgotCheckInbox =>
      'Kiểm tra hộp thư (kể cả mục spam). Liên kết hiệu lực trong 30 phút.';

  @override
  String get commonYou => 'Bạn';

  @override
  String get dayToday => 'Hôm nay';

  @override
  String get dayYesterday => 'Hôm qua';

  @override
  String get willOpenInBrowser => 'Sẽ mở trong trình duyệt.';

  @override
  String get notifTitle => 'Thông báo';

  @override
  String get notifMarkAllRead => 'Đánh dấu đã đọc';

  @override
  String get notifEmptyTitle => 'Chưa có thông báo';

  @override
  String get notifEmptyBody =>
      'Nhắc hạn sử dụng và tổng kết chống lãng phí sẽ xuất hiện ở đây.';

  @override
  String get nearExpiryNotFound => 'Không tìm thấy nguyên liệu này trong kho.';

  @override
  String get nearExpiryMarkUsed => 'Đánh dấu đã dùng';

  @override
  String get nearExpirySeeSuggestions => 'Xem gợi ý';

  @override
  String get expiryTipVeg =>
      'Rau ăn lá nên dùng trong ngày để giữ độ tươi và dinh dưỡng. Kiểm tra lá có bị úa hoặc nhũn không trước khi nấu.';

  @override
  String get expiryTipFruit =>
      'Trái cây chín nhanh ở nhiệt độ phòng. Cho vào ngăn mát để giữ thêm 2–3 ngày; dùng ngay khi vỏ bắt đầu nhăn.';

  @override
  String get expiryTipMeat =>
      'Thịt tươi để ngăn mát nên nấu trong 1–2 ngày. Nếu chưa dùng kịp, cấp đông ngay để giữ chất lượng.';

  @override
  String get expiryTipFish =>
      'Cá và hải sản rất nhanh hỏng — nấu trong ngày hoặc cấp đông. Ngửi thấy mùi tanh gắt thì nên bỏ.';

  @override
  String get expiryTipDairy =>
      'Sữa và chế phẩm từ sữa giữ trong ngăn mát dưới 4°C. Dùng trước hạn và kiểm tra mùi trước khi uống.';

  @override
  String get expiryTipEgg =>
      'Trứng để ngăn mát dùng tốt trong vài tuần. Thử thả vào nước: trứng nổi là đã cũ.';

  @override
  String get expiryTipDefault =>
      'Ưu tiên dùng nguyên liệu này sớm. Luôn kiểm tra màu sắc, mùi và trạng thái thực phẩm trước khi chế biến.';

  @override
  String get settingsGroupAccount => 'Tài khoản';

  @override
  String get settingsProfilePassword => 'Hồ sơ và mật khẩu';

  @override
  String get settingsPlan => 'Gói dịch vụ';

  @override
  String get settingsPremiumSoon => 'Premium sắp có';

  @override
  String get settingsGroupMealPlanning => 'Kế hoạch bữa ăn';

  @override
  String get settingsWasteReport => 'Báo cáo chống lãng phí';

  @override
  String get settingsGroupApp => 'Ứng dụng';

  @override
  String get settingsGroupOther => 'Khác';

  @override
  String get settingsAboutData => 'Giới thiệu và nguồn dữ liệu';

  @override
  String get settingsSignOut => 'Đăng xuất';

  @override
  String get signOutConfirmTitle => 'Đăng xuất?';

  @override
  String get signOutConfirmBody =>
      'Bạn sẽ cần đăng nhập lại để dùng SweepFood.';

  @override
  String get planFullFree => 'Bản đầy đủ · miễn phí';

  @override
  String get planPremiumDeveloping =>
      'Premium (đồng bộ, báo cáo nâng cao…) đang phát triển';

  @override
  String get planInterested => 'Quan tâm';

  @override
  String get aboutTitle => 'Giới thiệu và dữ liệu';

  @override
  String get aboutVersion => 'Phiên bản 1.0.0 (MVP)';

  @override
  String get aboutDataSources => 'Nguồn dữ liệu';

  @override
  String get aboutNutritionData => 'Giá trị dinh dưỡng thực phẩm';

  @override
  String get aboutNutritionSource => 'Viện Dinh dưỡng QG';

  @override
  String get aboutShelfLifeData => 'Thời gian bảo quản tham khảo';

  @override
  String get aboutDisclaimer =>
      'Thông tin dinh dưỡng và thời gian bảo quản chỉ mang tính ước tính, không thay thế tư vấn của chuyên gia dinh dưỡng hoặc y tế. Luôn kiểm tra màu sắc, mùi và trạng thái thực phẩm trước khi sử dụng.';

  @override
  String get aboutRateApp => 'Đánh giá ứng dụng';

  @override
  String get aboutThanks => 'Cảm ơn bạn!';

  @override
  String get notifSettingsTypesHeader => 'LOẠI THÔNG BÁO';

  @override
  String get notifTypeNearExpiry => 'Cảnh báo cận hạn';

  @override
  String get notifTypeNearExpirySub => 'Khi nguyên liệu sắp hết hạn';

  @override
  String get notifTypeDailySuggestions => 'Gợi ý món hằng ngày';

  @override
  String get notifTypeWeeklyReport => 'Báo cáo tuần';

  @override
  String get notifTypePostCook => 'Nhắc sau khi nấu';

  @override
  String get notifTypePromos => 'Khuyến mãi và mẹo';

  @override
  String get notifSettingsTiming => 'Thời điểm';

  @override
  String get notifRemindAt => 'Nhắc cận hạn lúc';

  @override
  String get notifDnd => 'Không làm phiền';

  @override
  String get notifDndStart => 'Bắt đầu không làm phiền';

  @override
  String get notifDndEnd => 'Kết thúc không làm phiền';

  @override
  String get profileGroupInfo => 'Thông tin';

  @override
  String get profileEditSoon => 'Sửa hồ sơ sẽ có ở bản sau.';

  @override
  String get profileGroupSecurity => 'Bảo mật';

  @override
  String get profileChangePassword => 'Đổi mật khẩu';

  @override
  String get profileChangePasswordSoon => 'Đổi mật khẩu sẽ có ở bản sau.';

  @override
  String get profileDeleteAccount => 'Xóa tài khoản';

  @override
  String get profileDeleteConfirmTitle => 'Xóa tài khoản?';

  @override
  String get profileDeleteConfirmBody =>
      'Toàn bộ dữ liệu tủ bếp sẽ bị xóa vĩnh viễn. Hành động này không thể hoàn tác.';

  @override
  String get profileDeleteRequested =>
      'Yêu cầu xóa tài khoản đã được ghi nhận.';

  @override
  String get accountInfoSection => 'Thông tin';

  @override
  String get accountSecuritySection => 'Bảo mật';

  @override
  String get accountSendCode => 'Gửi mã';

  @override
  String get accountVerifyCta => 'Xác nhận';

  @override
  String get editProfileTitle => 'Sửa hồ sơ';

  @override
  String get editProfileNameLabel => 'Họ và tên';

  @override
  String get editProfileSaved => 'Đã cập nhật hồ sơ.';

  @override
  String get avatarChoose => 'Chọn ảnh đại diện';

  @override
  String get avatarInvalid => 'Chọn ảnh hợp lệ có dung lượng không quá 5 MiB.';

  @override
  String get changePasswordTitle => 'Đổi mật khẩu';

  @override
  String changePasswordIntro(String phone) {
    return 'Chúng tôi sẽ gửi mã xác thực 6 chữ số tới số $phone.';
  }

  @override
  String get changePasswordOtpHint => 'Nhập mã xác thực và mật khẩu mới.';

  @override
  String get changePasswordNewLabel => 'Mật khẩu mới';

  @override
  String get changePasswordDone => 'Đã đổi mật khẩu. Vui lòng đăng nhập lại.';

  @override
  String get changeEmailTitle => 'Đổi email';

  @override
  String get changeEmailIntro =>
      'Nhập email mới. Mã xác thực sẽ được gửi tới địa chỉ đó.';

  @override
  String get changeEmailNewLabel => 'Email mới';

  @override
  String changeEmailOtpHint(String email) {
    return 'Nhập mã đã gửi tới $email.';
  }

  @override
  String get changeEmailDone => 'Đã cập nhật email.';

  @override
  String get changePhoneTitle => 'Đổi số điện thoại';

  @override
  String get changePhoneIntro =>
      'Nhập số điện thoại mới. Mã xác thực sẽ được gửi tới số đó.';

  @override
  String get changePhoneNewLabel => 'Số điện thoại mới';

  @override
  String changePhoneOtpHint(String phone) {
    return 'Nhập mã đã gửi tới $phone.';
  }

  @override
  String get changePhoneDone => 'Đã cập nhật số điện thoại.';

  @override
  String minutesLabel(int minutes) {
    return '$minutes phút';
  }

  @override
  String dishMetaPrep(int minutes) {
    return '$minutes phút chuẩn bị';
  }

  @override
  String dishMetaKcalPerServing(int kcal) {
    return '$kcal kcal / khẩu phần';
  }

  @override
  String get shoppingTitle => 'Danh sách mua sắm';

  @override
  String get shoppingAddItem => 'Thêm món';

  @override
  String get shoppingEmptyTitle => 'Chưa có danh sách mua sắm';

  @override
  String get shoppingEmptyBody =>
      'Chọn một món ăn rồi thêm nguyên liệu còn thiếu vào giỏ.';

  @override
  String get shoppingPlanWeek => 'Lập thực đơn tuần';

  @override
  String get shoppingShowInStock => 'Hiện nguyên liệu đã có trong kho';

  @override
  String get shoppingEstimate => 'Ước tính';

  @override
  String shoppingToBuyCount(int count) {
    return '$count nguyên liệu cần mua';
  }

  @override
  String get shoppingItemName => 'Tên món';

  @override
  String get shoppingAddToList => 'Thêm vào danh sách';

  @override
  String get shoppingHavePill => 'đã có';

  @override
  String get shoppingFromRecipe => 'Từ công thức';

  @override
  String get cartMeat => 'Thịt & hải sản';

  @override
  String get cartProduce => 'Rau củ & rau thơm';

  @override
  String get cartDairy => 'Trứng & sữa';

  @override
  String get cartDry => 'Gia vị & đồ khô';

  @override
  String get cartOther => 'Quầy khác';

  @override
  String get cartStocked => 'Đã có trong kho';

  @override
  String get cartPicked => 'Đã mua';

  @override
  String get cartTransferred => 'Đã chuyển vào kho';

  @override
  String get cartOpenPantry => 'Xem kho';

  @override
  String get cartUpdateFailed =>
      'Không cập nhật được giỏ. Hãy kiểm tra lại danh sách.';

  @override
  String cartTransfer(int count) {
    return 'Chuyển $count món đã mua vào Kho';
  }

  @override
  String cartRecipeAmount(String amount) {
    return 'Cần $amount';
  }

  @override
  String get cartActualAmount => 'Lượng thực mua';

  @override
  String cartStoreTitle(int count) {
    return 'Chuyển vào kho ($count món)';
  }

  @override
  String cartStoreSave(int count) {
    return 'Lưu $count món vào kho';
  }

  @override
  String get shoppingPurchaseSubtitle =>
      'Nơi cất & ngày dùng là gợi ý. Chạm từng món để sửa.';

  @override
  String get cartToday => 'Hôm nay';

  @override
  String get cartCustomDate => 'Chọn ngày khác';

  @override
  String get cartExpiryLabel => 'Ngày dùng dự kiến';

  @override
  String get cartStorageLabel => 'Nơi bảo quản';

  @override
  String freshLotDate(String date) {
    return 'Hạn ước tính của lô: $date';
  }

  @override
  String freshUseDate(String date) {
    return 'Dùng hạn $date';
  }

  @override
  String freshDaysLeft(int days) {
    return 'còn khoảng $days ngày';
  }

  @override
  String freshHoursLeft(int hours) {
    return 'còn khoảng $hours giờ';
  }

  @override
  String get freshUnderHour => 'còn dưới 1 giờ';

  @override
  String get freshDueNow => 'đã đến hạn ước tính';

  @override
  String get freshWhyDate => 'Vì sao có hạn này?';

  @override
  String get freshObservationDetails => 'Chi tiết đánh giá';

  @override
  String get freshUseSooner =>
      'Dựa trên các dấu hiệu bạn chọn, FreshCheck đề xuất ưu tiên dùng lô này sớm.';

  @override
  String get noUsableIngredients => 'Chưa có nguyên liệu dùng được';

  @override
  String get noUsableIngredientsBody =>
      'Gợi ý món chỉ tính các lô nguyên liệu còn hạn và chưa bị FreshCheck báo hỏng.';

  @override
  String get spoiledBatch => 'Không nên sử dụng';

  @override
  String get spoiledBatchReason =>
      'FreshCheck phát hiện dấu hiệu hỏng. Lô này không được tính khi gợi ý món hoặc nấu ăn. Các lô khác cùng loại không bị ảnh hưởng.';

  @override
  String get discardBatch => 'Bỏ lô này';

  @override
  String get keepBatchForLater => 'Để sau';

  @override
  String discardBatchBody(String quantity, String name) {
    return 'Bỏ toàn bộ $quantity $name còn lại trong lô này? Thao tác sẽ được ghi vào lịch sử kho.';
  }

  @override
  String get batchDiscarded => 'Đã ghi nhận bỏ lô.';

  @override
  String freshScore(String score) {
    return 'Điểm cảm quan: $score/10';
  }

  @override
  String get freshGuideContext =>
      'Hướng dẫn bảo quản chung, không phải hạn của lô này.';

  @override
  String get storageGuideTitle => 'Ngăn khác & nguồn tham khảo';

  @override
  String get storageGuideReference => 'Thời gian tham khảo';

  @override
  String get storageGuideUnknown => 'Chưa có mốc phù hợp';

  @override
  String get storageGuideNote =>
      'Cần đúng điều kiện bảo quản. Mốc đông chỉ nói về chất lượng; đổi ngăn không làm thực phẩm tươi lại.';

  @override
  String get storageGuideShelf => 'Kệ khô mát (không phải bếp nóng)';

  @override
  String get storageGuideFridge => 'Ngăn mát · ≤4 °C';

  @override
  String get storageGuideFreezer => 'Ngăn đông · ≤−18 °C';

  @override
  String storageGuideReminder(String date) {
    return 'Mới mua hôm nay, đúng điều kiện · Nhắc $date';
  }

  @override
  String get storageGuideUseDate => 'Dùng ngày này';

  @override
  String get cartExpand => 'Mở chỉnh sửa';

  @override
  String get cartCollapse => 'Thu gọn';

  @override
  String get cartReference => 'Tham khảo';

  @override
  String get cartReferenceReminders => 'Mốc nhắc tham khảo';

  @override
  String cartSuggestedDays(int count) {
    return '+$count ngày · Gợi ý';
  }

  @override
  String get cartFreshCheck => 'FreshCheck';

  @override
  String get cartFreshCheckDescription => 'Trả lời câu hỏi để kiểm tra độ tươi';

  @override
  String get cartQuantityError => 'Nhập số lớn hơn 0';

  @override
  String get shoppingPurchaseExpiryPick => 'Chọn hạn sử dụng';

  @override
  String get shoppingPurchasePriceLabel => 'Giá (VNĐ, tùy chọn)';

  @override
  String get shoppingPurchaseConfirm => 'Xác nhận';

  @override
  String get subCurrentPlan => 'Bạn đang dùng';

  @override
  String get subInterestRegistered => 'Đã đăng ký quan tâm Premium';

  @override
  String get subInterestCta => 'Báo tôi khi ra mắt';

  @override
  String get subDisclaimer =>
      'Trong giai đoạn thử nghiệm, tất cả tính năng đang miễn phí. Sau này một số tính năng nâng cao (đồng bộ nhiều thiết bị, chia sẻ tủ bếp, báo cáo chi tiết) sẽ chuyển sang gói Premium — bạn sẽ được báo trước.';

  @override
  String get subTierFree => 'Bản đầy đủ · miễn phí';

  @override
  String get subTierMonthly => 'Premium tháng';

  @override
  String get subTierYearly => 'Premium năm';

  @override
  String get subTierFamily => 'Premium gia đình';

  @override
  String get paywallTitle => 'SweepFood Premium sắp ra mắt';

  @override
  String get paywallSubtitle =>
      'Hiện tại bạn đang dùng miễn phí tất cả tính năng. Đăng ký để được báo khi Premium chính thức và nhận ưu đãi sớm.';

  @override
  String get paywallBenefit1 => 'Kho nguyên liệu không giới hạn';

  @override
  String get paywallBenefit2 => 'Quét tem và hóa đơn không giới hạn';

  @override
  String get paywallBenefit3 => 'Lập thực đơn tuần và danh sách mua sắm';

  @override
  String get paywallBenefit4 => 'Mục tiêu dinh dưỡng theo ngày';

  @override
  String get paywallBenefit5 => 'Báo cáo thực phẩm đã tiết kiệm';

  @override
  String get paywallBenefit6 => 'Chia sẻ tủ bếp cho tối đa 4 người';

  @override
  String get paywallSubmitted => 'Đã ghi nhận — cảm ơn bạn!';

  @override
  String get paywallNotifyMe => 'Nhận thông báo khi ra mắt';

  @override
  String get paywallFinePrint =>
      'Chưa tính phí · giá và gói đang trong giai đoạn kiểm chứng';

  @override
  String get favoritesTitle => 'Món và thực đơn yêu thích';

  @override
  String get favAddToMenuTitle => 'Thêm vào thực đơn mẫu';

  @override
  String get cookingHistoryTitle => 'Lịch sử nấu ăn';

  @override
  String get cookingHistoryDetailTitle => 'Chi tiết phiên nấu';

  @override
  String get cookingHistoryEmptyTitle => 'Chưa có lịch sử nấu ăn';

  @override
  String get cookingHistoryEmptyMessage =>
      'Mỗi khi bạn hoàn tất nấu một món, phiên nấu sẽ được ghi lại ở đây.';

  @override
  String get cookingHistoryExploreSuggestions => 'Xem gợi ý món';

  @override
  String cookingHistoryServings(String count) {
    return '$count phần';
  }

  @override
  String get cookingHistoryServingsCount => 'Số phần';

  @override
  String get cookingHistoryCompletedAt => 'Hoàn tất lúc';

  @override
  String get cookingHistoryDeductionMode => 'Cách trừ kho';

  @override
  String get cookingHistoryLeftoverSaved => 'Món ăn thừa đã lưu';

  @override
  String get cookingHistoryDeductedIngredients => 'NGUYÊN LIỆU ĐÃ TRỪ';

  @override
  String get cookingHistoryNoDeductions =>
      'Không có nguyên liệu nào bị trừ trong phiên này.';

  @override
  String cookingHistoryBatchPrefix(String id) {
    return 'Lô kho $id';
  }

  @override
  String get commonYes => 'Có';

  @override
  String get commonNo => 'Không';

  @override
  String get dietVegetarian => 'Ăn chay';

  @override
  String get dietVegetarianDesc =>
      'Ăn chay linh hoạt: loại bỏ thịt, cá, hải sản, trứng; giữ món chay nền tảng và gợi ý thay thế gia vị (nước mắm chay, dầu hào nấm) khi cần.';

  @override
  String get nutritionDisclaimer =>
      'Gợi ý tham khảo, không thay lời khuyên của bác sĩ';

  @override
  String get nutritionProfileTitle => 'Hồ sơ ăn uống';

  @override
  String get nutritionProfileSubtitle =>
      'Cá nhân hoá gợi ý món theo khẩu phần, chế độ ăn, bệnh nền và dị ứng.';

  @override
  String nutritionProfileRowSubtitle(int servings, String diet) {
    return '$servings người · $diet';
  }

  @override
  String nutritionProfileFilterBadge(int count) {
    return '$count ràng buộc';
  }

  @override
  String get nutritionProfileSaveCta => 'Lưu hồ sơ ăn uống';

  @override
  String get nutritionProfileSaved =>
      'Đã lưu hồ sơ ăn uống. Gợi ý món sẽ được cập nhật.';

  @override
  String get nutritionCustomize => 'Tùy chỉnh hồ sơ';

  @override
  String get nutritionNoAllergiesDeclared => 'Chưa khai báo dị ứng';

  @override
  String get nutritionNotDeclared => 'Chưa khai báo';

  @override
  String get nutritionKitchenPrefs => 'Khẩu phần (mặc định)';

  @override
  String get foodOverviewHeading => 'Thể trạng & chế độ';

  @override
  String get foodSafetyHeading => 'An toàn & khẩu vị';

  @override
  String get foodMealHeading => 'Thiết lập bữa ăn';

  @override
  String get foodNone => 'Không có';

  @override
  String get foodIncreaseServings => 'Tăng khẩu phần mặc định';

  @override
  String get foodDecreaseServings => 'Giảm khẩu phần mặc định';

  @override
  String foodWeeklySummary(String energy, int protein, int days) {
    return '$energy kcal · $protein g đạm · $days ngày';
  }

  @override
  String get foodSetupStart => 'Thiết lập hồ sơ ăn uống';

  @override
  String get foodSetupContinue => 'Tiếp tục thiết lập';

  @override
  String get foodSetupPartial => 'Đang thiết lập';

  @override
  String get foodSetupComplete => 'Đã hoàn tất';

  @override
  String get noAvoidedFoods => 'Không kiêng nguyên liệu nào';

  @override
  String get formNotSetUp => 'Chưa thiết lập';

  @override
  String get setupReminderTitle => 'Hoàn thiện gợi ý cho căn bếp';

  @override
  String get setupWeeklyForm => 'Cá nhân hóa thực đơn tuần';

  @override
  String get setupLater => 'Để sau';

  @override
  String get nutritionMeasurements => 'Chiều cao · Cân nặng';

  @override
  String get nutritionMeasurementMissing => 'Chưa cập nhật';

  @override
  String get nutritionNoKnownAllergies => 'Không có dị ứng đã biết';

  @override
  String get nutritionNoHealthNotes => 'Không có lưu ý đặc biệt';

  @override
  String get nutritionProfileHouseholdTitle => 'Số người ăn';

  @override
  String get nutritionProfileHouseholdHint =>
      'Số phần được chọn sẵn khi bạn mở món để nấu. Bạn vẫn có thể đổi cho từng lần nấu.';

  @override
  String nutritionProfileHouseholdValue(int count) {
    return '$count phần';
  }

  @override
  String get nutritionProfileDietTitle => 'Chế độ ăn';

  @override
  String get nutritionProfileDietHint =>
      'Ăn chay là bộ lọc cứng; các lựa chọn còn lại ưu tiên khi xếp hạng món.';

  @override
  String get nutritionProfileHardFilterTag => 'Lọc cứng';

  @override
  String get nutritionProfileHealthTitle => 'Tình trạng sức khoẻ';

  @override
  String get nutritionProfileHealthHint =>
      'Chọn nhiều nếu cần. Các món vi phạm sẽ được loại tự động.';

  @override
  String get nutritionProfileAllergiesTitle => 'Dị ứng thực phẩm';

  @override
  String get nutritionProfileAllergiesHint =>
      'Ưu tiên loại nhầm hơn bỏ sót: món không chắc chắn sẽ bị ẩn.';

  @override
  String get nutritionProfileDislikedTitle => 'Món hoặc nguyên liệu không ăn';

  @override
  String get nutritionProfileDislikedHint =>
      'Gõ để tìm trong danh mục nguyên liệu hoặc tự thêm tên bất kỳ.';

  @override
  String get nutritionProfileDislikedFieldHint =>
      'Ví dụ: rau mùi, hành tây, mắm tôm…';

  @override
  String get nutritionProfileDislikedAdd => 'Thêm';

  @override
  String get nutritionProfileDislikedEmpty =>
      'Chưa có nguyên liệu nào trong danh sách loại trừ.';

  @override
  String get nutritionProfileDislikedLimit => 'Tối đa 50 nguyên liệu loại trừ.';

  @override
  String get healthCondDiabetes => 'Tiểu đường';

  @override
  String get healthCondDiabetesDesc => 'Đường < 10g và tinh bột < 45g / suất';

  @override
  String get healthCondHypertension => 'Cao huyết áp';

  @override
  String get healthCondHypertensionDesc => 'Natri < 1.000 mg / suất';

  @override
  String get healthCondGout => 'Gout';

  @override
  String get healthCondGoutDesc =>
      'Loại thịt đỏ, nội tạng và hải sản giàu purin';

  @override
  String get healthCondGastritis => 'Đau dạ dày';

  @override
  String get healthCondGastritisDesc => 'Bỏ các món chiên, rán nhiều dầu mỡ';

  @override
  String get healthCondKetoLowCarb => 'Keto / low-carb';

  @override
  String get healthCondKetoLowCarbDesc => 'Tinh bột ≤ 20g / suất';

  @override
  String get healthCondKidneyStone => 'Người sỏi thận';

  @override
  String get healthCondKidneyStoneDesc =>
      'Hạn chế oxalat cao, giảm mặn và nội tạng';

  @override
  String get chipAdaptableDish => 'Có thể điều chỉnh';

  @override
  String get adaptationCardTitle => 'Điều chỉnh khi nấu';

  @override
  String adaptationCardCount(int count) {
    return '$count mục';
  }

  @override
  String get adaptationCardExpand => 'Xem chi tiết';

  @override
  String get adaptationCardCollapse => 'Thu gọn';

  @override
  String get adaptationCardReadOnlyHint =>
      'Chỉ áp dụng lúc nấu — định lượng tủ lạnh & danh sách mua sắm giữ nguyên.';

  @override
  String get adaptationActionReduce => 'Giảm';

  @override
  String get adaptationActionSubstitute => 'Thay thế';

  @override
  String get adaptationActionOmit => 'Bỏ';

  @override
  String get adaptationActionNote => 'Lưu ý';

  @override
  String get adaptationBadgeReduceStrong => '↓ Giảm 50–70%';

  @override
  String get adaptationBadgeReduceLight => '↓ Dùng ít hơn';

  @override
  String get adaptationBadgeOmit => '✕ Nên bỏ';

  @override
  String get adaptationBadgeSubstitute => '⇄ Thay chay';

  @override
  String get allergyShellfish => 'Hải sản có vỏ';

  @override
  String get allergyShellfishExamples =>
      'Tôm, cua, ghẹ, sò, nghêu, hến, ốc, mực';

  @override
  String get allergyFish => 'Cá';

  @override
  String get allergyFishExamples => 'Các loại cá, nước mắm, chả cá';

  @override
  String get allergyPeanut => 'Đậu phộng';

  @override
  String get allergyPeanutExamples => 'Đậu phộng, bơ đậu phộng';

  @override
  String get allergyEgg => 'Trứng';

  @override
  String get allergyEggExamples => 'Trứng gà, trứng vịt, trứng cút';

  @override
  String get allergyDairy => 'Sữa';

  @override
  String get allergyDairyExamples => 'Sữa, phô mai, bơ, kem';

  @override
  String get allergySoy => 'Đậu nành';

  @override
  String get allergySoyExamples => 'Đậu phụ, sữa đậu nành, nước tương';

  @override
  String get allergyGluten => 'Gluten';

  @override
  String get allergyGlutenExamples => 'Bột mì, bánh mì, mì sợi lúa mì';

  @override
  String get allergySesame => 'Mè';

  @override
  String get allergySesameExamples => 'Mè, dầu mè';

  @override
  String get suggestionsFitReasonsTitle => 'Vì sao hợp với hồ sơ của bạn';

  @override
  String get suggestionsEmptyFilteredTitle =>
      'Chưa có món hợp với hồ sơ hiện tại';

  @override
  String get suggestionsEmptyFilteredBody =>
      'Không tìm được món phù hợp với kho và tùy chọn đã lưu. Hãy thử thêm nguyên liệu và giữ thông tin dị ứng chính xác.';

  @override
  String get suggestionsReviewProfileCta => 'Xem hồ sơ ăn uống';

  @override
  String get homeKitchenHealth => 'Nhịp bếp hôm nay';

  @override
  String homeFreshCount(int count) {
    return '$count tươi tốt';
  }

  @override
  String homeNearExpiryCta(int count) {
    return 'Nấu cứu $count đồ cận hạn';
  }

  @override
  String get homeAllFreshTitle => 'Tủ bếp đang rất tươi!';

  @override
  String get homeQuickActionsLabel => 'Thao tác nhanh';

  @override
  String get pantrySwipeConsume => 'Dùng hết';

  @override
  String get pantrySwipeAdjust => 'Điều chỉnh';

  @override
  String get pantryFreshnessCheckCta => 'Kiểm tra độ tươi ngay';

  @override
  String get pantryFreshnessCheckSub =>
      'Trả lời 2–3 câu cảm quan để ước tính hạn dùng an toàn';

  @override
  String pantryRestored(String name) {
    return 'Đã hoàn tác $name vào kho';
  }

  @override
  String get suggestionsFilterAll => 'Tất cả';

  @override
  String get suggestionsFilterNearExpiry => 'Cứu đồ cận hạn';

  @override
  String get suggestionsFilterReadyToCook => 'Đủ nấu ngay';

  @override
  String get suggestionsFilterQuick => '≤ 20 phút';

  @override
  String get dishGuidedCookCta => 'Chế độ nấu từng bước';

  @override
  String dishStepOf(int current, int total) {
    return 'Bước $current/$total';
  }

  @override
  String dishTimerStart(int minutes) {
    return 'Hẹn giờ $minutes phút';
  }

  @override
  String get dishTimerPause => 'Tạm dừng';

  @override
  String get dishTimerResume => 'Tiếp tục';

  @override
  String get dishTimerDone => 'Hết giờ!';

  @override
  String get dishNextStep => 'Bước tiếp';

  @override
  String get dishPrevStep => 'Trước';

  @override
  String get dishFinishCooking => 'Hoàn tất và Trừ kho';

  @override
  String get dishTabIngredients => 'Nguyên liệu';

  @override
  String get dishTabSteps => 'Cách làm';

  @override
  String get dishTabNutrition => 'Dinh dưỡng';

  @override
  String shoppingProgressLabel(int bought, int total) {
    return 'Đã mua $bought/$total món';
  }

  @override
  String shoppingRemainingLabel(int count) {
    return 'Còn $count món cần mua';
  }

  @override
  String get mealPlanDayEmpty => 'Chưa chọn món';

  @override
  String mealPlanDayNutrition(int kcal) {
    return 'Tổng dự kiến · $kcal kcal';
  }

  @override
  String purchasePresetDays(int days) {
    return '+$days ngày';
  }

  @override
  String get paywallCompareFree => 'Hiện tại · Miễn phí';

  @override
  String get paywallComparePro => 'Premium · Sắp ra mắt';

  @override
  String settingsCookedStats(int count) {
    return '$count món đã nấu';
  }

  @override
  String settingsSavedStats(int count) {
    return '$count nguyên liệu đã cứu';
  }

  @override
  String get passportSavedMass => 'Đã cứu';

  @override
  String get passportOnTime => 'Kịp hạn';

  @override
  String get passportMeals => 'Món đã nấu';

  @override
  String passportFavoritesCount(int count) {
    return '$count đã lưu';
  }

  @override
  String get safetySyncPending =>
      'Thay đổi chưa được máy chủ xác nhận. Hãy kết nối và thử lại trước khi dùng gợi ý hoặc thực đơn.';

  @override
  String get safetySyncLoading =>
      'Đang kiểm tra tùy chọn an toàn. Gợi ý và thực đơn chưa khả dụng cho đến khi kiểm tra xong.';

  @override
  String get safetySyncConflict =>
      'Tùy chọn trên máy và máy chủ khác nhau. Hãy xem các giá trị trước khi lựa chọn.';

  @override
  String get safetySyncRetry => 'Thử lại';

  @override
  String get safetySyncReview => 'Xem khác biệt';

  @override
  String get safetySyncServer => 'Máy chủ';

  @override
  String get safetySyncDevice => 'Thiết bị này';

  @override
  String get safetySyncMissing => '(chưa đặt)';

  @override
  String get safetySyncUseServer => 'Dùng giá trị máy chủ';

  @override
  String get safetySyncKeepDevice => 'Giữ giá trị trên máy';

  @override
  String get safetySyncClose => 'Đóng';

  @override
  String get mealPlanNoDates =>
      'Không còn ngày đã chọn trong tuần này sau ngày bắt đầu của bạn.';

  @override
  String get mealTimePassed => 'Bữa đã qua';

  @override
  String get mealSlotsAllPassed =>
      'Các bữa đã chọn đều đã qua. Hãy chọn bữa khác hoặc tuần sau.';

  @override
  String get mealProposalExpired =>
      'Một bữa trong đề xuất đã qua giờ. Hãy tạo đề xuất mới cho các bữa còn lại.';

  @override
  String get safetySyncDiet => 'Chế độ ăn';

  @override
  String get safetySyncAllergies => 'Dị ứng';

  @override
  String get safetySyncConditions => 'Tình trạng sức khỏe';

  @override
  String get safetySyncHousehold => 'Số người trong gia đình';

  @override
  String get safetySyncDisliked => 'Nguyên liệu không thích';

  @override
  String get safetySyncNull => '(giá trị rỗng)';

  @override
  String get safetySyncError =>
      'Không thể hoàn tất thao tác. Hãy kiểm tra kết nối và thử lại.';

  @override
  String get safetySyncDiscardPending => 'Bỏ thay đổi trên máy và tải lại';

  @override
  String get safetySyncUnpatchedNotice =>
      'Các tùy chọn an toàn khác không được sửa trên thiết bị có thể đã thay đổi trên máy chủ và sẽ giữ giá trị máy chủ.';

  @override
  String get safetyAllergyQuestion => 'Bạn có dị ứng thực phẩm nào không?';

  @override
  String get safetyAllergyExplanation =>
      'Chúng tôi lọc chất gây dị ứng đã biết dựa trên dữ liệu nguyên liệu hiện có. Dữ liệu thiếu hoặc chưa đầy đủ không thể xác nhận an toàn; hãy luôn kiểm tra nguyên liệu.';

  @override
  String get safetyNoAllergies => 'Không có dị ứng đã biết';

  @override
  String get safetyNoAllergiesDescription => 'Chưa chọn nhóm dị ứng';

  @override
  String get mealPlanNoAccountableRecipes =>
      'Không có món nào có thể được kiểm tra theo tùy chọn an toàn với dữ liệu nguyên liệu hiện có.';

  @override
  String get mealPlanPartialNutrition =>
      'Một số dữ liệu dinh dưỡng còn thiếu. Tổng dinh dưỡng có thể chưa đầy đủ.';

  @override
  String get safetyCookUnavailable =>
      'Không thể kiểm tra món này theo tùy chọn an toàn của bạn. Hãy kiểm tra kết nối và thử lại.';

  @override
  String get findPantryAlternative => 'Tìm món khác từ cùng tủ';

  @override
  String get noPantryAlternative => 'Chưa tìm thấy món khác đủ điều kiện';

  @override
  String get noPantryAlternativeBody =>
      'Với nguyên liệu trong tủ và các hạn chế của bạn, hiện chưa có món khác đủ căn cứ để gợi ý.';

  @override
  String get safetyDiagnosticIntro => 'Chưa có món phù hợp từ tủ hiện tại';

  @override
  String get safetyEmptySubtitle =>
      'Các món khớp với tủ lạnh đang xung đột với hồ sơ ăn uống của bạn.';

  @override
  String get safetyDiagnosticSummaryTitle => 'Lý do lọc theo hồ sơ';

  @override
  String safetyDiagnosticCount(int count) {
    return '$count hạn chế';
  }

  @override
  String safetyDiagnosticAllergyPrefix(String name) {
    return 'Dị ứng $name';
  }

  @override
  String get safetyDiagnosticInSteps => 'Trong bước chế biến';

  @override
  String get safetyDiagnosticFooterNote =>
      'Bộ lọc chỉ tham khảo dữ liệu công thức, không xác nhận an toàn tuyệt đối.';

  @override
  String get safetyDiagnosticConstraint => 'Hạn chế';

  @override
  String get safetyDiagnosticConflict =>
      'Một nguyên liệu trong công thức xung đột với hạn chế này.';

  @override
  String get safetyDiagnosticUnknown =>
      'Chưa đủ bằng chứng được duyệt để đánh giá hạn chế này.';

  @override
  String get safetyDiagnosticIngredient => 'Nguyên liệu trong công thức';

  @override
  String get allergyUnverifiedWarning =>
      'Lưu ý dị ứng: Công thức chỉ được kiểm tra theo thông tin hiện có, không bảo đảm an toàn. Kiểm tra kỹ nhãn, thành phần và nguy cơ tiếp xúc chéo trước khi mua hoặc ăn.';

  @override
  String get fridgeReviewTitle => 'Duyệt nguyên liệu';

  @override
  String get fridgeReviewMissingDetails =>
      'Nhập tên và số lượng cho từng món đã chọn.';

  @override
  String get fridgeReviewMissingQuantity => 'Chưa có số lượng';

  @override
  String get fridgeReviewIdentityHint =>
      'Chọn nguyên liệu trong danh mục hoặc nhập tên thủ công.';

  @override
  String get fridgeReviewUseManual => 'Dùng tên nhập tay';

  @override
  String homeGreetingWithCount(String greeting, int count) {
    return '$greeting · Kho có $count món';
  }

  @override
  String homeNearExpiryTitle(int count) {
    return '$count món đến hạn trong 2 ngày';
  }

  @override
  String homeNearExpiryExtra(int count) {
    return ' · +$count món';
  }

  @override
  String get homeRescueNowCta => 'Cứu ngay';

  @override
  String get homeOpenPantryCta => 'Mở kho ›';

  @override
  String get homeFindFromPantryCta => 'Tìm món từ đồ sẵn có ›';

  @override
  String homeCookNowCountCta(int count) {
    return 'Nấu ngay được $count món từ đồ sẵn có ›';
  }

  @override
  String get homeUpcomingMealTitle => 'Bữa ăn sắp tới';

  @override
  String get homeFullWeekScheduleCta => 'Lịch cả tuần';

  @override
  String homeMealMinutes(int minutes) {
    return '$minutes phút';
  }

  @override
  String homeMealServings(num servings) {
    final intl.NumberFormat servingsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String servingsString = servingsNumberFormat.format(servings);

    return '$servingsString phần';
  }

  @override
  String get homeMealUnscheduled => 'Bữa này chưa lên lịch';

  @override
  String get homeMealSelectedFallback => 'Món đã chọn';

  @override
  String get homeMealUnscheduledHint => 'Chọn món từ nguyên liệu trong kho';

  @override
  String homeMealPickForSlotCta(String slot) {
    return 'Chọn món cho bữa $slot';
  }

  @override
  String get homeMealViewRecipeAgainCta => 'Xem lại công thức';

  @override
  String get homeMealViewCookGuideCta => 'Xem cách nấu';

  @override
  String get homeWeeklyPlanTitle => 'Kế hoạch tuần này';

  @override
  String get homeWeeklyPlanSetupTitle => 'Thiết lập thực đơn tuần';

  @override
  String homeWeeklyPlanTargetSummary(String kcal, int protein) {
    return '$kcal kcal · ${protein}g đạm/ngày';
  }

  @override
  String get homeWeeklyPlanSetupHint =>
      'Cá nhân hóa calo & ưu tiên đồ sắp hết hạn';

  @override
  String get homeWeeklyPlanMealsUnit => 'bữa';

  @override
  String get homeWeekDayShortMon => 'T2';

  @override
  String get homeWeekDayShortTue => 'T3';

  @override
  String get homeWeekDayShortWed => 'T4';

  @override
  String get homeWeekDayShortThu => 'T5';

  @override
  String get homeWeekDayShortFri => 'T6';

  @override
  String get homeWeekDayShortSat => 'T7';

  @override
  String get homeWeekDayShortSun => 'CN';

  @override
  String homeWeekDotSemantic(String day, String todayPrefix, String status) {
    return '$day, $todayPrefix$status';
  }

  @override
  String get homeWeekDotTodayPrefix => 'hôm nay, ';

  @override
  String get homeWeekDotCooked => 'đã nấu';

  @override
  String get homeWeekDotNotCooked => 'chưa nấu';

  @override
  String get homeRescueLogTitle => 'Nhật ký giải cứu';

  @override
  String get homeDetailsCta => 'Chi tiết ›';

  @override
  String homeMonthLabel(int month) {
    return 'Tháng $month';
  }

  @override
  String get homeReportUnavailable => 'Không thể tải báo cáo lúc này.';

  @override
  String get homeReportEmptyHint =>
      'Dùng nguyên liệu sắp hạn để bắt đầu ghi nhận thành tích tháng này.';

  @override
  String get homeRescueSavedLabel => 'Đã cứu';

  @override
  String get homeRescueOnTimeLabel => 'Kịp hạn';

  @override
  String get homeRescueItemsLabel => 'Món đã cứu';

  @override
  String homeRescueItemsValue(int count) {
    return '$count món';
  }

  @override
  String get persBackSemantics => 'Quay lại';

  @override
  String persStepProgressSemantics(int current, int total) {
    return 'Bước $current trên $total';
  }

  @override
  String get persQuickSheetTitle => 'Thực đơn tuần thông minh';

  @override
  String get persQuickSheetSubtitle =>
      'Ưu tiên nguyên liệu sắp hết hạn trong tủ lạnh kết hợp mục tiêu của bạn.';

  @override
  String get persQuickSheetOnePerson => '1 người';

  @override
  String persQuickSheetKcalPerDay(int kcal) {
    return '$kcal kcal/ngày';
  }

  @override
  String persQuickSheetProtein(int protein) {
    return '${protein}g đạm';
  }

  @override
  String persQuickSheetDays(int days) {
    return '$days ngày';
  }

  @override
  String get persQuickSheetGenerateCta => 'Tạo thực đơn ngay';

  @override
  String get persRepeatVarietyHigh => 'Đổi món liên tục';

  @override
  String get persRepeatVarietyHighDesc =>
      'Không lặp quá 2 lần cả tuần. Đa dạng nhất.';

  @override
  String get persRepeatBalanced => 'Cân bằng tiện lợi';

  @override
  String get persRepeatBalancedDesc =>
      'Vài bữa trưa nấu gọn 2 lần, bữa tối đổi món đa dạng.';

  @override
  String get persRepeatBatchHeavy => 'Nấu 1 mẻ nhiều bữa';

  @override
  String get persRepeatBatchHeavyTitle => 'Nấu 1 mẻ ăn nhiều bữa';

  @override
  String get persRepeatBatchHeavyDesc =>
      'Nấu 1 nồi lớn cho nhiều bữa trưa. Ít đứng bếp nhất.';

  @override
  String get persBasicsTitle => 'Thông tin cơ bản của bạn';

  @override
  String get persBasicsSubtitle =>
      'Giúp SweepFood gợi ý khẩu phần và dinh dưỡng sát với thể trạng của bạn.';

  @override
  String get persSexMale => 'Nam';

  @override
  String get persSexFemale => 'Nữ';

  @override
  String get persAgeLabel => 'Tuổi';

  @override
  String get persAgeUnit => 'tuổi';

  @override
  String get persHeightWeightTitle => 'Chiều cao & Cân nặng';

  @override
  String get persHeightWeightSubtitle =>
      'Cuộn chọn chiều cao và kéo thước cân nặng.';

  @override
  String get persHeightLabel => 'Chiều cao';

  @override
  String get persWeightLabel => 'Cân nặng';

  @override
  String get persDietHealthTitle =>
      'Bạn có theo chế độ ăn hay kiêng khem gì không?';

  @override
  String get persDietHealthSubtitle =>
      'Mặc định gợi ý mọi món ngon. Chọn nếu bạn cần lọc riêng.';

  @override
  String get persDietBalancedTitle => 'Ăn uống cân bằng';

  @override
  String get persDietBalancedSubtitle =>
      'Không kiêng đặc biệt — mọi nguyên liệu trong kho';

  @override
  String get persDietPrioritySection => 'Chế độ ưu tiên';

  @override
  String get persHealthNotesSection => 'Lưu ý sức khỏe (chọn nhiều)';

  @override
  String get persTargetProteinUnit => 'g đạm / ngày';

  @override
  String get persTargetKcalUnit => 'kcal / ngày';

  @override
  String get persTargetEditProteinTitle => 'Chỉnh mục tiêu đạm (g)';

  @override
  String get persTargetEditKcalTitle => 'Chỉnh mục tiêu calo (kcal)';

  @override
  String get persTargetCustomHint =>
      'Đang dùng chỉ số bạn tự nhập (chạm số để sửa)';

  @override
  String get persTargetAutoHint =>
      'Tính tự động theo công thức · chạm vào số để chỉnh tay';

  @override
  String get persTargetResetCta => 'Đặt lại';

  @override
  String persTargetValidRange(int min, int max) {
    return 'Giá trị hợp lệ từ $min đến $max';
  }

  @override
  String get persTargetApplyCta => 'Áp dụng';

  @override
  String get persFormulaTitle => 'Công thức tính minh bạch';

  @override
  String get persFormulaCustomNote =>
      'Bạn đang dùng chỉ số tự nhập. Chọn \"Đặt lại\" ở thẻ trên nếu muốn tính lại theo Mifflin-St Jeor.';

  @override
  String get persFormulaBmrLabel => 'Chuyển hóa cơ bản (Mifflin-St Jeor)';

  @override
  String persFormulaGoalDeltaLabel(String sign) {
    return '$sign điều chỉnh theo mục tiêu';
  }

  @override
  String persFormulaMinProteinLabel(String factor, int weight) {
    return 'Đạm tối thiểu (${factor}g × $weight kg)';
  }

  @override
  String persMilestoneBefore(int count) {
    return '$count lần mỗi tuần phải nghĩ hôm nay ăn gì.';
  }

  @override
  String get persMilestoneAfter =>
      'Giờ chỉ còn 1 kế hoạch gọn gàng — ưu tiên dùng hết đồ sắp hết hạn trong tủ của bạn.';

  @override
  String get persActivityTitle => 'Mức độ vận động của bạn?';

  @override
  String get persActivitySubtitle =>
      'Tính cả tập thể dục và cường độ đi lại trong công việc hàng ngày.';

  @override
  String get persActivitySedentary => 'Ít vận động';

  @override
  String get persActivitySedentaryDesc =>
      'Ngồi văn phòng là chính, ít tập thể dục';

  @override
  String get persActivityLight => 'Vận động nhẹ';

  @override
  String get persActivityLightDesc => 'Tập nhẹ 1–2 buổi/tuần hoặc hay đi bộ';

  @override
  String get persActivityModerate => 'Vận động vừa';

  @override
  String get persActivityModerateDesc => 'Tập thể thao 3–4 buổi/tuần';

  @override
  String get persActivityVery => 'Rất năng động';

  @override
  String get persActivityVeryDesc => 'Tập nặng 5–6 buổi/tuần';

  @override
  String get persActivityAthlete => 'Cường độ cao';

  @override
  String get persActivityAthleteDesc =>
      'Tập mỗi ngày hoặc công việc lao động thể lực';

  @override
  String get persTargetsTitle => 'Mục tiêu mỗi ngày của bạn';

  @override
  String get persTargetsSubtitle =>
      'Thực đơn tuần sẽ cố gắng bám sát hai con số này mỗi ngày.';

  @override
  String persTargetsActivityMultiplier(String factor) {
    return '× $factor mức độ vận động';
  }

  @override
  String get persStyleTitle => 'Gu ăn uống trong tuần của bạn?';

  @override
  String get persStyleSubtitle =>
      'Chọn tối đa 3 phong cách và thêm nguyên liệu bạn thích hoặc muốn tránh.';

  @override
  String get persStyleHomeRice => 'Cơm nhà quen thuộc';

  @override
  String get persStyleHomeRiceDesc => 'Món mặn, canh, rau';

  @override
  String get persStyleQuickEasy => 'Nhanh gọn';

  @override
  String get persStyleQuickEasyDesc => 'Ít công đoạn';

  @override
  String get persStyleBatch => 'Nấu 1 lần nhiều bữa';

  @override
  String get persStyleBatchDesc => 'Tiết kiệm thời gian đứng bếp';

  @override
  String get persStyleSpicy => 'Đậm đà / Cay nồng';

  @override
  String get persStyleSpicyDesc => 'Kho tiêu, sả ớt';

  @override
  String get persStyleLightVeggie => 'Thanh đạm nhiều rau';

  @override
  String get persStyleLightVeggieDesc => 'Luộc, hấp, canh';

  @override
  String get persStyleEatClean => 'Eat Clean';

  @override
  String get persStyleEatCleanDesc => 'Ít dầu mỡ';

  @override
  String get persStyleNoodleSoup => 'Món nước đổi gió';

  @override
  String get persStyleNoodleSoupDesc => 'Bún, phở, miến';

  @override
  String get persStyleBudget => 'Tiết kiệm bình dân';

  @override
  String get persStyleBudgetDesc => 'Nguyên liệu dễ mua';

  @override
  String get persAvoidIngredientsTitle => 'Nguyên liệu muốn tránh';

  @override
  String get persAvoidIngredientsSubtitle =>
      'Sẽ không đưa vào thực đơn tuần của bạn.';

  @override
  String get persAvoidIngredientsHint => 'Tìm nguyên liệu';

  @override
  String get persLovedIngredientsTitle => 'Nguyên liệu yêu thích';

  @override
  String get persLovedIngredientsSubtitle =>
      'Ưu tiên xuất hiện thường xuyên hơn khi phù hợp.';

  @override
  String get persLovedIngredientsHint => 'Tìm nguyên liệu';

  @override
  String get persTasteNotAllergyNote =>
      'Mục này chỉ điều chỉnh sở thích — không thay thế cài đặt Dị ứng an toàn.';

  @override
  String get persScheduleTitle => 'Lên kế hoạch cho bữa nào và ngày nào?';

  @override
  String get persScheduleSubtitle =>
      'Tắt những bữa bạn tự ăn ngoài để thực đơn gọn và sát thực tế.';

  @override
  String get persSlotBreakfast => 'Bữa sáng';

  @override
  String get persSlotLunch => 'Bữa trưa';

  @override
  String get persSlotDinner => 'Bữa tối';

  @override
  String get persBreakfastSkip => 'Mình không ăn sáng';

  @override
  String get persBreakfastSelfManaged => 'Mình tự lo bữa sáng';

  @override
  String get persSnackMorning => 'Bữa phụ sáng';

  @override
  String get persSnackAfternoon => 'Bữa phụ chiều';

  @override
  String get persPlannedDaysSection => 'Các ngày lên thực đơn';

  @override
  String get persStartDateSection => 'Ngày bắt đầu';

  @override
  String get persWeekdayMon => 'Thứ 2';

  @override
  String get persWeekdayTue => 'Thứ 3';

  @override
  String get persWeekdayWed => 'Thứ 4';

  @override
  String get persWeekdayThu => 'Thứ 5';

  @override
  String get persWeekdayFri => 'Thứ 6';

  @override
  String get persWeekdaySat => 'Thứ 7';

  @override
  String get persWeekdaySun => 'Chủ nhật';

  @override
  String get persToday => 'Hôm nay';

  @override
  String get persTomorrow => 'Ngày mai';

  @override
  String get persRepeatTitle => 'Bạn thoải mái ăn lặp món tới mức nào?';

  @override
  String get persRepeatSubtitle =>
      'Nấu một lần ăn 2–3 bữa giúp tiết kiệm thời gian bếp núc, nhưng có người lại thích đổi món liên tục.';

  @override
  String get scoreCoreCoverage => 'Nhóm cốt lõi theo khối lượng';

  @override
  String get scoreSecondaryCoverage => 'Nhóm phụ theo khối lượng';

  @override
  String get persIngredientScallion => 'Hành lá';

  @override
  String get persIngredientCilantro => 'Rau mùi';

  @override
  String get persIngredientMushroom => 'Nấm';

  @override
  String get persIngredientTofu => 'Đậu phụ';

  @override
  String get persIngredientChili => 'Ớt cay';

  @override
  String get persIngredientBitterMelon => 'Khổ qua';

  @override
  String get persIngredientChicken => 'Thịt gà';

  @override
  String get persIngredientBeef => 'Thịt bò';

  @override
  String get persIngredientPork => 'Thịt heo';

  @override
  String get persIngredientShrimp => 'Tôm';

  @override
  String get persIngredientEgg => 'Trứng';

  @override
  String get persIngredientSweetPotato => 'Khoai lang';

  @override
  String get nutritionDisclaimerCompact =>
      'Gợi ý không thay thế tư vấn y khoa.';

  @override
  String get freshcheckImagesUnavailable =>
      'Bộ câu hỏi này chưa có ảnh minh họa. Bạn vẫn có thể trả lời theo mô tả.';

  @override
  String get onbFoodProfileTitle => 'Món ăn hợp với bạn';

  @override
  String get onbFoodProfileBody =>
      'Cho SweepFood biết thói quen ăn uống để gợi ý món phù hợp hơn.';

  @override
  String get onbFoodProfileEditHint =>
      'Bạn có thể chỉnh sửa sau trong Cài đặt.';

  @override
  String get persKeepOneMeal => 'Cần giữ ít nhất 1 bữa chính.';

  @override
  String get persKeepOneDay => 'Cần giữ ít nhất 1 ngày.';

  @override
  String get persMonShort => 'T2';

  @override
  String get persTueShort => 'T3';

  @override
  String get persWedShort => 'T4';

  @override
  String get persThuShort => 'T5';

  @override
  String get persFriShort => 'T6';

  @override
  String get persSatShort => 'T7';

  @override
  String get persSunShort => 'CN';

  @override
  String get persIngredientSearchUnavailable =>
      'Chưa tải được gợi ý. Bạn có thể nhập tên rồi nhấn +.';

  @override
  String get persProfileCompleteTitle => 'Hồ sơ ăn uống đã sẵn sàng';

  @override
  String get persProfileCompleteBody =>
      'Đã lưu lựa chọn của bạn. SweepFood sẽ dùng hồ sơ này để gợi ý món ăn phù hợp hơn.';

  @override
  String get allergyNoticeTitle => 'Lưu ý dị ứng';

  @override
  String get allergyCheckRequiredTitle => 'Cần kiểm tra dị ứng';

  @override
  String get allergyBannerSummary => 'Kiểm tra nhãn và thành phần.';

  @override
  String get allergyNoticeDetails => 'Xem chi tiết';

  @override
  String get cookAllReviewTitle => 'Dùng hết các lô nguyên liệu này?';

  @override
  String get cookAllReviewBody =>
      'Toàn bộ lượng còn lại dưới đây sẽ được trừ khỏi kho, kể cả phần nhiều hơn công thức cần. Chỉ xác nhận nếu bạn đã thực sự dùng hết.';

  @override
  String get cookReviewAgain =>
      'Chưa xác nhận được việc cập nhật kho. Đóng bảng này, kiểm tra kho và lịch sử nấu trước khi thử lại.';

  @override
  String get mealChooseDestination => 'Chọn ngày và bữa ăn';

  @override
  String get mealDestinationHint =>
      'Bạn có thể thêm món hoặc thay một món chưa nấu.';

  @override
  String get mealUsePlannedDish => 'Dùng món đã có trong thực đơn';

  @override
  String get mealAddDish => 'Thêm món vào bữa này';

  @override
  String get mealReplaceDish => 'Thay món';

  @override
  String get mealCompletedPreserved => 'Món đã nấu được giữ lại trong lịch sử.';

  @override
  String get mealAddToPlan => 'Thêm vào thực đơn';

  @override
  String get mealSaved => 'Đã cập nhật thực đơn';

  @override
  String get mealStatusPlanned => 'Chưa nấu';

  @override
  String get mealItemUnavailable =>
      'Món trong thực đơn đã thay đổi hoặc không còn khả dụng. Hãy mở lại thực đơn.';

  @override
  String get mealStatusCompleted => 'Đã nấu';

  @override
  String get mealStatusSkipped => 'Đã bỏ qua';

  @override
  String get mealRemove => 'Xóa khỏi thực đơn';

  @override
  String mealRemoveConfirm(Object dish) {
    return 'Xóa “$dish” khỏi bữa này?';
  }

  @override
  String mealRemoved(Object dish) {
    return 'Đã xóa «$dish» khỏi bữa này.';
  }

  @override
  String get mealRemoveFailed => 'Chưa xóa được món. Vui lòng thử lại.';

  @override
  String get mealSkip => 'Bỏ qua món này';

  @override
  String get mealRestore => 'Lên lịch lại';

  @override
  String get mealMove => 'Đổi ngày / bữa';

  @override
  String get mealNutritionBasis =>
      'Dinh dưỡng cho 1 người; nguyên liệu theo số khẩu phần nấu.';

  @override
  String get mealAlreadyPlanned =>
      'Các bữa đã có trong thực đơn. Bạn có thể thêm hoặc đổi từng món tại màn Thực đơn.';

  @override
  String get correctionTitle => 'Sửa lượng đã dùng';

  @override
  String get correctionHint =>
      'Nhập tổng lượng thực tế đã dùng từ lô này. Kho và thống kê sẽ được điều chỉnh; lịch sử gốc được giữ lại.';

  @override
  String get correctionCurrent => 'Lượng đã ghi nhận';

  @override
  String get correctionStock => 'Lượng hiện còn trong kho';

  @override
  String get correctionActual => 'Lượng thực tế đã dùng';

  @override
  String get correctionInvalid =>
      'Nhập số không âm, khác lượng hiện tại và không vượt lượng có thể dùng.';

  @override
  String get correctionFailed =>
      'Chưa xác nhận được thay đổi. Thử lại cùng số lượng hoặc đóng và kiểm tra lịch sử trước khi sửa lại.';

  @override
  String get correctionSaved => 'Đã điều chỉnh lượng đã dùng';

  @override
  String get correctionLoadFailed =>
      'Không tải được thông tin để sửa lượng đã dùng.';

  @override
  String get correctionOriginalHint =>
      'Đây là lượng ghi nhận ban đầu. Chọn biểu tượng sửa để xem hoặc thay lượng thực tế hiện tại.';

  @override
  String get shoppingScopeTitle => 'Chọn bữa cần mua sắm';

  @override
  String get shoppingScopeAll => 'Chọn cả tuần';

  @override
  String get shoppingScopeHint =>
      'Chọn từng ngày hoặc bữa, rồi xem trước nguyên liệu cần mua.';

  @override
  String get shoppingScopePreserve =>
      'Các mục tự tạo sẽ được cập nhật. Món thêm tay, đã chọn và đã mua vẫn được giữ lại.';

  @override
  String get shoppingPreviewButton => 'Xem trước';

  @override
  String get shoppingConfirmButton => 'Cập nhật danh sách';

  @override
  String get shoppingPreviewEmpty =>
      'Không có nguyên liệu cần mua cho các bữa đã chọn.';

  @override
  String get shoppingPreviewRequired => 'Cần';

  @override
  String get shoppingPreviewStock => 'Từ kho cho bữa đã chọn';

  @override
  String get shoppingPreviewCart => 'Đã có trong giỏ';

  @override
  String get shoppingPreviewMissing => 'Cần mua thêm';

  @override
  String get shoppingSelectMeal => 'Chọn ít nhất một bữa để tiếp tục.';

  @override
  String get ledgerCorrectionReason => 'Sửa lượng đã dùng khi nấu';

  @override
  String get ledgerCookReason => 'Hoàn tất nấu ăn';

  @override
  String get ledgerShoppingReason => 'Nhập từ danh sách mua sắm';

  @override
  String get dishNoDeduction => 'Đã ghi nhận món nấu, không trừ nguyên liệu.';

  @override
  String get usageFull => 'Dùng đủ lượng đề xuất';

  @override
  String get usageEdit => 'Nhập lượng đã dùng';

  @override
  String get usageRange => 'Nhập từ 0 đến lượng đề xuất';

  @override
  String get itemNameMissing => 'Nhập tên món cần mua';

  @override
  String get itemAmountMissing => 'Nhập số lớn hơn 0';

  @override
  String get itemSaveFailed => 'Chưa lưu được. Vui lòng thử lại.';

  @override
  String get pantryKinds => 'loại';

  @override
  String get pantryLots => 'lô';

  @override
  String get weeklySavedMass => 'Khối lượng theo tuần';

  @override
  String get savedFoods => 'Nguyên liệu đã tận dụng';

  @override
  String get mealPortions => 'phần';

  @override
  String get filterClear => 'Bỏ lọc';

  @override
  String get pastExpiry => 'Quá hạn · kiểm tra lại';

  @override
  String get selectIngredientHint => 'Chạm biểu tượng để chọn';

  @override
  String get rescueAction => 'Tìm món dùng đồ cận hạn';

  @override
  String get homeKitchenSoon => 'Dùng sớm';

  @override
  String get homeCheckExpired => 'Xem các lô quá hạn hoặc không nên dùng';

  @override
  String overdueBatchReminderTitle(int count) {
    return 'Có $count lô thực phẩm đã quá hạn';
  }

  @override
  String get overdueBatchReminderBody =>
      'Bạn có muốn xem để bỏ các lô này không? Chỉ lô bạn xác nhận bỏ mới được lấy ra khỏi kho.';

  @override
  String get reviewOverdueBatches => 'Xem lô quá hạn';

  @override
  String get stockRescue => 'Ưu tiên dùng';

  @override
  String get stockShortage => 'Còn thiếu';

  @override
  String get stockReady => 'Đã có';

  @override
  String get weekHighlights => 'Tuần này trong bếp';

  @override
  String get monthHighlights => 'Tháng này trong bếp';

  @override
  String get noSavedWeight =>
      'Đã ghi nhận các món bạn nấu. Chưa có khối lượng thực phẩm cận hạn được tận dụng trong kỳ này.';

  @override
  String get mostSavedIngredient => 'Tận dụng nhiều nhất';

  @override
  String get restartTimer => 'Đặt lại đồng hồ';

  @override
  String get cookedCount => 'Số món đã nấu';

  @override
  String get pantrySelectItem => 'Chọn';

  @override
  String get pantryDeselectItem => 'Bỏ chọn';

  @override
  String get readyStockUnknown => 'Chưa xác nhận đủ nguyên liệu';

  @override
  String get pantryExpiredCount => 'Quá hạn';

  @override
  String get noUrgentStock => 'Không có lô cần dùng sớm';

  @override
  String get planTodayLabel => 'Thực đơn hôm nay';

  @override
  String get timerChoose => 'Chọn thời gian hẹn';

  @override
  String get homeBrowse => 'Khám phá thêm';

  @override
  String get homeRecipe => 'Xem công thức';

  @override
  String get homeSoon => 'cận hạn';

  @override
  String get homePicks => 'gợi ý';

  @override
  String get homeInStock => 'trong kho';

  @override
  String get profileDaily => 'Mục tiêu mỗi ngày';

  @override
  String get profileEnergy => 'Năng lượng';

  @override
  String get profileProtein => 'Chất đạm';

  @override
  String get profileBasis => 'Mục tiêu cho 1 người, dù bạn nấu bao nhiêu phần.';

  @override
  String get profileHealth => 'Sức khỏe và dị ứng';

  @override
  String get profileTaste => 'Khẩu vị của bạn';

  @override
  String get profileStyle => 'Phong cách nấu ăn';

  @override
  String get profileLoved => 'Nguyên liệu yêu thích';

  @override
  String get profileHabits => 'Thói quen ăn uống';

  @override
  String get profileSchedule => 'Lịch ăn trong tuần';

  @override
  String get profileRepeat => 'Tần suất lặp món';

  @override
  String get profileAbout => 'Thể trạng và vận động';

  @override
  String profileExtra(int count) {
    return 'và $count loại khác';
  }

  @override
  String get freshCompare => 'So sánh';

  @override
  String get freshComparePhotos => 'So sánh ảnh';

  @override
  String get freshHint => 'Chạm vào ảnh để xem lớn, chạm vào mô tả để chọn.';

  @override
  String get freshFit => 'Vừa khung';

  @override
  String get freshZoomIn => 'Phóng to';

  @override
  String get freshZoomOut => 'Thu nhỏ';

  @override
  String get freshPick => 'Chọn tình trạng này';

  @override
  String freshPickSide(String side) {
    return 'Chọn $side';
  }

  @override
  String get freshReset => 'Đặt lại';

  @override
  String get freshPairHint =>
      'Chạm hai lần hoặc dùng hai ngón để zoom từng ảnh.';

  @override
  String get freshError => 'Không tải được ảnh.';

  @override
  String get freshView => 'Xem ảnh';

  @override
  String get allergyIngredientHint => 'Kiểm tra thành phần trên nhãn';
}
