import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppL10n
/// returned by `AppL10n.of(context)`.
///
/// Applications need to include `AppL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppL10n.localizationsDelegates,
///   supportedLocales: AppL10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppL10n.supportedLocales
/// property.
abstract class AppL10n {
  AppL10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppL10n of(BuildContext context) {
    return Localizations.of<AppL10n>(context, AppL10n)!;
  }

  static const LocalizationsDelegate<AppL10n> delegate = _AppL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @mealWeekdaySettings.
  ///
  /// In vi, this message translates to:
  /// **'Chọn bữa theo từng thứ'**
  String get mealWeekdaySettings;

  /// No description provided for @mealScheduleOff.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua theo lịch cá nhân'**
  String get mealScheduleOff;

  /// No description provided for @mealProjectedEnough.
  ///
  /// In vi, this message translates to:
  /// **'Đủ nguyên liệu chính sau khi giữ phần cho các bữa khác'**
  String get mealProjectedEnough;

  /// No description provided for @mealProjectedMissing.
  ///
  /// In vi, this message translates to:
  /// **'Cần mua thêm {count} nguyên liệu'**
  String mealProjectedMissing(int count);

  /// No description provided for @fridgeCaptureTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chụp tủ lạnh'**
  String get fridgeCaptureTitle;

  /// No description provided for @fridgeCaptureSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chụp một ngăn tủ hoặc chọn ảnh có sẵn. Bạn duyệt từng món trước khi nhập kho.'**
  String get fridgeCaptureSubtitle;

  /// No description provided for @fridgeCaptureMode.
  ///
  /// In vi, this message translates to:
  /// **'Tủ lạnh'**
  String get fridgeCaptureMode;

  /// No description provided for @fridgeCaptureGuide.
  ///
  /// In vi, this message translates to:
  /// **'Chụp ngang tầm một ngăn tủ, để từng món nhìn rõ trong khung.'**
  String get fridgeCaptureGuide;

  /// No description provided for @fridgeCaptureBusy.
  ///
  /// In vi, this message translates to:
  /// **'Đang nhận diện nguyên liệu…'**
  String get fridgeCaptureBusy;

  /// No description provided for @fridgeCaptureFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thể phân tích ảnh'**
  String get fridgeCaptureFailed;

  /// No description provided for @fridgeServiceUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Nhận diện đang gián đoạn'**
  String get fridgeServiceUnavailable;

  /// No description provided for @fridgeServiceHint.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thể kết nối dịch vụ nhận diện. Thử lại sau hoặc nhập nguyên liệu bằng tay.'**
  String get fridgeServiceHint;

  /// No description provided for @fridgeNothingAdded.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh này chưa làm thay đổi kho.'**
  String get fridgeNothingAdded;

  /// No description provided for @fridgeAiUnsure.
  ///
  /// In vi, this message translates to:
  /// **'AI chưa chắc · Kiểm tra tên'**
  String get fridgeAiUnsure;

  /// No description provided for @fridgeOpaque.
  ///
  /// In vi, this message translates to:
  /// **'Không nhìn thấy đồ trong hộp kín. Chạm để thêm tay.'**
  String get fridgeOpaque;

  /// No description provided for @fridgeCropTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cắt ảnh'**
  String get fridgeCropTitle;

  /// No description provided for @fridgeCropHelp.
  ///
  /// In vi, this message translates to:
  /// **'Kéo để di chuyển, chụm hai ngón để thu phóng.'**
  String get fridgeCropHelp;

  /// No description provided for @fridgeCropSave.
  ///
  /// In vi, this message translates to:
  /// **'Dùng ảnh này'**
  String get fridgeCropSave;

  /// No description provided for @fridgeCropRemove.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ ảnh'**
  String get fridgeCropRemove;

  /// No description provided for @fridgeCropError.
  ///
  /// In vi, this message translates to:
  /// **'Không thể mở ảnh. Hãy thử chụp lại.'**
  String get fridgeCropError;

  /// No description provided for @fridgeCropHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm vào ảnh từng món để chỉnh khung trước khi nhập kho.'**
  String get fridgeCropHint;

  /// No description provided for @fridgeCropReset.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại khung'**
  String get fridgeCropReset;

  /// No description provided for @fridgeCropZoom.
  ///
  /// In vi, this message translates to:
  /// **'Thu phóng'**
  String get fridgeCropZoom;

  /// No description provided for @fridgeReviewIntro.
  ///
  /// In vi, this message translates to:
  /// **'Chọn những món muốn nhập kho. Chạm bút chì để sửa tên hoặc lượng thực có.'**
  String get fridgeReviewIntro;

  /// No description provided for @fridgeCaptureRetryHint.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra kết nối rồi thử lại, hoặc nhập tay. Chưa có món nào được thêm vào kho.'**
  String get fridgeCaptureRetryHint;

  /// No description provided for @availabilityRequired.
  ///
  /// In vi, this message translates to:
  /// **'Cần'**
  String get availabilityRequired;

  /// No description provided for @availabilityPantry.
  ///
  /// In vi, this message translates to:
  /// **'Trong tủ'**
  String get availabilityPantry;

  /// No description provided for @availabilityMissing.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu'**
  String get availabilityMissing;

  /// No description provided for @availabilityUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xác định'**
  String get availabilityUnknown;

  /// No description provided for @dishVegetarianConflict.
  ///
  /// In vi, this message translates to:
  /// **'Món không phù hợp với chế độ ăn chay'**
  String get dishVegetarianConflict;

  /// No description provided for @availabilitySufficient.
  ///
  /// In vi, this message translates to:
  /// **'Đủ'**
  String get availabilitySufficient;

  /// No description provided for @availabilityShortage.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu nguyên liệu'**
  String get availabilityShortage;

  /// No description provided for @availabilityDemo.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu minh họa — không phải tủ thực tế'**
  String get availabilityDemo;

  /// No description provided for @dishReadyCount.
  ///
  /// In vi, this message translates to:
  /// **'Đủ {ready}/{total} nguyên liệu chính'**
  String dishReadyCount(int ready, int total);

  /// No description provided for @dishStockOnHand.
  ///
  /// In vi, this message translates to:
  /// **'Có {amount}'**
  String dishStockOnHand(String amount);

  /// No description provided for @dishStockAbsent.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có'**
  String get dishStockAbsent;

  /// No description provided for @dishSeasoningCount.
  ///
  /// In vi, this message translates to:
  /// **'Gia vị & rau thơm ({count})'**
  String dishSeasoningCount(int count);

  /// No description provided for @appName.
  ///
  /// In vi, this message translates to:
  /// **'SweepFood'**
  String get appName;

  /// No description provided for @navHome.
  ///
  /// In vi, this message translates to:
  /// **'Trang chủ'**
  String get navHome;

  /// No description provided for @navPantry.
  ///
  /// In vi, this message translates to:
  /// **'Kho'**
  String get navPantry;

  /// No description provided for @navSuggestions.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý'**
  String get navSuggestions;

  /// No description provided for @navShopping.
  ///
  /// In vi, this message translates to:
  /// **'Mua sắm'**
  String get navShopping;

  /// No description provided for @navProfile.
  ///
  /// In vi, this message translates to:
  /// **'Cá nhân'**
  String get navProfile;

  /// No description provided for @commonRetry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get commonRetry;

  /// No description provided for @commonUndo.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tác'**
  String get commonUndo;

  /// No description provided for @commonRecommended.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý'**
  String get commonRecommended;

  /// No description provided for @commonAllow.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép'**
  String get commonAllow;

  /// No description provided for @commonNotNow.
  ///
  /// In vi, this message translates to:
  /// **'Không phải bây giờ'**
  String get commonNotNow;

  /// No description provided for @commonCancel.
  ///
  /// In vi, this message translates to:
  /// **'Hủy'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu'**
  String get commonSave;

  /// No description provided for @commonDone.
  ///
  /// In vi, this message translates to:
  /// **'Xong'**
  String get commonDone;

  /// No description provided for @commonClose.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get commonClose;

  /// No description provided for @commonDelete.
  ///
  /// In vi, this message translates to:
  /// **'Xoá'**
  String get commonDelete;

  /// No description provided for @commonEdit.
  ///
  /// In vi, this message translates to:
  /// **'Sửa'**
  String get commonEdit;

  /// No description provided for @commonContinue.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get commonContinue;

  /// No description provided for @commonSkip.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua'**
  String get commonSkip;

  /// No description provided for @tierEatSoon.
  ///
  /// In vi, this message translates to:
  /// **'Nhiệt độ phòng'**
  String get tierEatSoon;

  /// No description provided for @tierEatSoonShort.
  ///
  /// In vi, this message translates to:
  /// **'Nhiệt độ phòng'**
  String get tierEatSoonShort;

  /// No description provided for @leftoverLimit.
  ///
  /// In vi, this message translates to:
  /// **'Đã nấu {count} phần. Chỉ lưu số phần còn lại.'**
  String leftoverLimit(String count);

  /// No description provided for @cookedOnly.
  ///
  /// In vi, this message translates to:
  /// **'Đã nấu'**
  String get cookedOnly;

  /// No description provided for @tierFridge.
  ///
  /// In vi, this message translates to:
  /// **'Ngăn mát'**
  String get tierFridge;

  /// No description provided for @tierFreezer.
  ///
  /// In vi, this message translates to:
  /// **'Ngăn đông'**
  String get tierFreezer;

  /// No description provided for @tierPantryShelf.
  ///
  /// In vi, this message translates to:
  /// **'Kệ đồ khô'**
  String get tierPantryShelf;

  /// No description provided for @pantrySortPriority.
  ///
  /// In vi, this message translates to:
  /// **'Cận hạn'**
  String get pantrySortPriority;

  /// No description provided for @pantrySortName.
  ///
  /// In vi, this message translates to:
  /// **'Tên A–Z'**
  String get pantrySortName;

  /// No description provided for @pantrySortRecent.
  ///
  /// In vi, this message translates to:
  /// **'Mới thêm'**
  String get pantrySortRecent;

  /// No description provided for @pantrySourceLabelScan.
  ///
  /// In vi, this message translates to:
  /// **'Quét tem nhãn'**
  String get pantrySourceLabelScan;

  /// No description provided for @pantrySourceReceiptScan.
  ///
  /// In vi, this message translates to:
  /// **'Quét hóa đơn'**
  String get pantrySourceReceiptScan;

  /// No description provided for @pantrySourceVoice.
  ///
  /// In vi, this message translates to:
  /// **'Nhập bằng giọng nói'**
  String get pantrySourceVoice;

  /// No description provided for @pantrySourceManual.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tay'**
  String get pantrySourceManual;

  /// No description provided for @pantrySourceCooked.
  ///
  /// In vi, this message translates to:
  /// **'Thức ăn đã nấu'**
  String get pantrySourceCooked;

  /// No description provided for @cookModeExact.
  ///
  /// In vi, this message translates to:
  /// **'Dùng đúng định lượng'**
  String get cookModeExact;

  /// No description provided for @cookModeExactDesc.
  ///
  /// In vi, this message translates to:
  /// **'Trừ kho theo công thức'**
  String get cookModeExactDesc;

  /// No description provided for @cookModeHalf.
  ///
  /// In vi, this message translates to:
  /// **'Dùng một nửa'**
  String get cookModeHalf;

  /// No description provided for @cookModeHalfDesc.
  ///
  /// In vi, this message translates to:
  /// **'Trừ 50% lượng dự kiến'**
  String get cookModeHalfDesc;

  /// No description provided for @cookModeAll.
  ///
  /// In vi, this message translates to:
  /// **'Dùng hết những gì đang có'**
  String get cookModeAll;

  /// No description provided for @cookModeAllDesc.
  ///
  /// In vi, this message translates to:
  /// **'Đưa các nguyên liệu này về 0'**
  String get cookModeAllDesc;

  /// No description provided for @cookModeCustom.
  ///
  /// In vi, this message translates to:
  /// **'Tự điều chỉnh'**
  String get cookModeCustom;

  /// No description provided for @cookModeCustomDesc.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh từng nguyên liệu'**
  String get cookModeCustomDesc;

  /// No description provided for @mealSlotBreakfast.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get mealSlotBreakfast;

  /// No description provided for @mealSlotLunch.
  ///
  /// In vi, this message translates to:
  /// **'Trưa'**
  String get mealSlotLunch;

  /// No description provided for @mealSlotDinner.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get mealSlotDinner;

  /// No description provided for @mealSlotSnack.
  ///
  /// In vi, this message translates to:
  /// **'Ăn vặt'**
  String get mealSlotSnack;

  /// No description provided for @mealTypeBreakfast.
  ///
  /// In vi, this message translates to:
  /// **'Bữa sáng'**
  String get mealTypeBreakfast;

  /// No description provided for @mealTypeLunch.
  ///
  /// In vi, this message translates to:
  /// **'Bữa trưa'**
  String get mealTypeLunch;

  /// No description provided for @mealTypeDinner.
  ///
  /// In vi, this message translates to:
  /// **'Bữa tối'**
  String get mealTypeDinner;

  /// No description provided for @reportPeriodWeek.
  ///
  /// In vi, this message translates to:
  /// **'Tuần này'**
  String get reportPeriodWeek;

  /// No description provided for @reportPeriodMonth.
  ///
  /// In vi, this message translates to:
  /// **'Tháng này'**
  String get reportPeriodMonth;

  /// No description provided for @dietBalanced.
  ///
  /// In vi, this message translates to:
  /// **'Cân bằng'**
  String get dietBalanced;

  /// No description provided for @dietBalancedDesc.
  ///
  /// In vi, this message translates to:
  /// **'Đủ nhóm chất, không thiên lệch'**
  String get dietBalancedDesc;

  /// No description provided for @dietHighProtein.
  ///
  /// In vi, this message translates to:
  /// **'Nhiều protein'**
  String get dietHighProtein;

  /// No description provided for @dietHighProteinDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên thịt, cá, trứng, đậu'**
  String get dietHighProteinDesc;

  /// No description provided for @dietLowCalorie.
  ///
  /// In vi, this message translates to:
  /// **'Ít năng lượng'**
  String get dietLowCalorie;

  /// No description provided for @dietLowCalorieDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên món dưới 400 kcal / khẩu phần'**
  String get dietLowCalorieDesc;

  /// No description provided for @dietMoreVeg.
  ///
  /// In vi, this message translates to:
  /// **'Nhiều rau'**
  String get dietMoreVeg;

  /// No description provided for @dietMoreVegDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên món giàu rau củ, chất xơ'**
  String get dietMoreVegDesc;

  /// No description provided for @macroEnergy.
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng'**
  String get macroEnergy;

  /// No description provided for @macroProtein.
  ///
  /// In vi, this message translates to:
  /// **'Đạm'**
  String get macroProtein;

  /// No description provided for @macroCarb.
  ///
  /// In vi, this message translates to:
  /// **'Tinh bột'**
  String get macroCarb;

  /// No description provided for @macroFat.
  ///
  /// In vi, this message translates to:
  /// **'Chất béo'**
  String get macroFat;

  /// No description provided for @macroKcal.
  ///
  /// In vi, this message translates to:
  /// **'{kcal} kcal'**
  String macroKcal(int kcal);

  /// No description provided for @macroGrams.
  ///
  /// In vi, this message translates to:
  /// **'{grams}g'**
  String macroGrams(int grams);

  /// No description provided for @scoreBadgeLabel.
  ///
  /// In vi, this message translates to:
  /// **'ĐIỂM GỢI Ý'**
  String get scoreBadgeLabel;

  /// No description provided for @confidenceNeedsReview.
  ///
  /// In vi, this message translates to:
  /// **'Cần kiểm tra'**
  String get confidenceNeedsReview;

  /// No description provided for @wastePillPeriodThisMonth.
  ///
  /// In vi, this message translates to:
  /// **'tháng này'**
  String get wastePillPeriodThisMonth;

  /// No description provided for @wastePillCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} nguyên liệu'**
  String wastePillCount(int count);

  /// No description provided for @wastePillUsedBeforeExpiry.
  ///
  /// In vi, this message translates to:
  /// **'\nđã dùng trước hạn {period}'**
  String wastePillUsedBeforeExpiry(String period);

  /// No description provided for @wastePillUsedBeforeExpiryWithKg.
  ///
  /// In vi, this message translates to:
  /// **'\nđã dùng trước hạn {period} · ≈ {kg} kg tránh bỏ phí'**
  String wastePillUsedBeforeExpiryWithKg(String period, String kg);

  /// No description provided for @expiryNone.
  ///
  /// In vi, this message translates to:
  /// **'Không có hạn'**
  String get expiryNone;

  /// No description provided for @expiryOverdueDays.
  ///
  /// In vi, this message translates to:
  /// **'Quá hạn {days} ngày'**
  String expiryOverdueDays(int days);

  /// No description provided for @expiryToday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get expiryToday;

  /// No description provided for @expiryInDays.
  ///
  /// In vi, this message translates to:
  /// **'Còn {days} ngày'**
  String expiryInDays(int days);

  /// No description provided for @expiryInMonths.
  ///
  /// In vi, this message translates to:
  /// **'Còn {months} tháng'**
  String expiryInMonths(int months);

  /// No description provided for @expiryInYears.
  ///
  /// In vi, this message translates to:
  /// **'Còn {years} năm'**
  String expiryInYears(int years);

  /// No description provided for @failNetwork.
  ///
  /// In vi, this message translates to:
  /// **'Không có kết nối mạng. Kiểm tra lại và thử lại.'**
  String get failNetwork;

  /// No description provided for @failTimeout.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ phản hồi quá lâu. Vui lòng thử lại.'**
  String get failTimeout;

  /// No description provided for @failUnauthorized.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin đăng nhập không hợp lệ. Đăng nhập lại nhé.'**
  String get failUnauthorized;

  /// No description provided for @failForbidden.
  ///
  /// In vi, this message translates to:
  /// **'Bạn không có quyền thực hiện thao tác này.'**
  String get failForbidden;

  /// No description provided for @failQuota.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã dùng hết lượt cho tính năng này trong tháng.'**
  String get failQuota;

  /// No description provided for @failParse.
  ///
  /// In vi, this message translates to:
  /// **'Dữ liệu trả về không đúng định dạng.'**
  String get failParse;

  /// No description provided for @failUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Đã xảy ra lỗi không mong muốn.'**
  String get failUnknown;

  /// No description provided for @failUnsupportedIngredient.
  ///
  /// In vi, this message translates to:
  /// **'Thực phẩm này app chưa hỗ trợ'**
  String get failUnsupportedIngredient;

  /// No description provided for @ingredientUnsupportedRetry.
  ///
  /// In vi, this message translates to:
  /// **'Thực phẩm này app chưa hỗ trợ, thử lại sau'**
  String get ingredientUnsupportedRetry;

  /// No description provided for @scanRemoveUnsupportedHint.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ các thực phẩm chưa hỗ trợ để tiếp tục'**
  String get scanRemoveUnsupportedHint;

  /// No description provided for @permCameraTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép dùng máy ảnh'**
  String get permCameraTitle;

  /// No description provided for @permMicTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cho phép dùng micro'**
  String get permMicTitle;

  /// No description provided for @permCameraDesc.
  ///
  /// In vi, this message translates to:
  /// **'SweepFood cần máy ảnh để quét tem nhãn và hóa đơn. Ảnh chỉ dùng để trích xuất thông tin nguyên liệu, không lưu lại nếu bạn không xác nhận.'**
  String get permCameraDesc;

  /// No description provided for @permMicDesc.
  ///
  /// In vi, this message translates to:
  /// **'SweepFood cần micro để nhận diện giọng nói khi bạn đọc danh sách nguyên liệu. Âm thanh chỉ được xử lý để bóc tách thông tin.'**
  String get permMicDesc;

  /// No description provided for @permCameraSettingsHint.
  ///
  /// In vi, this message translates to:
  /// **'Hãy bật quyền Máy ảnh trong Cài đặt để quét.'**
  String get permCameraSettingsHint;

  /// No description provided for @permMicSettingsHint.
  ///
  /// In vi, this message translates to:
  /// **'Hãy bật quyền Micro trong Cài đặt để nói.'**
  String get permMicSettingsHint;

  /// No description provided for @permCameraRetryHint.
  ///
  /// In vi, this message translates to:
  /// **'Chưa cấp quyền Máy ảnh — hãy thử lại và chọn \"Cho phép\".'**
  String get permCameraRetryHint;

  /// No description provided for @permMicRetryHint.
  ///
  /// In vi, this message translates to:
  /// **'Chưa cấp quyền Micro — hãy thử lại và chọn \"Cho phép\".'**
  String get permMicRetryHint;

  /// No description provided for @permOpenSettings.
  ///
  /// In vi, this message translates to:
  /// **'Mở Cài đặt'**
  String get permOpenSettings;

  /// No description provided for @permFinePrint.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể đổi trong Cài đặt bất cứ lúc nào.'**
  String get permFinePrint;

  /// No description provided for @commonConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get commonConfirm;

  /// No description provided for @commonBuyShort.
  ///
  /// In vi, this message translates to:
  /// **'+ Mua'**
  String get commonBuyShort;

  /// No description provided for @cookUpdateFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không cập nhật được kho. Thử lại.'**
  String get cookUpdateFailed;

  /// No description provided for @cookConfirmTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đã nấu “{name}”?'**
  String cookConfirmTitle(String name);

  /// No description provided for @cookConfirmSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Bên dưới là lượng theo công thức. Chọn lượng thực tế đã dùng để trừ kho.'**
  String get cookConfirmSubtitle;

  /// No description provided for @cookExactWithServings.
  ///
  /// In vi, this message translates to:
  /// **'Trừ kho theo công thức ({servings} phần)'**
  String cookExactWithServings(num servings);

  /// No description provided for @customUsageTitle.
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh lượng đã dùng'**
  String get customUsageTitle;

  /// No description provided for @cookPartialStockNotice.
  ///
  /// In vi, this message translates to:
  /// **'Kho chưa đủ theo công thức. Chọn lượng thực tế đã dùng; nguyên liệu không có trong kho sẽ không bị trừ.'**
  String get cookPartialStockNotice;

  /// No description provided for @cookNoTrackedStock.
  ///
  /// In vi, this message translates to:
  /// **'Không có lô nguyên liệu phù hợp trong kho. Xác nhận chỉ ghi nhận món đã nấu, không trừ kho.'**
  String get cookNoTrackedStock;

  /// No description provided for @cookPreviewUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được nguyên liệu để cập nhật kho. Hãy thử lại.'**
  String get cookPreviewUnavailable;

  /// No description provided for @leftoverTitle.
  ///
  /// In vi, this message translates to:
  /// **'Còn dư món ăn?'**
  String get leftoverTitle;

  /// No description provided for @leftoverSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Lưu món đã nấu vào ngăn mát và chọn hạn dùng.'**
  String get leftoverSubtitle;

  /// No description provided for @leftoverServingsLabel.
  ///
  /// In vi, this message translates to:
  /// **'Số khẩu phần còn'**
  String get leftoverServingsLabel;

  /// No description provided for @servingsCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} phần'**
  String servingsCount(int count);

  /// No description provided for @leftoverReminderLabel.
  ///
  /// In vi, this message translates to:
  /// **'Hạn dùng dự kiến'**
  String get leftoverReminderLabel;

  /// No description provided for @leftoverReminderInDays.
  ///
  /// In vi, this message translates to:
  /// **'Sau {days} ngày'**
  String leftoverReminderInDays(int days);

  /// No description provided for @leftoverSafetyNote.
  ///
  /// In vi, this message translates to:
  /// **'Thức ăn đã nấu nên dùng trong 1–2 ngày. Kiểm tra mùi và trạng thái trước khi ăn.'**
  String get leftoverSafetyNote;

  /// No description provided for @leftoverSaveCta.
  ///
  /// In vi, this message translates to:
  /// **'Lưu phần thừa'**
  String get leftoverSaveCta;

  /// No description provided for @leftoverSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu phần thừa vào kho'**
  String get leftoverSaved;

  /// No description provided for @leftoverSaveFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được. Thử lại.'**
  String get leftoverSaveFailed;

  /// No description provided for @cookResultTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật kho'**
  String get cookResultTitle;

  /// No description provided for @cookResultSaveLeftovers.
  ///
  /// In vi, this message translates to:
  /// **'Lưu phần ăn thừa'**
  String get cookResultSaveLeftovers;

  /// No description provided for @cookResultViewPantry.
  ///
  /// In vi, this message translates to:
  /// **'Xem kho'**
  String get cookResultViewPantry;

  /// No description provided for @cookResultWasteKgSuffix.
  ///
  /// In vi, this message translates to:
  /// **' · {kg} thực phẩm'**
  String cookResultWasteKgSuffix(String kg);

  /// No description provided for @cookResultUsedNearExpiryPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Bạn vừa tận dụng '**
  String get cookResultUsedNearExpiryPrefix;

  /// No description provided for @cookResultUsedNearExpiryCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} nguyên liệu cận hạn'**
  String cookResultUsedNearExpiryCount(int count);

  /// No description provided for @cookResultChangesHeader.
  ///
  /// In vi, this message translates to:
  /// **'THAY ĐỔI TRONG KHO'**
  String get cookResultChangesHeader;

  /// No description provided for @cookResultLowStock.
  ///
  /// In vi, this message translates to:
  /// **'{names} sắp hết'**
  String cookResultLowStock(String names);

  /// No description provided for @commonNotChosen.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn'**
  String get commonNotChosen;

  /// No description provided for @daysCount.
  ///
  /// In vi, this message translates to:
  /// **'{days} ngày'**
  String daysCount(int days);

  /// No description provided for @daysApprox.
  ///
  /// In vi, this message translates to:
  /// **'~{days} ngày'**
  String daysApprox(int days);

  /// No description provided for @tierAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get tierAll;

  /// No description provided for @pantryTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kho thực phẩm'**
  String get pantryTitle;

  /// No description provided for @pantrySortPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Sắp xếp: {label}'**
  String pantrySortPrefix(String label);

  /// No description provided for @pantryAddIngredient.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nguyên liệu'**
  String get pantryAddIngredient;

  /// No description provided for @pantrySearchHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm trong tủ bếp…'**
  String get pantrySearchHint;

  /// No description provided for @pantryNoResults.
  ///
  /// In vi, this message translates to:
  /// **'Không có kết quả'**
  String get pantryNoResults;

  /// No description provided for @pantryNoResultsBody.
  ///
  /// In vi, this message translates to:
  /// **'Thử đổi bộ lọc hoặc từ khóa khác.'**
  String get pantryNoResultsBody;

  /// No description provided for @pantryEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tủ bếp đang trống'**
  String get pantryEmptyTitle;

  /// No description provided for @pantryEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nguyên liệu đầu tiên để nhận gợi ý món.'**
  String get pantryEmptyBody;

  /// No description provided for @pantrySectionNear.
  ///
  /// In vi, this message translates to:
  /// **'Cần dùng sớm'**
  String get pantrySectionNear;

  /// No description provided for @pantrySectionAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get pantrySectionAll;

  /// No description provided for @pantrySectionRest.
  ///
  /// In vi, this message translates to:
  /// **'Còn hạn'**
  String get pantrySectionRest;

  /// No description provided for @pantryConsumedAll.
  ///
  /// In vi, this message translates to:
  /// **'Đã dùng hết {name}'**
  String pantryConsumedAll(String name);

  /// No description provided for @pantryUpdateFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không cập nhật được. Thử lại.'**
  String get pantryUpdateFailed;

  /// No description provided for @pantryDeleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xóa nguyên liệu?'**
  String get pantryDeleteTitle;

  /// No description provided for @pantryDeleteBody.
  ///
  /// In vi, this message translates to:
  /// **'“{name}” sẽ bị xóa khỏi kho.'**
  String pantryDeleteBody(String name);

  /// No description provided for @pantryDeleted.
  ///
  /// In vi, this message translates to:
  /// **'Đã xóa {name}'**
  String pantryDeleted(String name);

  /// No description provided for @pantryDeleteFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không xóa được. Thử lại.'**
  String get pantryDeleteFailed;

  /// No description provided for @pantryNotFoundTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy nguyên liệu'**
  String get pantryNotFoundTitle;

  /// No description provided for @pantryNotFoundBody.
  ///
  /// In vi, this message translates to:
  /// **'Có thể nó đã được dùng hết hoặc đã xóa khỏi kho.'**
  String get pantryNotFoundBody;

  /// No description provided for @pantryDeleteMenu.
  ///
  /// In vi, this message translates to:
  /// **'Xóa khỏi kho'**
  String get pantryDeleteMenu;

  /// No description provided for @pantryStatQuantity.
  ///
  /// In vi, this message translates to:
  /// **'Số lượng'**
  String get pantryStatQuantity;

  /// No description provided for @pantryStatExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Hạn dùng'**
  String get pantryStatExpiry;

  /// No description provided for @pantryStatPrice.
  ///
  /// In vi, this message translates to:
  /// **'Giá'**
  String get pantryStatPrice;

  /// No description provided for @pantryStatStorage.
  ///
  /// In vi, this message translates to:
  /// **'Bảo quản'**
  String get pantryStatStorage;

  /// No description provided for @pantryFindDishes.
  ///
  /// In vi, this message translates to:
  /// **'Tìm món nấu từ nguyên liệu này'**
  String get pantryFindDishes;

  /// No description provided for @pantryDetailLocation.
  ///
  /// In vi, this message translates to:
  /// **'Vị trí bảo quản'**
  String get pantryDetailLocation;

  /// No description provided for @pantryDetailAdded.
  ///
  /// In vi, this message translates to:
  /// **'Ngày thêm'**
  String get pantryDetailAdded;

  /// No description provided for @pantryDetailPacked.
  ///
  /// In vi, this message translates to:
  /// **'Ngày đóng gói / mua'**
  String get pantryDetailPacked;

  /// No description provided for @pantryDetailSource.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn nhập'**
  String get pantryDetailSource;

  /// No description provided for @pantryDetailShelfRef.
  ///
  /// In vi, this message translates to:
  /// **'Bảo quản tham khảo'**
  String get pantryDetailShelfRef;

  /// No description provided for @pantryDetailCardTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết'**
  String get pantryDetailCardTitle;

  /// No description provided for @pantryAdjust.
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh'**
  String get pantryAdjust;

  /// No description provided for @pantryConsumeAll.
  ///
  /// In vi, this message translates to:
  /// **'Đã dùng hết'**
  String get pantryConsumeAll;

  /// No description provided for @pantryItemUpdated.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật {name}'**
  String pantryItemUpdated(String name);

  /// No description provided for @pantryItemAdded.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {name} vào kho'**
  String pantryItemAdded(String name);

  /// No description provided for @pantrySaveFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không lưu được. Kiểm tra lại thông tin.'**
  String get pantrySaveFailed;

  /// No description provided for @pantryEditTitle.
  ///
  /// In vi, this message translates to:
  /// **'Sửa nguyên liệu'**
  String get pantryEditTitle;

  /// No description provided for @pantryAddTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nguyên liệu'**
  String get pantryAddTitle;

  /// No description provided for @pantryFieldName.
  ///
  /// In vi, this message translates to:
  /// **'Tên nguyên liệu'**
  String get pantryFieldName;

  /// No description provided for @pantryFieldNameHint.
  ///
  /// In vi, this message translates to:
  /// **'VD: Cà chua bi'**
  String get pantryFieldNameHint;

  /// No description provided for @pantryFieldCategory.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm thực phẩm'**
  String get pantryFieldCategory;

  /// No description provided for @pantryFieldCategoryHint.
  ///
  /// In vi, this message translates to:
  /// **'VD: Rau củ'**
  String get pantryFieldCategoryHint;

  /// No description provided for @pantryFieldCategoryAuto.
  ///
  /// In vi, this message translates to:
  /// **'Tự động nhận diện khi thực phẩm được hỗ trợ'**
  String get pantryFieldCategoryAuto;

  /// No description provided for @pantryFieldStorage.
  ///
  /// In vi, this message translates to:
  /// **'Nơi bảo quản'**
  String get pantryFieldStorage;

  /// No description provided for @pantryFieldExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Hạn sử dụng'**
  String get pantryFieldExpiry;

  /// No description provided for @pantryFieldPrice.
  ///
  /// In vi, this message translates to:
  /// **'Giá (tùy chọn)'**
  String get pantryFieldPrice;

  /// No description provided for @pantrySaveChanges.
  ///
  /// In vi, this message translates to:
  /// **'Lưu thay đổi'**
  String get pantrySaveChanges;

  /// No description provided for @pantryAddToPantry.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào kho'**
  String get pantryAddToPantry;

  /// No description provided for @adjustQtyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật số lượng — {name}'**
  String adjustQtyTitle(String name);

  /// No description provided for @adjustQtySubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Hiện có: {qty} · {tier}'**
  String adjustQtySubtitle(String qty, String tier);

  /// No description provided for @adjustQtyPartial.
  ///
  /// In vi, this message translates to:
  /// **'Dùng một phần'**
  String get adjustQtyPartial;

  /// No description provided for @adjustQtyAll.
  ///
  /// In vi, this message translates to:
  /// **'Dùng hết'**
  String get adjustQtyAll;

  /// No description provided for @adjustQtyRemaining.
  ///
  /// In vi, this message translates to:
  /// **'Còn lại sau khi dùng'**
  String get adjustQtyRemaining;

  /// No description provided for @onbDietTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn muốn ăn theo hướng nào?'**
  String get onbDietTitle;

  /// No description provided for @onbDietSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Dùng để xếp hạng gợi ý món. Có thể đổi bất cứ lúc nào trong Cài đặt.'**
  String get onbDietSubtitle;

  /// No description provided for @onbLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get onbLater;

  /// No description provided for @onbMethodScan.
  ///
  /// In vi, this message translates to:
  /// **'Quét'**
  String get onbMethodScan;

  /// No description provided for @onbMethodVoice.
  ///
  /// In vi, this message translates to:
  /// **'Nói'**
  String get onbMethodVoice;

  /// No description provided for @onbMethodManual.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tay'**
  String get onbMethodManual;

  /// No description provided for @onbPantryTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nguyên liệu chỉ trong vài giây'**
  String get onbPantryTitle;

  /// No description provided for @onbPantryBody.
  ///
  /// In vi, this message translates to:
  /// **'Quét tem nhãn hoặc hóa đơn để lấy sẵn tên, khối lượng, hạn dùng. Bận tay thì đọc bằng giọng nói. Không có bao bì thì nhập tay thật nhanh.'**
  String get onbPantryBody;

  /// No description provided for @onbPantryCta.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nguyên liệu đầu tiên'**
  String get onbPantryCta;

  /// No description provided for @suggestionsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý cho bạn'**
  String get suggestionsTitle;

  /// No description provided for @suggestionsEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đủ nguyên liệu để gợi ý'**
  String get suggestionsEmptyTitle;

  /// No description provided for @suggestionsEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vài nguyên liệu vào kho để nhận 3–5 gợi ý món.'**
  String get suggestionsEmptyBody;

  /// No description provided for @suggestionsCaption.
  ///
  /// In vi, this message translates to:
  /// **'{count} món hợp nhất với tủ bếp hiện tại · ưu tiên đồ cận hạn'**
  String suggestionsCaption(int count);

  /// No description provided for @suggestionsFilteredCaption.
  ///
  /// In vi, this message translates to:
  /// **'{visible}/{total} món {filter, select, readyToCook{đủ nấu ngay} nearExpiry{dùng đồ cận hạn} quick{nấu trong ≤ 20 phút} other{phù hợp}}'**
  String suggestionsFilteredCaption(int visible, int total, String filter);

  /// No description provided for @suggestionsWhyScore.
  ///
  /// In vi, this message translates to:
  /// **'Vì sao điểm này?'**
  String get suggestionsWhyScore;

  /// No description provided for @chipUseNearExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Dùng {count} đồ cận hạn'**
  String chipUseNearExpiry(int count);

  /// No description provided for @chipAvailable.
  ///
  /// In vi, this message translates to:
  /// **'Có sẵn {percent}%'**
  String chipAvailable(int percent);

  /// No description provided for @chipToBuy.
  ///
  /// In vi, this message translates to:
  /// **'Ước tính thiếu {count}'**
  String chipToBuy(int count);

  /// No description provided for @chipNoBuy.
  ///
  /// In vi, this message translates to:
  /// **'Không cần mua'**
  String get chipNoBuy;

  /// No description provided for @scoreSheetTitle.
  ///
  /// In vi, this message translates to:
  /// **'Vì sao “{name}” đạt {score} điểm?'**
  String scoreSheetTitle(String name, int score);

  /// No description provided for @scoreFormula.
  ///
  /// In vi, this message translates to:
  /// **'Điểm = 0.4·E + 0.3·A + 0.2·P + 0.1·U'**
  String get scoreFormula;

  /// No description provided for @scoreCompE.
  ///
  /// In vi, this message translates to:
  /// **'Dùng đồ cận hạn'**
  String get scoreCompE;

  /// No description provided for @scoreCompA.
  ///
  /// In vi, this message translates to:
  /// **'Tỉ lệ nguyên liệu có sẵn'**
  String get scoreCompA;

  /// No description provided for @scoreCompP.
  ///
  /// In vi, this message translates to:
  /// **'Hợp khẩu phần và sở thích'**
  String get scoreCompP;

  /// No description provided for @scoreCompU.
  ///
  /// In vi, this message translates to:
  /// **'Ít phải mua thêm'**
  String get scoreCompU;

  /// No description provided for @scoreReasonENone.
  ///
  /// In vi, this message translates to:
  /// **'Không dùng nguyên liệu cận hạn nào'**
  String get scoreReasonENone;

  /// No description provided for @scoreReasonE.
  ///
  /// In vi, this message translates to:
  /// **'Dùng {count} nguyên liệu cận hạn: {list}'**
  String scoreReasonE(int count, String list);

  /// No description provided for @scoreReasonA.
  ///
  /// In vi, this message translates to:
  /// **'{percent}% nguyên liệu đã có trong tủ bếp'**
  String scoreReasonA(int percent);

  /// No description provided for @scoreReasonP.
  ///
  /// In vi, this message translates to:
  /// **'{servings} khẩu phần · {kcal} kcal · {minutes} phút'**
  String scoreReasonP(int servings, int kcal, int minutes);

  /// No description provided for @scoreReasonUNone.
  ///
  /// In vi, this message translates to:
  /// **'Không phải mua thêm nguyên liệu nào'**
  String get scoreReasonUNone;

  /// No description provided for @scoreReasonU.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ cần mua thêm {count} nguyên liệu'**
  String scoreReasonU(int count);

  /// No description provided for @dishDetailTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết món'**
  String get dishDetailTitle;

  /// No description provided for @dishIngredientsWithServings.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu · {servings} phần'**
  String dishIngredientsWithServings(int servings);

  /// No description provided for @dishSeasonings.
  ///
  /// In vi, this message translates to:
  /// **'Gia vị'**
  String get dishSeasonings;

  /// No description provided for @dishHowTo.
  ///
  /// In vi, this message translates to:
  /// **'Cách làm'**
  String get dishHowTo;

  /// No description provided for @dishServingsLabel.
  ///
  /// In vi, this message translates to:
  /// **'Khẩu phần'**
  String get dishServingsLabel;

  /// No description provided for @dishCookedThis.
  ///
  /// In vi, this message translates to:
  /// **'Đã nấu món này'**
  String get dishCookedThis;

  /// No description provided for @cartCovered.
  ///
  /// In vi, this message translates to:
  /// **'Giỏ đã đủ lượng cần mua cho khẩu phần này.'**
  String get cartCovered;

  /// No description provided for @cartPartial.
  ///
  /// In vi, this message translates to:
  /// **'Giỏ đã có một phần. Chỉ bổ sung lượng còn thiếu.'**
  String get cartPartial;

  /// No description provided for @cartSaving.
  ///
  /// In vi, this message translates to:
  /// **'Đang thêm vào giỏ…'**
  String get cartSaving;

  /// No description provided for @cartOpen.
  ///
  /// In vi, this message translates to:
  /// **'Xem giỏ'**
  String get cartOpen;

  /// No description provided for @cartChecking.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra giỏ…'**
  String get cartChecking;

  /// No description provided for @cartCheckFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xác nhận được giỏ. Bạn có thể thử lại mà không thêm trùng.'**
  String get cartCheckFailed;

  /// No description provided for @cartTopUp.
  ///
  /// In vi, this message translates to:
  /// **'Bổ sung {count} món vào giỏ'**
  String cartTopUp(int count);

  /// No description provided for @dishAddMissing.
  ///
  /// In vi, this message translates to:
  /// **'Thêm {count} món thiếu vào giỏ'**
  String dishAddMissing(int count);

  /// No description provided for @checklistNearExpiry.
  ///
  /// In vi, this message translates to:
  /// **'cận hạn'**
  String get checklistNearExpiry;

  /// No description provided for @checklistToBuy.
  ///
  /// In vi, this message translates to:
  /// **'cần mua'**
  String get checklistToBuy;

  /// No description provided for @macroEstimateNote.
  ///
  /// In vi, this message translates to:
  /// **'Ước tính theo 1 khẩu phần · nguồn Viện Dinh dưỡng Quốc gia'**
  String get macroEstimateNote;

  /// No description provided for @macroCatalogEstimateNote.
  ///
  /// In vi, this message translates to:
  /// **'Ước tính cho 1 khẩu phần theo công thức. Năng lượng thực tế có thể thay đổi theo định lượng.'**
  String get macroCatalogEstimateNote;

  /// No description provided for @macroMissingBreakdown.
  ///
  /// In vi, this message translates to:
  /// **'Có số liệu năng lượng, nhưng chưa đủ dữ liệu để chia theo đạm, tinh bột và chất béo.'**
  String get macroMissingBreakdown;

  /// No description provided for @macroUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có dữ liệu để ước tính năng lượng của món này.'**
  String get macroUnavailable;

  /// No description provided for @ingredientCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} nguyên liệu'**
  String ingredientCount(int count);

  /// No description provided for @seeAll.
  ///
  /// In vi, this message translates to:
  /// **'Xem tất cả'**
  String get seeAll;

  /// No description provided for @greetingMorning.
  ///
  /// In vi, this message translates to:
  /// **'Chào buổi sáng'**
  String get greetingMorning;

  /// No description provided for @greetingNoon.
  ///
  /// In vi, this message translates to:
  /// **'Chào buổi trưa'**
  String get greetingNoon;

  /// No description provided for @greetingAfternoon.
  ///
  /// In vi, this message translates to:
  /// **'Chào buổi chiều'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In vi, this message translates to:
  /// **'Chào buổi tối'**
  String get greetingEvening;

  /// No description provided for @homeWhatToEat.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay ăn gì?'**
  String get homeWhatToEat;

  /// No description provided for @homePantryTitle.
  ///
  /// In vi, this message translates to:
  /// **'Trong kho'**
  String get homePantryTitle;

  /// No description provided for @homeMealCooked.
  ///
  /// In vi, this message translates to:
  /// **'Đã nấu'**
  String get homeMealCooked;

  /// No description provided for @homeMealStockPercent.
  ///
  /// In vi, this message translates to:
  /// **'Đủ {percent}% nguyên liệu chính'**
  String homeMealStockPercent(int percent);

  /// No description provided for @suggestionNoRescue.
  ///
  /// In vi, this message translates to:
  /// **'Món này không dùng lô nào sắp hạn.'**
  String get suggestionNoRescue;

  /// No description provided for @homeEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kho của bạn đang trống'**
  String get homeEmptyTitle;

  /// No description provided for @homeEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vài nguyên liệu để nhận gợi ý món và nhắc hạn sử dụng.'**
  String get homeEmptyBody;

  /// No description provided for @homeAddFirst.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nguyên liệu đầu tiên'**
  String get homeAddFirst;

  /// No description provided for @homeTileSuggestDish.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý món'**
  String get homeTileSuggestDish;

  /// No description provided for @homeSuggestionCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} món phù hợp'**
  String homeSuggestionCount(int count);

  /// No description provided for @homeSuggestFallback.
  ///
  /// In vi, this message translates to:
  /// **'Món hợp tủ bếp'**
  String get homeSuggestFallback;

  /// No description provided for @homeQuickAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm nhanh'**
  String get homeQuickAdd;

  /// No description provided for @homeQuickAddSub.
  ///
  /// In vi, this message translates to:
  /// **'Tem · Hóa đơn · Giọng nói'**
  String get homeQuickAddSub;

  /// No description provided for @homeUseSoon.
  ///
  /// In vi, this message translates to:
  /// **'Cần dùng sớm'**
  String get homeUseSoon;

  /// No description provided for @homeNoNearExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Không có nguyên liệu nào cận hạn. Tủ bếp của bạn rất tươi tốt!'**
  String get homeNoNearExpiry;

  /// No description provided for @homeSuggestionsLoadFail.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được gợi ý. Kéo xuống để làm mới.'**
  String get homeSuggestionsLoadFail;

  /// No description provided for @wdMon.
  ///
  /// In vi, this message translates to:
  /// **'T2'**
  String get wdMon;

  /// No description provided for @wdTue.
  ///
  /// In vi, this message translates to:
  /// **'T3'**
  String get wdTue;

  /// No description provided for @wdWed.
  ///
  /// In vi, this message translates to:
  /// **'T4'**
  String get wdWed;

  /// No description provided for @wdThu.
  ///
  /// In vi, this message translates to:
  /// **'T5'**
  String get wdThu;

  /// No description provided for @wdFri.
  ///
  /// In vi, this message translates to:
  /// **'T6'**
  String get wdFri;

  /// No description provided for @wdSat.
  ///
  /// In vi, this message translates to:
  /// **'T7'**
  String get wdSat;

  /// No description provided for @wdSun.
  ///
  /// In vi, this message translates to:
  /// **'CN'**
  String get wdSun;

  /// No description provided for @mealPlanTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thực đơn tuần'**
  String get mealPlanTitle;

  /// No description provided for @mealPlanGenerateShopping.
  ///
  /// In vi, this message translates to:
  /// **'Tạo danh sách mua sắm'**
  String get mealPlanGenerateShopping;

  /// No description provided for @mealPlanProposalButton.
  ///
  /// In vi, this message translates to:
  /// **'Đề xuất thực đơn tuần'**
  String get mealPlanProposalButton;

  /// No description provided for @mealPlanProposalTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thực đơn đề xuất'**
  String get mealPlanProposalTitle;

  /// No description provided for @mealPlanProposalReview.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra trước khi xác nhận. Các bữa đã có món sẽ không bị thay thế.'**
  String get mealPlanProposalReview;

  /// No description provided for @mealPlanProposalInfeasible.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm được thực đơn đáp ứng các điều kiện. Một số yêu cầu dị ứng hoặc sức khỏe có thể chưa đủ dữ liệu để xác minh.'**
  String get mealPlanProposalInfeasible;

  /// No description provided for @mealPlanCatalogBlocked.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thể thêm vì dữ liệu công thức chưa đầy đủ hoặc chưa được xác minh.'**
  String get mealPlanCatalogBlocked;

  /// No description provided for @mealPlanProfileBlocked.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thể thêm theo các hạn chế trong hồ sơ ăn uống.'**
  String get mealPlanProfileBlocked;

  /// No description provided for @mealPlanProposalUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thể tạo đề xuất lúc này. Hãy thử lại.'**
  String get mealPlanProposalUnknown;

  /// No description provided for @mealPlanProposalWarnings.
  ///
  /// In vi, this message translates to:
  /// **'Một số dữ liệu chưa đủ để đánh giá. Hãy kiểm tra kỹ trước khi xác nhận.'**
  String get mealPlanProposalWarnings;

  /// No description provided for @mealPlanProposalConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận thực đơn'**
  String get mealPlanProposalConfirm;

  /// No description provided for @mealPlanPickDish.
  ///
  /// In vi, this message translates to:
  /// **'Chọn món'**
  String get mealPlanPickDish;

  /// No description provided for @mealPlanPickDishSub.
  ///
  /// In vi, this message translates to:
  /// **'Chọn từ gợi ý theo kho hoặc tìm trong thư viện món.'**
  String get mealPlanPickDishSub;

  /// No description provided for @dishLibrary.
  ///
  /// In vi, this message translates to:
  /// **'Thư viện món'**
  String get dishLibrary;

  /// No description provided for @dishLibrarySuggestions.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý AI'**
  String get dishLibrarySuggestions;

  /// No description provided for @dishLibrarySearch.
  ///
  /// In vi, this message translates to:
  /// **'Tìm theo tên món'**
  String get dishLibrarySearch;

  /// No description provided for @dishLibraryMain.
  ///
  /// In vi, this message translates to:
  /// **'Món chính'**
  String get dishLibraryMain;

  /// No description provided for @dishLibrarySoup.
  ///
  /// In vi, this message translates to:
  /// **'Canh'**
  String get dishLibrarySoup;

  /// No description provided for @dishLibraryStarter.
  ///
  /// In vi, this message translates to:
  /// **'Khai vị / Gỏi'**
  String get dishLibraryStarter;

  /// No description provided for @dishLibrarySnack.
  ///
  /// In vi, this message translates to:
  /// **'Ăn vặt'**
  String get dishLibrarySnack;

  /// No description provided for @dishLibraryEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Không có món nào khớp với lựa chọn này.'**
  String get dishLibraryEmpty;

  /// No description provided for @dishLibraryClear.
  ///
  /// In vi, this message translates to:
  /// **'Xóa bộ lọc và từ khóa'**
  String get dishLibraryClear;

  /// No description provided for @dishLibraryPage.
  ///
  /// In vi, this message translates to:
  /// **'Trang {page}/{pages}'**
  String dishLibraryPage(int page, int pages);

  /// No description provided for @mealSlotChosen.
  ///
  /// In vi, this message translates to:
  /// **'Món đã chọn'**
  String get mealSlotChosen;

  /// No description provided for @mealSlotAdd.
  ///
  /// In vi, this message translates to:
  /// **'+ Thêm'**
  String get mealSlotAdd;

  /// No description provided for @reportsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chống lãng phí'**
  String get reportsTitle;

  /// No description provided for @reportsEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có dữ liệu'**
  String get reportsEmptyTitle;

  /// No description provided for @reportsEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Nấu vài món dùng nguyên liệu cận hạn để xem bạn tiết kiệm được bao nhiêu.'**
  String get reportsEmptyBody;

  /// No description provided for @reportsWeeklyCard.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu cứu được theo tuần'**
  String get reportsWeeklyCard;

  /// No description provided for @reportsByCategoryCard.
  ///
  /// In vi, this message translates to:
  /// **'Theo nhóm thực phẩm'**
  String get reportsByCategoryCard;

  /// No description provided for @reportsHeroPeriod.
  ///
  /// In vi, this message translates to:
  /// **'{period} · nguyên liệu dùng trước hạn'**
  String reportsHeroPeriod(String period);

  /// No description provided for @reportsHeroDetail.
  ///
  /// In vi, this message translates to:
  /// **'≈ {kg} thực phẩm tránh bị bỏ phí · {dishes} món đã nấu'**
  String reportsHeroDetail(String kg, int dishes);

  /// No description provided for @prefsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tùy chọn'**
  String get prefsTitle;

  /// No description provided for @prefsGroupMeal.
  ///
  /// In vi, this message translates to:
  /// **'Bữa ăn'**
  String get prefsGroupMeal;

  /// No description provided for @prefsDietary.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên dinh dưỡng'**
  String get prefsDietary;

  /// No description provided for @prefsUnit.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị đo mặc định'**
  String get prefsUnit;

  /// No description provided for @prefsCurrency.
  ///
  /// In vi, this message translates to:
  /// **'Tiền tệ hiển thị'**
  String get prefsCurrency;

  /// No description provided for @prefsCurrencyValue.
  ///
  /// In vi, this message translates to:
  /// **'VND (đ)'**
  String get prefsCurrencyValue;

  /// No description provided for @prefsGroupAppearance.
  ///
  /// In vi, this message translates to:
  /// **'Giao diện'**
  String get prefsGroupAppearance;

  /// No description provided for @prefsLanguage.
  ///
  /// In vi, this message translates to:
  /// **'Ngôn ngữ'**
  String get prefsLanguage;

  /// No description provided for @langVi.
  ///
  /// In vi, this message translates to:
  /// **'Tiếng Việt'**
  String get langVi;

  /// No description provided for @langEn.
  ///
  /// In vi, this message translates to:
  /// **'English'**
  String get langEn;

  /// No description provided for @prefsTheme.
  ///
  /// In vi, this message translates to:
  /// **'Chủ đề'**
  String get prefsTheme;

  /// No description provided for @themeLight.
  ///
  /// In vi, this message translates to:
  /// **'Sáng'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In vi, this message translates to:
  /// **'Tối'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In vi, this message translates to:
  /// **'Theo hệ thống'**
  String get themeSystem;

  /// No description provided for @catVegetables.
  ///
  /// In vi, this message translates to:
  /// **'Rau củ'**
  String get catVegetables;

  /// No description provided for @catMeatSeafood.
  ///
  /// In vi, this message translates to:
  /// **'Thịt và Hải sản'**
  String get catMeatSeafood;

  /// No description provided for @catSpices.
  ///
  /// In vi, this message translates to:
  /// **'Gia vị'**
  String get catSpices;

  /// No description provided for @catDairyEgg.
  ///
  /// In vi, this message translates to:
  /// **'Trứng và Sữa'**
  String get catDairyEgg;

  /// No description provided for @catDryGoods.
  ///
  /// In vi, this message translates to:
  /// **'Đồ khô'**
  String get catDryGoods;

  /// No description provided for @catOther.
  ///
  /// In vi, this message translates to:
  /// **'Khác'**
  String get catOther;

  /// No description provided for @scanSaveError.
  ///
  /// In vi, this message translates to:
  /// **'Lỗi lưu nguyên liệu: {error}'**
  String scanSaveError(String error);

  /// No description provided for @scanAddedToPantry.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {name} vào kho!'**
  String scanAddedToPantry(String name);

  /// No description provided for @scanAddedCountToPantry.
  ///
  /// In vi, this message translates to:
  /// **'Đã thêm {count} nguyên liệu vào kho!'**
  String scanAddedCountToPantry(int count);

  /// No description provided for @scanNoName.
  ///
  /// In vi, this message translates to:
  /// **'Chưa rõ tên'**
  String get scanNoName;

  /// No description provided for @scanNeedsCheckShort.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra'**
  String get scanNeedsCheckShort;

  /// No description provided for @scanAddRow.
  ///
  /// In vi, this message translates to:
  /// **'Thêm dòng'**
  String get scanAddRow;

  /// No description provided for @chooserScanOcr.
  ///
  /// In vi, this message translates to:
  /// **'Quét tem / Hóa đơn'**
  String get chooserScanOcr;

  /// No description provided for @chooserScanOcrSub.
  ///
  /// In vi, this message translates to:
  /// **'Chụp nhãn cân hoặc hóa đơn mua sắm'**
  String get chooserScanOcrSub;

  /// No description provided for @chooserScanBarcode.
  ///
  /// In vi, this message translates to:
  /// **'Quét mã vạch'**
  String get chooserScanBarcode;

  /// No description provided for @chooserScanBarcodeSub.
  ///
  /// In vi, this message translates to:
  /// **'Quét barcode trên bao bì đóng gói'**
  String get chooserScanBarcodeSub;

  /// No description provided for @chooserScanLabel.
  ///
  /// In vi, this message translates to:
  /// **'Quét tem nhãn'**
  String get chooserScanLabel;

  /// No description provided for @chooserScanLabelSub.
  ///
  /// In vi, this message translates to:
  /// **'Chụp nhãn cân trên sản phẩm đóng gói'**
  String get chooserScanLabelSub;

  /// No description provided for @chooserScanReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Quét hóa đơn'**
  String get chooserScanReceipt;

  /// No description provided for @chooserScanReceiptSub.
  ///
  /// In vi, this message translates to:
  /// **'Chụp hóa đơn, thêm nhiều mục một lúc'**
  String get chooserScanReceiptSub;

  /// No description provided for @chooserVoice.
  ///
  /// In vi, this message translates to:
  /// **'Nói'**
  String get chooserVoice;

  /// No description provided for @chooserVoiceSub.
  ///
  /// In vi, this message translates to:
  /// **'Đọc tên nguyên liệu và số lượng'**
  String get chooserVoiceSub;

  /// No description provided for @chooserManual.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tay'**
  String get chooserManual;

  /// No description provided for @chooserManualSub.
  ///
  /// In vi, this message translates to:
  /// **'Tự chọn từ danh mục nguyên liệu'**
  String get chooserManualSub;

  /// No description provided for @camModeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tem nhãn'**
  String get camModeLabel;

  /// No description provided for @camModeReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Hóa đơn'**
  String get camModeReceipt;

  /// No description provided for @camModeBarcode.
  ///
  /// In vi, this message translates to:
  /// **'Mã vạch'**
  String get camModeBarcode;

  /// No description provided for @camScanTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quét {kind}'**
  String camScanTitle(String kind);

  /// No description provided for @camNoCamera.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị không có máy ảnh.'**
  String get camNoCamera;

  /// No description provided for @camOpenError.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được máy ảnh: {error}'**
  String camOpenError(String error);

  /// No description provided for @camNoFlash.
  ///
  /// In vi, this message translates to:
  /// **'Đèn flash không khả dụng trên thiết bị này.'**
  String get camNoFlash;

  /// No description provided for @camShootError.
  ///
  /// In vi, this message translates to:
  /// **'Không chụp được: {error}'**
  String camShootError(String error);

  /// No description provided for @camGalleryError.
  ///
  /// In vi, this message translates to:
  /// **'Không mở được thư viện ảnh: {error}'**
  String camGalleryError(String error);

  /// No description provided for @camReading.
  ///
  /// In vi, this message translates to:
  /// **'Đang đọc thông tin…'**
  String get camReading;

  /// No description provided for @camCaptured.
  ///
  /// In vi, this message translates to:
  /// **'Đã chụp ảnh'**
  String get camCaptured;

  /// No description provided for @camOpening.
  ///
  /// In vi, this message translates to:
  /// **'Đang mở máy ảnh…'**
  String get camOpening;

  /// No description provided for @camGuideLabel.
  ///
  /// In vi, this message translates to:
  /// **'Đưa nhãn cân vào khung, giữ máy thẳng'**
  String get camGuideLabel;

  /// No description provided for @camGuideReceipt.
  ///
  /// In vi, this message translates to:
  /// **'Đưa toàn bộ hóa đơn vào khung'**
  String get camGuideReceipt;

  /// No description provided for @camGuideBarcode.
  ///
  /// In vi, this message translates to:
  /// **'Đưa mã vạch vào giữa khung, giữ máy thẳng'**
  String get camGuideBarcode;

  /// No description provided for @camPermissionNeeded.
  ///
  /// In vi, this message translates to:
  /// **'Cần quyền máy ảnh để quét trực tiếp.'**
  String get camPermissionNeeded;

  /// No description provided for @camGrantPermission.
  ///
  /// In vi, this message translates to:
  /// **'Cấp quyền máy ảnh'**
  String get camGrantPermission;

  /// No description provided for @camUseGallery.
  ///
  /// In vi, this message translates to:
  /// **'Dùng ảnh có sẵn'**
  String get camUseGallery;

  /// No description provided for @reviewLabelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra thông tin'**
  String get reviewLabelTitle;

  /// No description provided for @reviewFieldsRead.
  ///
  /// In vi, this message translates to:
  /// **'Đã đọc được {count} trường. Kiểm tra lại trường được đánh dấu trước khi lưu.'**
  String reviewFieldsRead(int count);

  /// No description provided for @reviewNetWeight.
  ///
  /// In vi, this message translates to:
  /// **'Khối lượng tịnh'**
  String get reviewNetWeight;

  /// No description provided for @reviewPackedDate.
  ///
  /// In vi, this message translates to:
  /// **'Ngày đóng gói'**
  String get reviewPackedDate;

  /// No description provided for @reviewStorageTier.
  ///
  /// In vi, this message translates to:
  /// **'Tầng bảo quản'**
  String get reviewStorageTier;

  /// No description provided for @reviewCategory.
  ///
  /// In vi, this message translates to:
  /// **'Danh mục'**
  String get reviewCategory;

  /// No description provided for @reviewNameHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên nguyên liệu'**
  String get reviewNameHint;

  /// No description provided for @reviewUnit.
  ///
  /// In vi, this message translates to:
  /// **'Đơn vị'**
  String get reviewUnit;

  /// No description provided for @reviewPurchasePrice.
  ///
  /// In vi, this message translates to:
  /// **'Giá mua (VNĐ)'**
  String get reviewPurchasePrice;

  /// No description provided for @reviewPriceHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: 18000'**
  String get reviewPriceHint;

  /// No description provided for @reviewPickCategory.
  ///
  /// In vi, this message translates to:
  /// **'Chọn danh mục'**
  String get reviewPickCategory;

  /// No description provided for @reviewLabelPhoto.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh tem nhãn'**
  String get reviewLabelPhoto;

  /// No description provided for @reviewBarcodePhoto.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh mã vạch'**
  String get reviewBarcodePhoto;

  /// No description provided for @reviewRetake.
  ///
  /// In vi, this message translates to:
  /// **'Chụp lại'**
  String get reviewRetake;

  /// No description provided for @reviewReceiptTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hóa đơn — {count} mục'**
  String reviewReceiptTitle(int count);

  /// No description provided for @reviewReceiptPartialTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tách được nguyên liệu'**
  String get reviewReceiptPartialTitle;

  /// No description provided for @reviewReceiptPartialBody.
  ///
  /// In vi, this message translates to:
  /// **'AI đã xử lý ảnh nhưng chưa tạo được danh sách nguyên liệu. Bạn có thể chụp lại rõ hơn hoặc nhập tay.'**
  String get reviewReceiptPartialBody;

  /// No description provided for @reviewReceiptRawText.
  ///
  /// In vi, this message translates to:
  /// **'Nội dung AI đọc được'**
  String get reviewReceiptRawText;

  /// No description provided for @reviewSelectedOf.
  ///
  /// In vi, this message translates to:
  /// **' / {count} mục được chọn'**
  String reviewSelectedOf(int count);

  /// No description provided for @reviewDeselectAll.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ chọn tất cả'**
  String get reviewDeselectAll;

  /// No description provided for @reviewSelectAll.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tất cả'**
  String get reviewSelectAll;

  /// No description provided for @reviewAddCount.
  ///
  /// In vi, this message translates to:
  /// **'Thêm {count} mục vào kho'**
  String reviewAddCount(int count);

  /// No description provided for @reviewPickAtLeastOne.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ít nhất 1 mục'**
  String get reviewPickAtLeastOne;

  /// No description provided for @reviewEditItem.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh sửa nguyên liệu'**
  String get reviewEditItem;

  /// No description provided for @reviewRemoveItem.
  ///
  /// In vi, this message translates to:
  /// **'Xóa mục này'**
  String get reviewRemoveItem;

  /// No description provided for @voiceCaptureTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nói để thêm'**
  String get voiceCaptureTitle;

  /// No description provided for @voiceCapturePrompt.
  ///
  /// In vi, this message translates to:
  /// **'Đọc tên nguyên liệu và số lượng'**
  String get voiceCapturePrompt;

  /// No description provided for @voiceCaptureExample.
  ///
  /// In vi, this message translates to:
  /// **'VD: “2 lạng thịt bò, 1 bó cải bó xôi, 3 quả trứng”'**
  String get voiceCaptureExample;

  /// No description provided for @voiceListening.
  ///
  /// In vi, this message translates to:
  /// **'Đang nghe…'**
  String get voiceListening;

  /// No description provided for @voiceMicOff.
  ///
  /// In vi, this message translates to:
  /// **'Chưa bật được micro — cứ đọc rồi kiểm tra'**
  String get voiceMicOff;

  /// No description provided for @voiceStopReview.
  ///
  /// In vi, this message translates to:
  /// **'Dừng và Kiểm tra'**
  String get voiceStopReview;

  /// No description provided for @voiceReviewTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra kết quả'**
  String get voiceReviewTitle;

  /// No description provided for @voiceRerecord.
  ///
  /// In vi, this message translates to:
  /// **'Ghi lại'**
  String get voiceRerecord;

  /// No description provided for @voiceParsedCount.
  ///
  /// In vi, this message translates to:
  /// **'Đã bóc tách {count} nguyên liệu'**
  String voiceParsedCount(int count);

  /// No description provided for @voiceAddCount.
  ///
  /// In vi, this message translates to:
  /// **'Thêm {count} nguyên liệu'**
  String voiceAddCount(int count);

  /// No description provided for @scanFailLabelTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được nhãn'**
  String get scanFailLabelTitle;

  /// No description provided for @scanFailReceiptTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không đọc được hóa đơn'**
  String get scanFailReceiptTitle;

  /// No description provided for @scanFailVoiceTitle.
  ///
  /// In vi, this message translates to:
  /// **'Không nghe rõ'**
  String get scanFailVoiceTitle;

  /// No description provided for @scanFailVoiceReason1.
  ///
  /// In vi, this message translates to:
  /// **'Môi trường quá ồn'**
  String get scanFailVoiceReason1;

  /// No description provided for @scanFailVoiceReason2.
  ///
  /// In vi, this message translates to:
  /// **'Nói quá nhanh hoặc quá nhỏ'**
  String get scanFailVoiceReason2;

  /// No description provided for @scanFailVoiceReason3.
  ///
  /// In vi, this message translates to:
  /// **'Micro bị che'**
  String get scanFailVoiceReason3;

  /// No description provided for @scanFailImgReason1.
  ///
  /// In vi, this message translates to:
  /// **'Ảnh bị mờ hoặc chụp nghiêng'**
  String get scanFailImgReason1;

  /// No description provided for @scanFailImgReason2.
  ///
  /// In vi, this message translates to:
  /// **'Nhãn bị rách hoặc phai mực'**
  String get scanFailImgReason2;

  /// No description provided for @scanFailImgReason3.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu sáng khi chụp'**
  String get scanFailImgReason3;

  /// No description provided for @scanFailRerecord.
  ///
  /// In vi, this message translates to:
  /// **'Thu lại'**
  String get scanFailRerecord;

  /// No description provided for @featureComingInMilestone.
  ///
  /// In vi, this message translates to:
  /// **'Sẽ hiện thực ở {milestone}'**
  String featureComingInMilestone(String milestone);

  /// No description provided for @authSignIn.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập'**
  String get authSignIn;

  /// No description provided for @authSignUp.
  ///
  /// In vi, this message translates to:
  /// **'Đăng ký'**
  String get authSignUp;

  /// No description provided for @authCreateAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tạo tài khoản'**
  String get authCreateAccount;

  /// No description provided for @authEmail.
  ///
  /// In vi, this message translates to:
  /// **'Email'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu'**
  String get authPassword;

  /// No description provided for @authFullName.
  ///
  /// In vi, this message translates to:
  /// **'Họ và tên'**
  String get authFullName;

  /// No description provided for @authFullNameHint.
  ///
  /// In vi, this message translates to:
  /// **'Nguyễn Văn A'**
  String get authFullNameHint;

  /// No description provided for @authPasswordHint.
  ///
  /// In vi, this message translates to:
  /// **'Ít nhất 8 ký tự'**
  String get authPasswordHint;

  /// No description provided for @authForgotQ.
  ///
  /// In vi, this message translates to:
  /// **'Quên mật khẩu?'**
  String get authForgotQ;

  /// No description provided for @authForgotTitle.
  ///
  /// In vi, this message translates to:
  /// **'Quên mật khẩu'**
  String get authForgotTitle;

  /// No description provided for @authInvalidEmail.
  ///
  /// In vi, this message translates to:
  /// **'Email không hợp lệ'**
  String get authInvalidEmail;

  /// No description provided for @authEnterPassword.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mật khẩu'**
  String get authEnterPassword;

  /// No description provided for @authEnterName.
  ///
  /// In vi, this message translates to:
  /// **'Nhập họ và tên'**
  String get authEnterName;

  /// No description provided for @authPasswordTooShort.
  ///
  /// In vi, this message translates to:
  /// **'Ít nhất 8 ký tự'**
  String get authPasswordTooShort;

  /// No description provided for @authPhone.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại'**
  String get authPhone;

  /// No description provided for @authInvalidPhone.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại không hợp lệ'**
  String get authInvalidPhone;

  /// No description provided for @authOtpTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã xác thực'**
  String get authOtpTitle;

  /// No description provided for @authOtpSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Mã gồm 6 chữ số đã được gửi tới email {email}.'**
  String authOtpSubtitle(String email);

  /// No description provided for @authOtpLabel.
  ///
  /// In vi, this message translates to:
  /// **'Mã xác thực'**
  String get authOtpLabel;

  /// No description provided for @authOtpInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Mã gồm 6 chữ số'**
  String get authOtpInvalid;

  /// No description provided for @authOtpConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get authOtpConfirm;

  /// No description provided for @authOtpResendCta.
  ///
  /// In vi, this message translates to:
  /// **'Gửi lại mã'**
  String get authOtpResendCta;

  /// No description provided for @authOtpWait.
  ///
  /// In vi, this message translates to:
  /// **'Hãy dùng mã vừa nhận hoặc đợi một chút rồi gửi lại.'**
  String get authOtpWait;

  /// No description provided for @authOtpResent.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi lại mã.'**
  String get authOtpResent;

  /// No description provided for @authOtpMissingArgs.
  ///
  /// In vi, this message translates to:
  /// **'Thiếu thông tin. Quay lại và thử lại.'**
  String get authOtpMissingArgs;

  /// No description provided for @welcomeSlide1Title.
  ///
  /// In vi, this message translates to:
  /// **'Biến nguyên liệu đang có thành bữa ăn'**
  String get welcomeSlide1Title;

  /// No description provided for @welcomeSlide1Body.
  ///
  /// In vi, this message translates to:
  /// **'SweepFood theo dõi hạn dùng và luôn đẩy những món cần dùng sớm lên đầu.'**
  String get welcomeSlide1Body;

  /// No description provided for @welcomeSlide2Title.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý món hợp tủ bếp của bạn'**
  String get welcomeSlide2Title;

  /// No description provided for @welcomeSlide2Body.
  ///
  /// In vi, this message translates to:
  /// **'3–5 món mỗi lần, chấm điểm theo nguyên liệu sẵn có và đồ sắp hết hạn.'**
  String get welcomeSlide2Body;

  /// No description provided for @welcomeSlide3Title.
  ///
  /// In vi, this message translates to:
  /// **'Nấu hết đồ, bớt lãng phí'**
  String get welcomeSlide3Title;

  /// No description provided for @welcomeSlide3Body.
  ///
  /// In vi, this message translates to:
  /// **'Xem bạn đã dùng kịp bao nhiêu nguyên liệu trước hạn — tính bằng kg tránh bỏ phí.'**
  String get welcomeSlide3Body;

  /// No description provided for @welcomeStart.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu'**
  String get welcomeStart;

  /// No description provided for @welcomeHaveAccount.
  ///
  /// In vi, this message translates to:
  /// **'Đã có tài khoản? Đăng nhập'**
  String get welcomeHaveAccount;

  /// No description provided for @loginSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục quản lý tủ bếp của bạn'**
  String get loginSubtitle;

  /// No description provided for @loginNoAccount.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có tài khoản? '**
  String get loginNoAccount;

  /// No description provided for @loginFailed.
  ///
  /// In vi, this message translates to:
  /// **'Đăng nhập không thành công. Thử lại nhé.'**
  String get loginFailed;

  /// No description provided for @registerSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu tiết kiệm thực phẩm cùng SweepFood'**
  String get registerSubtitle;

  /// No description provided for @registerHaveAccount.
  ///
  /// In vi, this message translates to:
  /// **'Đã có tài khoản? '**
  String get registerHaveAccount;

  /// No description provided for @registerVerifyOriginalEmail.
  ///
  /// In vi, this message translates to:
  /// **'Hãy xác minh bằng email đã đăng ký trước khi đổi email. Nếu không còn truy cập được, hãy liên hệ hỗ trợ.'**
  String get registerVerifyOriginalEmail;

  /// No description provided for @registerMissingEmail.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản này chưa có email. Hãy liên hệ hỗ trợ để xác minh quyền sở hữu.'**
  String get registerMissingEmail;

  /// No description provided for @registerDuplicate.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại hoặc email đã được đăng ký.'**
  String get registerDuplicate;

  /// No description provided for @registerNeedTerms.
  ///
  /// In vi, this message translates to:
  /// **'Cần đồng ý với Điều khoản để tiếp tục.'**
  String get registerNeedTerms;

  /// No description provided for @termsPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Tôi đồng ý với '**
  String get termsPrefix;

  /// No description provided for @termsOfUse.
  ///
  /// In vi, this message translates to:
  /// **'Điều khoản sử dụng'**
  String get termsOfUse;

  /// No description provided for @termsAnd.
  ///
  /// In vi, this message translates to:
  /// **' và '**
  String get termsAnd;

  /// No description provided for @termsPrivacy.
  ///
  /// In vi, this message translates to:
  /// **'Chính sách bảo mật'**
  String get termsPrivacy;

  /// No description provided for @forgotSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số điện thoại tài khoản, chúng tôi sẽ gửi mã đặt lại mật khẩu.'**
  String get forgotSubtitle;

  /// No description provided for @forgotSendLink.
  ///
  /// In vi, this message translates to:
  /// **'Gửi liên kết'**
  String get forgotSendLink;

  /// No description provided for @forgotSendCode.
  ///
  /// In vi, this message translates to:
  /// **'Gửi mã'**
  String get forgotSendCode;

  /// No description provided for @forgotBackToLogin.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại đăng nhập'**
  String get forgotBackToLogin;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại mật khẩu'**
  String get resetPasswordTitle;

  /// No description provided for @resetPasswordSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã đã gửi tới {phone} và mật khẩu mới.'**
  String resetPasswordSubtitle(String phone);

  /// No description provided for @resetPasswordNewLabel.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu mới'**
  String get resetPasswordNewLabel;

  /// No description provided for @resetPasswordCta.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại mật khẩu'**
  String get resetPasswordCta;

  /// No description provided for @resetPasswordDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã đặt lại mật khẩu. Đăng nhập lại nhé.'**
  String get resetPasswordDone;

  /// No description provided for @forgotSentTo.
  ///
  /// In vi, this message translates to:
  /// **'Đã gửi tới {email}'**
  String forgotSentTo(String email);

  /// No description provided for @forgotCheckInbox.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra hộp thư (kể cả mục spam). Liên kết hiệu lực trong 30 phút.'**
  String get forgotCheckInbox;

  /// No description provided for @commonYou.
  ///
  /// In vi, this message translates to:
  /// **'Bạn'**
  String get commonYou;

  /// No description provided for @dayToday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get dayToday;

  /// No description provided for @dayYesterday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm qua'**
  String get dayYesterday;

  /// No description provided for @willOpenInBrowser.
  ///
  /// In vi, this message translates to:
  /// **'Sẽ mở trong trình duyệt.'**
  String get willOpenInBrowser;

  /// No description provided for @notifTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thông báo'**
  String get notifTitle;

  /// No description provided for @notifMarkAllRead.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu đã đọc'**
  String get notifMarkAllRead;

  /// No description provided for @notifEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có thông báo'**
  String get notifEmptyTitle;

  /// No description provided for @notifEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc hạn sử dụng và tổng kết chống lãng phí sẽ xuất hiện ở đây.'**
  String get notifEmptyBody;

  /// No description provided for @nearExpiryNotFound.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm thấy nguyên liệu này trong kho.'**
  String get nearExpiryNotFound;

  /// No description provided for @nearExpiryMarkUsed.
  ///
  /// In vi, this message translates to:
  /// **'Đánh dấu đã dùng'**
  String get nearExpiryMarkUsed;

  /// No description provided for @nearExpirySeeSuggestions.
  ///
  /// In vi, this message translates to:
  /// **'Xem gợi ý'**
  String get nearExpirySeeSuggestions;

  /// No description provided for @expiryTipVeg.
  ///
  /// In vi, this message translates to:
  /// **'Rau ăn lá nên dùng trong ngày để giữ độ tươi và dinh dưỡng. Kiểm tra lá có bị úa hoặc nhũn không trước khi nấu.'**
  String get expiryTipVeg;

  /// No description provided for @expiryTipFruit.
  ///
  /// In vi, this message translates to:
  /// **'Trái cây chín nhanh ở nhiệt độ phòng. Cho vào ngăn mát để giữ thêm 2–3 ngày; dùng ngay khi vỏ bắt đầu nhăn.'**
  String get expiryTipFruit;

  /// No description provided for @expiryTipMeat.
  ///
  /// In vi, this message translates to:
  /// **'Thịt tươi để ngăn mát nên nấu trong 1–2 ngày. Nếu chưa dùng kịp, cấp đông ngay để giữ chất lượng.'**
  String get expiryTipMeat;

  /// No description provided for @expiryTipFish.
  ///
  /// In vi, this message translates to:
  /// **'Cá và hải sản rất nhanh hỏng — nấu trong ngày hoặc cấp đông. Ngửi thấy mùi tanh gắt thì nên bỏ.'**
  String get expiryTipFish;

  /// No description provided for @expiryTipDairy.
  ///
  /// In vi, this message translates to:
  /// **'Sữa và chế phẩm từ sữa giữ trong ngăn mát dưới 4°C. Dùng trước hạn và kiểm tra mùi trước khi uống.'**
  String get expiryTipDairy;

  /// No description provided for @expiryTipEgg.
  ///
  /// In vi, this message translates to:
  /// **'Trứng để ngăn mát dùng tốt trong vài tuần. Thử thả vào nước: trứng nổi là đã cũ.'**
  String get expiryTipEgg;

  /// No description provided for @expiryTipDefault.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên dùng nguyên liệu này sớm. Luôn kiểm tra màu sắc, mùi và trạng thái thực phẩm trước khi chế biến.'**
  String get expiryTipDefault;

  /// No description provided for @settingsGroupAccount.
  ///
  /// In vi, this message translates to:
  /// **'Tài khoản'**
  String get settingsGroupAccount;

  /// No description provided for @settingsProfilePassword.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ và mật khẩu'**
  String get settingsProfilePassword;

  /// No description provided for @settingsPlan.
  ///
  /// In vi, this message translates to:
  /// **'Gói dịch vụ'**
  String get settingsPlan;

  /// No description provided for @settingsPremiumSoon.
  ///
  /// In vi, this message translates to:
  /// **'Premium sắp có'**
  String get settingsPremiumSoon;

  /// No description provided for @settingsGroupMealPlanning.
  ///
  /// In vi, this message translates to:
  /// **'Kế hoạch bữa ăn'**
  String get settingsGroupMealPlanning;

  /// No description provided for @settingsWasteReport.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo chống lãng phí'**
  String get settingsWasteReport;

  /// No description provided for @settingsGroupApp.
  ///
  /// In vi, this message translates to:
  /// **'Ứng dụng'**
  String get settingsGroupApp;

  /// No description provided for @settingsGroupOther.
  ///
  /// In vi, this message translates to:
  /// **'Khác'**
  String get settingsGroupOther;

  /// No description provided for @settingsAboutData.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu và nguồn dữ liệu'**
  String get settingsAboutData;

  /// No description provided for @settingsSignOut.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất'**
  String get settingsSignOut;

  /// No description provided for @signOutConfirmTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đăng xuất?'**
  String get signOutConfirmTitle;

  /// No description provided for @signOutConfirmBody.
  ///
  /// In vi, this message translates to:
  /// **'Bạn sẽ cần đăng nhập lại để dùng SweepFood.'**
  String get signOutConfirmBody;

  /// No description provided for @planFullFree.
  ///
  /// In vi, this message translates to:
  /// **'Bản đầy đủ · miễn phí'**
  String get planFullFree;

  /// No description provided for @planPremiumDeveloping.
  ///
  /// In vi, this message translates to:
  /// **'Premium (đồng bộ, báo cáo nâng cao…) đang phát triển'**
  String get planPremiumDeveloping;

  /// No description provided for @planInterested.
  ///
  /// In vi, this message translates to:
  /// **'Quan tâm'**
  String get planInterested;

  /// No description provided for @aboutTitle.
  ///
  /// In vi, this message translates to:
  /// **'Giới thiệu và dữ liệu'**
  String get aboutTitle;

  /// No description provided for @aboutVersion.
  ///
  /// In vi, this message translates to:
  /// **'Phiên bản 1.0.0 (MVP)'**
  String get aboutVersion;

  /// No description provided for @aboutDataSources.
  ///
  /// In vi, this message translates to:
  /// **'Nguồn dữ liệu'**
  String get aboutDataSources;

  /// No description provided for @aboutNutritionData.
  ///
  /// In vi, this message translates to:
  /// **'Giá trị dinh dưỡng thực phẩm'**
  String get aboutNutritionData;

  /// No description provided for @aboutNutritionSource.
  ///
  /// In vi, this message translates to:
  /// **'Viện Dinh dưỡng QG'**
  String get aboutNutritionSource;

  /// No description provided for @aboutShelfLifeData.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian bảo quản tham khảo'**
  String get aboutShelfLifeData;

  /// No description provided for @aboutDisclaimer.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin dinh dưỡng và thời gian bảo quản chỉ mang tính ước tính, không thay thế tư vấn của chuyên gia dinh dưỡng hoặc y tế. Luôn kiểm tra màu sắc, mùi và trạng thái thực phẩm trước khi sử dụng.'**
  String get aboutDisclaimer;

  /// No description provided for @aboutRateApp.
  ///
  /// In vi, this message translates to:
  /// **'Đánh giá ứng dụng'**
  String get aboutRateApp;

  /// No description provided for @aboutThanks.
  ///
  /// In vi, this message translates to:
  /// **'Cảm ơn bạn!'**
  String get aboutThanks;

  /// No description provided for @notifSettingsTypesHeader.
  ///
  /// In vi, this message translates to:
  /// **'LOẠI THÔNG BÁO'**
  String get notifSettingsTypesHeader;

  /// No description provided for @notifTypeNearExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Cảnh báo cận hạn'**
  String get notifTypeNearExpiry;

  /// No description provided for @notifTypeNearExpirySub.
  ///
  /// In vi, this message translates to:
  /// **'Khi nguyên liệu sắp hết hạn'**
  String get notifTypeNearExpirySub;

  /// No description provided for @notifTypeDailySuggestions.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý món hằng ngày'**
  String get notifTypeDailySuggestions;

  /// No description provided for @notifTypeWeeklyReport.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo tuần'**
  String get notifTypeWeeklyReport;

  /// No description provided for @notifTypePostCook.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc sau khi nấu'**
  String get notifTypePostCook;

  /// No description provided for @notifTypePromos.
  ///
  /// In vi, this message translates to:
  /// **'Khuyến mãi và mẹo'**
  String get notifTypePromos;

  /// No description provided for @notifSettingsTiming.
  ///
  /// In vi, this message translates to:
  /// **'Thời điểm'**
  String get notifSettingsTiming;

  /// No description provided for @notifRemindAt.
  ///
  /// In vi, this message translates to:
  /// **'Nhắc cận hạn lúc'**
  String get notifRemindAt;

  /// No description provided for @notifDnd.
  ///
  /// In vi, this message translates to:
  /// **'Không làm phiền'**
  String get notifDnd;

  /// No description provided for @notifDndStart.
  ///
  /// In vi, this message translates to:
  /// **'Bắt đầu không làm phiền'**
  String get notifDndStart;

  /// No description provided for @notifDndEnd.
  ///
  /// In vi, this message translates to:
  /// **'Kết thúc không làm phiền'**
  String get notifDndEnd;

  /// No description provided for @profileGroupInfo.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin'**
  String get profileGroupInfo;

  /// No description provided for @profileEditSoon.
  ///
  /// In vi, this message translates to:
  /// **'Sửa hồ sơ sẽ có ở bản sau.'**
  String get profileEditSoon;

  /// No description provided for @profileGroupSecurity.
  ///
  /// In vi, this message translates to:
  /// **'Bảo mật'**
  String get profileGroupSecurity;

  /// No description provided for @profileChangePassword.
  ///
  /// In vi, this message translates to:
  /// **'Đổi mật khẩu'**
  String get profileChangePassword;

  /// No description provided for @profileChangePasswordSoon.
  ///
  /// In vi, this message translates to:
  /// **'Đổi mật khẩu sẽ có ở bản sau.'**
  String get profileChangePasswordSoon;

  /// No description provided for @profileDeleteAccount.
  ///
  /// In vi, this message translates to:
  /// **'Xóa tài khoản'**
  String get profileDeleteAccount;

  /// No description provided for @profileDeleteConfirmTitle.
  ///
  /// In vi, this message translates to:
  /// **'Xóa tài khoản?'**
  String get profileDeleteConfirmTitle;

  /// No description provided for @profileDeleteConfirmBody.
  ///
  /// In vi, this message translates to:
  /// **'Toàn bộ dữ liệu tủ bếp sẽ bị xóa vĩnh viễn. Hành động này không thể hoàn tác.'**
  String get profileDeleteConfirmBody;

  /// No description provided for @profileDeleteRequested.
  ///
  /// In vi, this message translates to:
  /// **'Yêu cầu xóa tài khoản đã được ghi nhận.'**
  String get profileDeleteRequested;

  /// No description provided for @accountInfoSection.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin'**
  String get accountInfoSection;

  /// No description provided for @accountSecuritySection.
  ///
  /// In vi, this message translates to:
  /// **'Bảo mật'**
  String get accountSecuritySection;

  /// No description provided for @accountSendCode.
  ///
  /// In vi, this message translates to:
  /// **'Gửi mã'**
  String get accountSendCode;

  /// No description provided for @accountVerifyCta.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get accountVerifyCta;

  /// No description provided for @editProfileTitle.
  ///
  /// In vi, this message translates to:
  /// **'Sửa hồ sơ'**
  String get editProfileTitle;

  /// No description provided for @editProfileNameLabel.
  ///
  /// In vi, this message translates to:
  /// **'Họ và tên'**
  String get editProfileNameLabel;

  /// No description provided for @editProfileSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật hồ sơ.'**
  String get editProfileSaved;

  /// No description provided for @avatarChoose.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh đại diện'**
  String get avatarChoose;

  /// No description provided for @avatarInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ảnh hợp lệ có dung lượng không quá 5 MiB.'**
  String get avatarInvalid;

  /// No description provided for @changePasswordTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đổi mật khẩu'**
  String get changePasswordTitle;

  /// No description provided for @changePasswordIntro.
  ///
  /// In vi, this message translates to:
  /// **'Chúng tôi sẽ gửi mã xác thực 6 chữ số tới số {phone}.'**
  String changePasswordIntro(String phone);

  /// No description provided for @changePasswordOtpHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã xác thực và mật khẩu mới.'**
  String get changePasswordOtpHint;

  /// No description provided for @changePasswordNewLabel.
  ///
  /// In vi, this message translates to:
  /// **'Mật khẩu mới'**
  String get changePasswordNewLabel;

  /// No description provided for @changePasswordDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã đổi mật khẩu. Vui lòng đăng nhập lại.'**
  String get changePasswordDone;

  /// No description provided for @changeEmailTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đổi email'**
  String get changeEmailTitle;

  /// No description provided for @changeEmailIntro.
  ///
  /// In vi, this message translates to:
  /// **'Nhập email mới. Mã xác thực sẽ được gửi tới địa chỉ đó.'**
  String get changeEmailIntro;

  /// No description provided for @changeEmailNewLabel.
  ///
  /// In vi, this message translates to:
  /// **'Email mới'**
  String get changeEmailNewLabel;

  /// No description provided for @changeEmailOtpHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã đã gửi tới {email}.'**
  String changeEmailOtpHint(String email);

  /// No description provided for @changeEmailDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật email.'**
  String get changeEmailDone;

  /// No description provided for @changePhoneTitle.
  ///
  /// In vi, this message translates to:
  /// **'Đổi số điện thoại'**
  String get changePhoneTitle;

  /// No description provided for @changePhoneIntro.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số điện thoại mới. Mã xác thực sẽ được gửi tới số đó.'**
  String get changePhoneIntro;

  /// No description provided for @changePhoneNewLabel.
  ///
  /// In vi, this message translates to:
  /// **'Số điện thoại mới'**
  String get changePhoneNewLabel;

  /// No description provided for @changePhoneOtpHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập mã đã gửi tới {phone}.'**
  String changePhoneOtpHint(String phone);

  /// No description provided for @changePhoneDone.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật số điện thoại.'**
  String get changePhoneDone;

  /// No description provided for @minutesLabel.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút'**
  String minutesLabel(int minutes);

  /// No description provided for @dishMetaPrep.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút chuẩn bị'**
  String dishMetaPrep(int minutes);

  /// No description provided for @dishMetaKcalPerServing.
  ///
  /// In vi, this message translates to:
  /// **'{kcal} kcal / khẩu phần'**
  String dishMetaKcalPerServing(int kcal);

  /// No description provided for @shoppingTitle.
  ///
  /// In vi, this message translates to:
  /// **'Danh sách mua sắm'**
  String get shoppingTitle;

  /// No description provided for @shoppingAddItem.
  ///
  /// In vi, this message translates to:
  /// **'Thêm món'**
  String get shoppingAddItem;

  /// No description provided for @shoppingEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có danh sách mua sắm'**
  String get shoppingEmptyTitle;

  /// No description provided for @shoppingEmptyBody.
  ///
  /// In vi, this message translates to:
  /// **'Chọn một món ăn rồi thêm nguyên liệu còn thiếu vào giỏ.'**
  String get shoppingEmptyBody;

  /// No description provided for @shoppingPlanWeek.
  ///
  /// In vi, this message translates to:
  /// **'Lập thực đơn tuần'**
  String get shoppingPlanWeek;

  /// No description provided for @shoppingShowInStock.
  ///
  /// In vi, this message translates to:
  /// **'Hiện nguyên liệu đã có trong kho'**
  String get shoppingShowInStock;

  /// No description provided for @shoppingEstimate.
  ///
  /// In vi, this message translates to:
  /// **'Ước tính'**
  String get shoppingEstimate;

  /// No description provided for @shoppingToBuyCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} nguyên liệu cần mua'**
  String shoppingToBuyCount(int count);

  /// No description provided for @shoppingItemName.
  ///
  /// In vi, this message translates to:
  /// **'Tên món'**
  String get shoppingItemName;

  /// No description provided for @shoppingAddToList.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào danh sách'**
  String get shoppingAddToList;

  /// No description provided for @shoppingHavePill.
  ///
  /// In vi, this message translates to:
  /// **'đã có'**
  String get shoppingHavePill;

  /// No description provided for @shoppingFromRecipe.
  ///
  /// In vi, this message translates to:
  /// **'Từ công thức'**
  String get shoppingFromRecipe;

  /// No description provided for @cartMeat.
  ///
  /// In vi, this message translates to:
  /// **'Thịt & hải sản'**
  String get cartMeat;

  /// No description provided for @cartProduce.
  ///
  /// In vi, this message translates to:
  /// **'Rau củ & rau thơm'**
  String get cartProduce;

  /// No description provided for @cartDairy.
  ///
  /// In vi, this message translates to:
  /// **'Trứng & sữa'**
  String get cartDairy;

  /// No description provided for @cartDry.
  ///
  /// In vi, this message translates to:
  /// **'Gia vị & đồ khô'**
  String get cartDry;

  /// No description provided for @cartOther.
  ///
  /// In vi, this message translates to:
  /// **'Quầy khác'**
  String get cartOther;

  /// No description provided for @cartStocked.
  ///
  /// In vi, this message translates to:
  /// **'Đã có trong kho'**
  String get cartStocked;

  /// No description provided for @cartPicked.
  ///
  /// In vi, this message translates to:
  /// **'Đã mua'**
  String get cartPicked;

  /// No description provided for @cartTransferred.
  ///
  /// In vi, this message translates to:
  /// **'Đã chuyển vào kho'**
  String get cartTransferred;

  /// No description provided for @cartOpenPantry.
  ///
  /// In vi, this message translates to:
  /// **'Xem kho'**
  String get cartOpenPantry;

  /// No description provided for @cartUpdateFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không cập nhật được giỏ. Hãy kiểm tra lại danh sách.'**
  String get cartUpdateFailed;

  /// No description provided for @cartTransfer.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển {count} món đã mua vào Kho'**
  String cartTransfer(int count);

  /// No description provided for @cartRecipeAmount.
  ///
  /// In vi, this message translates to:
  /// **'Cần {amount}'**
  String cartRecipeAmount(String amount);

  /// No description provided for @cartActualAmount.
  ///
  /// In vi, this message translates to:
  /// **'Lượng thực mua'**
  String get cartActualAmount;

  /// No description provided for @cartStoreTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển vào kho ({count} món)'**
  String cartStoreTitle(int count);

  /// No description provided for @cartStoreSave.
  ///
  /// In vi, this message translates to:
  /// **'Lưu {count} món vào kho'**
  String cartStoreSave(int count);

  /// No description provided for @shoppingPurchaseSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nơi cất & ngày dùng là gợi ý. Chạm từng món để sửa.'**
  String get shoppingPurchaseSubtitle;

  /// No description provided for @cartToday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get cartToday;

  /// No description provided for @cartCustomDate.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày khác'**
  String get cartCustomDate;

  /// No description provided for @cartExpiryLabel.
  ///
  /// In vi, this message translates to:
  /// **'Ngày dùng dự kiến'**
  String get cartExpiryLabel;

  /// No description provided for @cartStorageLabel.
  ///
  /// In vi, this message translates to:
  /// **'Nơi bảo quản'**
  String get cartStorageLabel;

  /// No description provided for @freshLotDate.
  ///
  /// In vi, this message translates to:
  /// **'Hạn ước tính của lô: {date}'**
  String freshLotDate(String date);

  /// No description provided for @freshUseDate.
  ///
  /// In vi, this message translates to:
  /// **'Dùng hạn {date}'**
  String freshUseDate(String date);

  /// No description provided for @freshDaysLeft.
  ///
  /// In vi, this message translates to:
  /// **'còn khoảng {days} ngày'**
  String freshDaysLeft(int days);

  /// No description provided for @freshHoursLeft.
  ///
  /// In vi, this message translates to:
  /// **'còn khoảng {hours} giờ'**
  String freshHoursLeft(int hours);

  /// No description provided for @freshUnderHour.
  ///
  /// In vi, this message translates to:
  /// **'còn dưới 1 giờ'**
  String get freshUnderHour;

  /// No description provided for @freshDueNow.
  ///
  /// In vi, this message translates to:
  /// **'đã đến hạn ước tính'**
  String get freshDueNow;

  /// No description provided for @freshWhyDate.
  ///
  /// In vi, this message translates to:
  /// **'Vì sao có hạn này?'**
  String get freshWhyDate;

  /// No description provided for @freshObservationDetails.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết đánh giá'**
  String get freshObservationDetails;

  /// No description provided for @freshUseSooner.
  ///
  /// In vi, this message translates to:
  /// **'Dựa trên các dấu hiệu bạn chọn, FreshCheck đề xuất ưu tiên dùng lô này sớm.'**
  String get freshUseSooner;

  /// No description provided for @noUsableIngredients.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có nguyên liệu dùng được'**
  String get noUsableIngredients;

  /// No description provided for @noUsableIngredientsBody.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý món chỉ tính các lô nguyên liệu còn hạn và chưa bị FreshCheck báo hỏng.'**
  String get noUsableIngredientsBody;

  /// No description provided for @spoiledBatch.
  ///
  /// In vi, this message translates to:
  /// **'Không nên sử dụng'**
  String get spoiledBatch;

  /// No description provided for @spoiledBatchReason.
  ///
  /// In vi, this message translates to:
  /// **'FreshCheck phát hiện dấu hiệu hỏng. Lô này không được tính khi gợi ý món hoặc nấu ăn. Các lô khác cùng loại không bị ảnh hưởng.'**
  String get spoiledBatchReason;

  /// No description provided for @discardBatch.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ lô này'**
  String get discardBatch;

  /// No description provided for @keepBatchForLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get keepBatchForLater;

  /// No description provided for @discardBatchBody.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ toàn bộ {quantity} {name} còn lại trong lô này? Thao tác sẽ được ghi vào lịch sử kho.'**
  String discardBatchBody(String quantity, String name);

  /// No description provided for @batchDiscarded.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi nhận bỏ lô.'**
  String get batchDiscarded;

  /// No description provided for @freshScore.
  ///
  /// In vi, this message translates to:
  /// **'Điểm cảm quan: {score}/10'**
  String freshScore(String score);

  /// No description provided for @freshGuideContext.
  ///
  /// In vi, this message translates to:
  /// **'Hướng dẫn bảo quản chung, không phải hạn của lô này.'**
  String get freshGuideContext;

  /// No description provided for @storageGuideTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ngăn khác & nguồn tham khảo'**
  String get storageGuideTitle;

  /// No description provided for @storageGuideReference.
  ///
  /// In vi, this message translates to:
  /// **'Thời gian tham khảo'**
  String get storageGuideReference;

  /// No description provided for @storageGuideUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có mốc phù hợp'**
  String get storageGuideUnknown;

  /// No description provided for @storageGuideNote.
  ///
  /// In vi, this message translates to:
  /// **'Cần đúng điều kiện bảo quản. Mốc đông chỉ nói về chất lượng; đổi ngăn không làm thực phẩm tươi lại.'**
  String get storageGuideNote;

  /// No description provided for @storageGuideShelf.
  ///
  /// In vi, this message translates to:
  /// **'Kệ khô mát (không phải bếp nóng)'**
  String get storageGuideShelf;

  /// No description provided for @storageGuideFridge.
  ///
  /// In vi, this message translates to:
  /// **'Ngăn mát · ≤4 °C'**
  String get storageGuideFridge;

  /// No description provided for @storageGuideFreezer.
  ///
  /// In vi, this message translates to:
  /// **'Ngăn đông · ≤−18 °C'**
  String get storageGuideFreezer;

  /// No description provided for @storageGuideReminder.
  ///
  /// In vi, this message translates to:
  /// **'Mới mua hôm nay, đúng điều kiện · Nhắc {date}'**
  String storageGuideReminder(String date);

  /// No description provided for @storageGuideUseDate.
  ///
  /// In vi, this message translates to:
  /// **'Dùng ngày này'**
  String get storageGuideUseDate;

  /// No description provided for @cartExpand.
  ///
  /// In vi, this message translates to:
  /// **'Mở chỉnh sửa'**
  String get cartExpand;

  /// No description provided for @cartCollapse.
  ///
  /// In vi, this message translates to:
  /// **'Thu gọn'**
  String get cartCollapse;

  /// No description provided for @cartReference.
  ///
  /// In vi, this message translates to:
  /// **'Tham khảo'**
  String get cartReference;

  /// No description provided for @cartReferenceReminders.
  ///
  /// In vi, this message translates to:
  /// **'Mốc nhắc tham khảo'**
  String get cartReferenceReminders;

  /// No description provided for @cartSuggestedDays.
  ///
  /// In vi, this message translates to:
  /// **'+{count} ngày · Gợi ý'**
  String cartSuggestedDays(int count);

  /// No description provided for @cartFreshCheck.
  ///
  /// In vi, this message translates to:
  /// **'FreshCheck'**
  String get cartFreshCheck;

  /// No description provided for @cartFreshCheckDescription.
  ///
  /// In vi, this message translates to:
  /// **'Trả lời câu hỏi để kiểm tra độ tươi'**
  String get cartFreshCheckDescription;

  /// No description provided for @cartQuantityError.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số lớn hơn 0'**
  String get cartQuantityError;

  /// No description provided for @shoppingPurchaseExpiryPick.
  ///
  /// In vi, this message translates to:
  /// **'Chọn hạn sử dụng'**
  String get shoppingPurchaseExpiryPick;

  /// No description provided for @shoppingPurchasePriceLabel.
  ///
  /// In vi, this message translates to:
  /// **'Giá (VNĐ, tùy chọn)'**
  String get shoppingPurchasePriceLabel;

  /// No description provided for @shoppingPurchaseConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xác nhận'**
  String get shoppingPurchaseConfirm;

  /// No description provided for @subCurrentPlan.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang dùng'**
  String get subCurrentPlan;

  /// No description provided for @subInterestRegistered.
  ///
  /// In vi, this message translates to:
  /// **'Đã đăng ký quan tâm Premium'**
  String get subInterestRegistered;

  /// No description provided for @subInterestCta.
  ///
  /// In vi, this message translates to:
  /// **'Báo tôi khi ra mắt'**
  String get subInterestCta;

  /// No description provided for @subDisclaimer.
  ///
  /// In vi, this message translates to:
  /// **'Trong giai đoạn thử nghiệm, tất cả tính năng đang miễn phí. Sau này một số tính năng nâng cao (đồng bộ nhiều thiết bị, chia sẻ tủ bếp, báo cáo chi tiết) sẽ chuyển sang gói Premium — bạn sẽ được báo trước.'**
  String get subDisclaimer;

  /// No description provided for @subTierFree.
  ///
  /// In vi, this message translates to:
  /// **'Bản đầy đủ · miễn phí'**
  String get subTierFree;

  /// No description provided for @subTierMonthly.
  ///
  /// In vi, this message translates to:
  /// **'Premium tháng'**
  String get subTierMonthly;

  /// No description provided for @subTierYearly.
  ///
  /// In vi, this message translates to:
  /// **'Premium năm'**
  String get subTierYearly;

  /// No description provided for @subTierFamily.
  ///
  /// In vi, this message translates to:
  /// **'Premium gia đình'**
  String get subTierFamily;

  /// No description provided for @paywallTitle.
  ///
  /// In vi, this message translates to:
  /// **'SweepFood Premium sắp ra mắt'**
  String get paywallTitle;

  /// No description provided for @paywallSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Hiện tại bạn đang dùng miễn phí tất cả tính năng. Đăng ký để được báo khi Premium chính thức và nhận ưu đãi sớm.'**
  String get paywallSubtitle;

  /// No description provided for @paywallBenefit1.
  ///
  /// In vi, this message translates to:
  /// **'Kho nguyên liệu không giới hạn'**
  String get paywallBenefit1;

  /// No description provided for @paywallBenefit2.
  ///
  /// In vi, this message translates to:
  /// **'Quét tem và hóa đơn không giới hạn'**
  String get paywallBenefit2;

  /// No description provided for @paywallBenefit3.
  ///
  /// In vi, this message translates to:
  /// **'Lập thực đơn tuần và danh sách mua sắm'**
  String get paywallBenefit3;

  /// No description provided for @paywallBenefit4.
  ///
  /// In vi, this message translates to:
  /// **'Mục tiêu dinh dưỡng theo ngày'**
  String get paywallBenefit4;

  /// No description provided for @paywallBenefit5.
  ///
  /// In vi, this message translates to:
  /// **'Báo cáo thực phẩm đã tiết kiệm'**
  String get paywallBenefit5;

  /// No description provided for @paywallBenefit6.
  ///
  /// In vi, this message translates to:
  /// **'Chia sẻ tủ bếp cho tối đa 4 người'**
  String get paywallBenefit6;

  /// No description provided for @paywallSubmitted.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi nhận — cảm ơn bạn!'**
  String get paywallSubmitted;

  /// No description provided for @paywallNotifyMe.
  ///
  /// In vi, this message translates to:
  /// **'Nhận thông báo khi ra mắt'**
  String get paywallNotifyMe;

  /// No description provided for @paywallFinePrint.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tính phí · giá và gói đang trong giai đoạn kiểm chứng'**
  String get paywallFinePrint;

  /// No description provided for @favoritesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Món và thực đơn yêu thích'**
  String get favoritesTitle;

  /// No description provided for @favAddToMenuTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào thực đơn mẫu'**
  String get favAddToMenuTitle;

  /// No description provided for @cookingHistoryTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lịch sử nấu ăn'**
  String get cookingHistoryTitle;

  /// No description provided for @cookingHistoryDetailTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết phiên nấu'**
  String get cookingHistoryDetailTitle;

  /// No description provided for @cookingHistoryEmptyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có lịch sử nấu ăn'**
  String get cookingHistoryEmptyTitle;

  /// No description provided for @cookingHistoryEmptyMessage.
  ///
  /// In vi, this message translates to:
  /// **'Mỗi khi bạn hoàn tất nấu một món, phiên nấu sẽ được ghi lại ở đây.'**
  String get cookingHistoryEmptyMessage;

  /// No description provided for @cookingHistoryExploreSuggestions.
  ///
  /// In vi, this message translates to:
  /// **'Xem gợi ý món'**
  String get cookingHistoryExploreSuggestions;

  /// No description provided for @cookingHistoryServings.
  ///
  /// In vi, this message translates to:
  /// **'{count} phần'**
  String cookingHistoryServings(String count);

  /// No description provided for @cookingHistoryServingsCount.
  ///
  /// In vi, this message translates to:
  /// **'Số phần'**
  String get cookingHistoryServingsCount;

  /// No description provided for @cookingHistoryCompletedAt.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tất lúc'**
  String get cookingHistoryCompletedAt;

  /// No description provided for @cookingHistoryDeductionMode.
  ///
  /// In vi, this message translates to:
  /// **'Cách trừ kho'**
  String get cookingHistoryDeductionMode;

  /// No description provided for @cookingHistoryLeftoverSaved.
  ///
  /// In vi, this message translates to:
  /// **'Món ăn thừa đã lưu'**
  String get cookingHistoryLeftoverSaved;

  /// No description provided for @cookingHistoryDeductedIngredients.
  ///
  /// In vi, this message translates to:
  /// **'NGUYÊN LIỆU ĐÃ TRỪ'**
  String get cookingHistoryDeductedIngredients;

  /// No description provided for @cookingHistoryNoDeductions.
  ///
  /// In vi, this message translates to:
  /// **'Không có nguyên liệu nào bị trừ trong phiên này.'**
  String get cookingHistoryNoDeductions;

  /// No description provided for @cookingHistoryBatchPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Lô kho {id}'**
  String cookingHistoryBatchPrefix(String id);

  /// No description provided for @commonYes.
  ///
  /// In vi, this message translates to:
  /// **'Có'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In vi, this message translates to:
  /// **'Không'**
  String get commonNo;

  /// No description provided for @dietVegetarian.
  ///
  /// In vi, this message translates to:
  /// **'Ăn chay'**
  String get dietVegetarian;

  /// No description provided for @dietVegetarianDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ăn chay linh hoạt: loại bỏ thịt, cá, hải sản, trứng; giữ món chay nền tảng và gợi ý thay thế gia vị (nước mắm chay, dầu hào nấm) khi cần.'**
  String get dietVegetarianDesc;

  /// No description provided for @nutritionDisclaimer.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý tham khảo, không thay lời khuyên của bác sĩ'**
  String get nutritionDisclaimer;

  /// No description provided for @nutritionProfileTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ ăn uống'**
  String get nutritionProfileTitle;

  /// No description provided for @nutritionProfileSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Cá nhân hoá gợi ý món theo khẩu phần, chế độ ăn, bệnh nền và dị ứng.'**
  String get nutritionProfileSubtitle;

  /// No description provided for @nutritionProfileRowSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'{servings} người · {diet}'**
  String nutritionProfileRowSubtitle(int servings, String diet);

  /// No description provided for @nutritionProfileFilterBadge.
  ///
  /// In vi, this message translates to:
  /// **'{count} ràng buộc'**
  String nutritionProfileFilterBadge(int count);

  /// No description provided for @nutritionProfileSaveCta.
  ///
  /// In vi, this message translates to:
  /// **'Lưu hồ sơ ăn uống'**
  String get nutritionProfileSaveCta;

  /// No description provided for @nutritionProfileSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu hồ sơ ăn uống. Gợi ý món sẽ được cập nhật.'**
  String get nutritionProfileSaved;

  /// No description provided for @nutritionCustomize.
  ///
  /// In vi, this message translates to:
  /// **'Tùy chỉnh hồ sơ'**
  String get nutritionCustomize;

  /// No description provided for @nutritionNoAllergiesDeclared.
  ///
  /// In vi, this message translates to:
  /// **'Chưa khai báo dị ứng'**
  String get nutritionNoAllergiesDeclared;

  /// No description provided for @nutritionNotDeclared.
  ///
  /// In vi, this message translates to:
  /// **'Chưa khai báo'**
  String get nutritionNotDeclared;

  /// No description provided for @nutritionKitchenPrefs.
  ///
  /// In vi, this message translates to:
  /// **'Khẩu phần (mặc định)'**
  String get nutritionKitchenPrefs;

  /// No description provided for @foodOverviewHeading.
  ///
  /// In vi, this message translates to:
  /// **'Thể trạng & chế độ'**
  String get foodOverviewHeading;

  /// No description provided for @foodSafetyHeading.
  ///
  /// In vi, this message translates to:
  /// **'An toàn & khẩu vị'**
  String get foodSafetyHeading;

  /// No description provided for @foodMealHeading.
  ///
  /// In vi, this message translates to:
  /// **'Thiết lập bữa ăn'**
  String get foodMealHeading;

  /// No description provided for @foodNone.
  ///
  /// In vi, this message translates to:
  /// **'Không có'**
  String get foodNone;

  /// No description provided for @foodIncreaseServings.
  ///
  /// In vi, this message translates to:
  /// **'Tăng khẩu phần mặc định'**
  String get foodIncreaseServings;

  /// No description provided for @foodDecreaseServings.
  ///
  /// In vi, this message translates to:
  /// **'Giảm khẩu phần mặc định'**
  String get foodDecreaseServings;

  /// No description provided for @foodWeeklySummary.
  ///
  /// In vi, this message translates to:
  /// **'{energy} kcal · {protein} g đạm · {days} ngày'**
  String foodWeeklySummary(String energy, int protein, int days);

  /// No description provided for @foodSetupStart.
  ///
  /// In vi, this message translates to:
  /// **'Thiết lập hồ sơ ăn uống'**
  String get foodSetupStart;

  /// No description provided for @foodSetupContinue.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục thiết lập'**
  String get foodSetupContinue;

  /// No description provided for @foodSetupPartial.
  ///
  /// In vi, this message translates to:
  /// **'Đang thiết lập'**
  String get foodSetupPartial;

  /// No description provided for @foodSetupComplete.
  ///
  /// In vi, this message translates to:
  /// **'Đã hoàn tất'**
  String get foodSetupComplete;

  /// No description provided for @noAvoidedFoods.
  ///
  /// In vi, this message translates to:
  /// **'Không kiêng nguyên liệu nào'**
  String get noAvoidedFoods;

  /// No description provided for @formNotSetUp.
  ///
  /// In vi, this message translates to:
  /// **'Chưa thiết lập'**
  String get formNotSetUp;

  /// No description provided for @setupReminderTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn thiện gợi ý cho căn bếp'**
  String get setupReminderTitle;

  /// No description provided for @setupWeeklyForm.
  ///
  /// In vi, this message translates to:
  /// **'Cá nhân hóa thực đơn tuần'**
  String get setupWeeklyForm;

  /// No description provided for @setupLater.
  ///
  /// In vi, this message translates to:
  /// **'Để sau'**
  String get setupLater;

  /// No description provided for @nutritionMeasurements.
  ///
  /// In vi, this message translates to:
  /// **'Chiều cao · Cân nặng'**
  String get nutritionMeasurements;

  /// No description provided for @nutritionMeasurementMissing.
  ///
  /// In vi, this message translates to:
  /// **'Chưa cập nhật'**
  String get nutritionMeasurementMissing;

  /// No description provided for @nutritionNoKnownAllergies.
  ///
  /// In vi, this message translates to:
  /// **'Không có dị ứng đã biết'**
  String get nutritionNoKnownAllergies;

  /// No description provided for @nutritionNoHealthNotes.
  ///
  /// In vi, this message translates to:
  /// **'Không có lưu ý đặc biệt'**
  String get nutritionNoHealthNotes;

  /// No description provided for @nutritionProfileHouseholdTitle.
  ///
  /// In vi, this message translates to:
  /// **'Số người ăn'**
  String get nutritionProfileHouseholdTitle;

  /// No description provided for @nutritionProfileHouseholdHint.
  ///
  /// In vi, this message translates to:
  /// **'Số phần được chọn sẵn khi bạn mở món để nấu. Bạn vẫn có thể đổi cho từng lần nấu.'**
  String get nutritionProfileHouseholdHint;

  /// No description provided for @nutritionProfileHouseholdValue.
  ///
  /// In vi, this message translates to:
  /// **'{count} phần'**
  String nutritionProfileHouseholdValue(int count);

  /// No description provided for @nutritionProfileDietTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ ăn'**
  String get nutritionProfileDietTitle;

  /// No description provided for @nutritionProfileDietHint.
  ///
  /// In vi, this message translates to:
  /// **'Ăn chay là bộ lọc cứng; các lựa chọn còn lại ưu tiên khi xếp hạng món.'**
  String get nutritionProfileDietHint;

  /// No description provided for @nutritionProfileHardFilterTag.
  ///
  /// In vi, this message translates to:
  /// **'Lọc cứng'**
  String get nutritionProfileHardFilterTag;

  /// No description provided for @nutritionProfileHealthTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tình trạng sức khoẻ'**
  String get nutritionProfileHealthTitle;

  /// No description provided for @nutritionProfileHealthHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn nhiều nếu cần. Các món vi phạm sẽ được loại tự động.'**
  String get nutritionProfileHealthHint;

  /// No description provided for @nutritionProfileAllergiesTitle.
  ///
  /// In vi, this message translates to:
  /// **'Dị ứng thực phẩm'**
  String get nutritionProfileAllergiesTitle;

  /// No description provided for @nutritionProfileAllergiesHint.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên loại nhầm hơn bỏ sót: món không chắc chắn sẽ bị ẩn.'**
  String get nutritionProfileAllergiesHint;

  /// No description provided for @nutritionProfileDislikedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Món hoặc nguyên liệu không ăn'**
  String get nutritionProfileDislikedTitle;

  /// No description provided for @nutritionProfileDislikedHint.
  ///
  /// In vi, this message translates to:
  /// **'Gõ để tìm trong danh mục nguyên liệu hoặc tự thêm tên bất kỳ.'**
  String get nutritionProfileDislikedHint;

  /// No description provided for @nutritionProfileDislikedFieldHint.
  ///
  /// In vi, this message translates to:
  /// **'Ví dụ: rau mùi, hành tây, mắm tôm…'**
  String get nutritionProfileDislikedFieldHint;

  /// No description provided for @nutritionProfileDislikedAdd.
  ///
  /// In vi, this message translates to:
  /// **'Thêm'**
  String get nutritionProfileDislikedAdd;

  /// No description provided for @nutritionProfileDislikedEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có nguyên liệu nào trong danh sách loại trừ.'**
  String get nutritionProfileDislikedEmpty;

  /// No description provided for @nutritionProfileDislikedLimit.
  ///
  /// In vi, this message translates to:
  /// **'Tối đa 50 nguyên liệu loại trừ.'**
  String get nutritionProfileDislikedLimit;

  /// No description provided for @healthCondDiabetes.
  ///
  /// In vi, this message translates to:
  /// **'Tiểu đường'**
  String get healthCondDiabetes;

  /// No description provided for @healthCondDiabetesDesc.
  ///
  /// In vi, this message translates to:
  /// **'Đường < 10g và tinh bột < 45g / suất'**
  String get healthCondDiabetesDesc;

  /// No description provided for @healthCondHypertension.
  ///
  /// In vi, this message translates to:
  /// **'Cao huyết áp'**
  String get healthCondHypertension;

  /// No description provided for @healthCondHypertensionDesc.
  ///
  /// In vi, this message translates to:
  /// **'Natri < 1.000 mg / suất'**
  String get healthCondHypertensionDesc;

  /// No description provided for @healthCondGout.
  ///
  /// In vi, this message translates to:
  /// **'Gout'**
  String get healthCondGout;

  /// No description provided for @healthCondGoutDesc.
  ///
  /// In vi, this message translates to:
  /// **'Loại thịt đỏ, nội tạng và hải sản giàu purin'**
  String get healthCondGoutDesc;

  /// No description provided for @healthCondGastritis.
  ///
  /// In vi, this message translates to:
  /// **'Đau dạ dày'**
  String get healthCondGastritis;

  /// No description provided for @healthCondGastritisDesc.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ các món chiên, rán nhiều dầu mỡ'**
  String get healthCondGastritisDesc;

  /// No description provided for @healthCondKetoLowCarb.
  ///
  /// In vi, this message translates to:
  /// **'Keto / low-carb'**
  String get healthCondKetoLowCarb;

  /// No description provided for @healthCondKetoLowCarbDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tinh bột ≤ 20g / suất'**
  String get healthCondKetoLowCarbDesc;

  /// No description provided for @healthCondKidneyStone.
  ///
  /// In vi, this message translates to:
  /// **'Người sỏi thận'**
  String get healthCondKidneyStone;

  /// No description provided for @healthCondKidneyStoneDesc.
  ///
  /// In vi, this message translates to:
  /// **'Hạn chế oxalat cao, giảm mặn và nội tạng'**
  String get healthCondKidneyStoneDesc;

  /// No description provided for @chipAdaptableDish.
  ///
  /// In vi, this message translates to:
  /// **'Có thể điều chỉnh'**
  String get chipAdaptableDish;

  /// No description provided for @adaptationCardTitle.
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh khi nấu'**
  String get adaptationCardTitle;

  /// No description provided for @adaptationCardCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} mục'**
  String adaptationCardCount(int count);

  /// No description provided for @adaptationCardExpand.
  ///
  /// In vi, this message translates to:
  /// **'Xem chi tiết'**
  String get adaptationCardExpand;

  /// No description provided for @adaptationCardCollapse.
  ///
  /// In vi, this message translates to:
  /// **'Thu gọn'**
  String get adaptationCardCollapse;

  /// No description provided for @adaptationCardReadOnlyHint.
  ///
  /// In vi, this message translates to:
  /// **'Chỉ áp dụng lúc nấu — định lượng tủ lạnh & danh sách mua sắm giữ nguyên.'**
  String get adaptationCardReadOnlyHint;

  /// No description provided for @adaptationActionReduce.
  ///
  /// In vi, this message translates to:
  /// **'Giảm'**
  String get adaptationActionReduce;

  /// No description provided for @adaptationActionSubstitute.
  ///
  /// In vi, this message translates to:
  /// **'Thay thế'**
  String get adaptationActionSubstitute;

  /// No description provided for @adaptationActionOmit.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ'**
  String get adaptationActionOmit;

  /// No description provided for @adaptationActionNote.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ý'**
  String get adaptationActionNote;

  /// No description provided for @adaptationBadgeReduceStrong.
  ///
  /// In vi, this message translates to:
  /// **'↓ Giảm 50–70%'**
  String get adaptationBadgeReduceStrong;

  /// No description provided for @adaptationBadgeReduceLight.
  ///
  /// In vi, this message translates to:
  /// **'↓ Dùng ít hơn'**
  String get adaptationBadgeReduceLight;

  /// No description provided for @adaptationBadgeOmit.
  ///
  /// In vi, this message translates to:
  /// **'✕ Nên bỏ'**
  String get adaptationBadgeOmit;

  /// No description provided for @adaptationBadgeSubstitute.
  ///
  /// In vi, this message translates to:
  /// **'⇄ Thay chay'**
  String get adaptationBadgeSubstitute;

  /// No description provided for @allergyShellfish.
  ///
  /// In vi, this message translates to:
  /// **'Hải sản có vỏ'**
  String get allergyShellfish;

  /// No description provided for @allergyShellfishExamples.
  ///
  /// In vi, this message translates to:
  /// **'Tôm, cua, ghẹ, sò, nghêu, hến, ốc, mực'**
  String get allergyShellfishExamples;

  /// No description provided for @allergyFish.
  ///
  /// In vi, this message translates to:
  /// **'Cá'**
  String get allergyFish;

  /// No description provided for @allergyFishExamples.
  ///
  /// In vi, this message translates to:
  /// **'Các loại cá, nước mắm, chả cá'**
  String get allergyFishExamples;

  /// No description provided for @allergyPeanut.
  ///
  /// In vi, this message translates to:
  /// **'Đậu phộng'**
  String get allergyPeanut;

  /// No description provided for @allergyPeanutExamples.
  ///
  /// In vi, this message translates to:
  /// **'Đậu phộng, bơ đậu phộng'**
  String get allergyPeanutExamples;

  /// No description provided for @allergyEgg.
  ///
  /// In vi, this message translates to:
  /// **'Trứng'**
  String get allergyEgg;

  /// No description provided for @allergyEggExamples.
  ///
  /// In vi, this message translates to:
  /// **'Trứng gà, trứng vịt, trứng cút'**
  String get allergyEggExamples;

  /// No description provided for @allergyDairy.
  ///
  /// In vi, this message translates to:
  /// **'Sữa'**
  String get allergyDairy;

  /// No description provided for @allergyDairyExamples.
  ///
  /// In vi, this message translates to:
  /// **'Sữa, phô mai, bơ, kem'**
  String get allergyDairyExamples;

  /// No description provided for @allergySoy.
  ///
  /// In vi, this message translates to:
  /// **'Đậu nành'**
  String get allergySoy;

  /// No description provided for @allergySoyExamples.
  ///
  /// In vi, this message translates to:
  /// **'Đậu phụ, sữa đậu nành, nước tương'**
  String get allergySoyExamples;

  /// No description provided for @allergyGluten.
  ///
  /// In vi, this message translates to:
  /// **'Gluten'**
  String get allergyGluten;

  /// No description provided for @allergyGlutenExamples.
  ///
  /// In vi, this message translates to:
  /// **'Bột mì, bánh mì, mì sợi lúa mì'**
  String get allergyGlutenExamples;

  /// No description provided for @allergySesame.
  ///
  /// In vi, this message translates to:
  /// **'Mè'**
  String get allergySesame;

  /// No description provided for @allergySesameExamples.
  ///
  /// In vi, this message translates to:
  /// **'Mè, dầu mè'**
  String get allergySesameExamples;

  /// No description provided for @suggestionsFitReasonsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Vì sao hợp với hồ sơ của bạn'**
  String get suggestionsFitReasonsTitle;

  /// No description provided for @suggestionsEmptyFilteredTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có món hợp với hồ sơ hiện tại'**
  String get suggestionsEmptyFilteredTitle;

  /// No description provided for @suggestionsEmptyFilteredBody.
  ///
  /// In vi, this message translates to:
  /// **'Không tìm được món phù hợp với kho và tùy chọn đã lưu. Hãy thử thêm nguyên liệu và giữ thông tin dị ứng chính xác.'**
  String get suggestionsEmptyFilteredBody;

  /// No description provided for @suggestionsReviewProfileCta.
  ///
  /// In vi, this message translates to:
  /// **'Xem hồ sơ ăn uống'**
  String get suggestionsReviewProfileCta;

  /// No description provided for @homeKitchenHealth.
  ///
  /// In vi, this message translates to:
  /// **'Nhịp bếp hôm nay'**
  String get homeKitchenHealth;

  /// No description provided for @homeFreshCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} tươi tốt'**
  String homeFreshCount(int count);

  /// No description provided for @homeNearExpiryCta.
  ///
  /// In vi, this message translates to:
  /// **'Nấu cứu {count} đồ cận hạn'**
  String homeNearExpiryCta(int count);

  /// No description provided for @homeAllFreshTitle.
  ///
  /// In vi, this message translates to:
  /// **'Tủ bếp đang rất tươi!'**
  String get homeAllFreshTitle;

  /// No description provided for @homeQuickActionsLabel.
  ///
  /// In vi, this message translates to:
  /// **'Thao tác nhanh'**
  String get homeQuickActionsLabel;

  /// No description provided for @pantrySwipeConsume.
  ///
  /// In vi, this message translates to:
  /// **'Dùng hết'**
  String get pantrySwipeConsume;

  /// No description provided for @pantrySwipeAdjust.
  ///
  /// In vi, this message translates to:
  /// **'Điều chỉnh'**
  String get pantrySwipeAdjust;

  /// No description provided for @pantryFreshnessCheckCta.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra độ tươi ngay'**
  String get pantryFreshnessCheckCta;

  /// No description provided for @pantryFreshnessCheckSub.
  ///
  /// In vi, this message translates to:
  /// **'Trả lời 2–3 câu cảm quan để ước tính hạn dùng an toàn'**
  String get pantryFreshnessCheckSub;

  /// No description provided for @pantryRestored.
  ///
  /// In vi, this message translates to:
  /// **'Đã hoàn tác {name} vào kho'**
  String pantryRestored(String name);

  /// No description provided for @suggestionsFilterAll.
  ///
  /// In vi, this message translates to:
  /// **'Tất cả'**
  String get suggestionsFilterAll;

  /// No description provided for @suggestionsFilterNearExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Cứu đồ cận hạn'**
  String get suggestionsFilterNearExpiry;

  /// No description provided for @suggestionsFilterReadyToCook.
  ///
  /// In vi, this message translates to:
  /// **'Đủ nấu ngay'**
  String get suggestionsFilterReadyToCook;

  /// No description provided for @suggestionsFilterQuick.
  ///
  /// In vi, this message translates to:
  /// **'≤ 20 phút'**
  String get suggestionsFilterQuick;

  /// No description provided for @dishGuidedCookCta.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ nấu từng bước'**
  String get dishGuidedCookCta;

  /// No description provided for @dishStepOf.
  ///
  /// In vi, this message translates to:
  /// **'Bước {current}/{total}'**
  String dishStepOf(int current, int total);

  /// No description provided for @dishTimerStart.
  ///
  /// In vi, this message translates to:
  /// **'Hẹn giờ {minutes} phút'**
  String dishTimerStart(int minutes);

  /// No description provided for @dishTimerPause.
  ///
  /// In vi, this message translates to:
  /// **'Tạm dừng'**
  String get dishTimerPause;

  /// No description provided for @dishTimerResume.
  ///
  /// In vi, this message translates to:
  /// **'Tiếp tục'**
  String get dishTimerResume;

  /// No description provided for @dishTimerDone.
  ///
  /// In vi, this message translates to:
  /// **'Hết giờ!'**
  String get dishTimerDone;

  /// No description provided for @dishNextStep.
  ///
  /// In vi, this message translates to:
  /// **'Bước tiếp'**
  String get dishNextStep;

  /// No description provided for @dishPrevStep.
  ///
  /// In vi, this message translates to:
  /// **'Trước'**
  String get dishPrevStep;

  /// No description provided for @dishFinishCooking.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tất và Trừ kho'**
  String get dishFinishCooking;

  /// No description provided for @dishTabIngredients.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu'**
  String get dishTabIngredients;

  /// No description provided for @dishTabSteps.
  ///
  /// In vi, this message translates to:
  /// **'Cách làm'**
  String get dishTabSteps;

  /// No description provided for @dishTabNutrition.
  ///
  /// In vi, this message translates to:
  /// **'Dinh dưỡng'**
  String get dishTabNutrition;

  /// No description provided for @shoppingProgressLabel.
  ///
  /// In vi, this message translates to:
  /// **'Đã mua {bought}/{total} món'**
  String shoppingProgressLabel(int bought, int total);

  /// No description provided for @shoppingRemainingLabel.
  ///
  /// In vi, this message translates to:
  /// **'Còn {count} món cần mua'**
  String shoppingRemainingLabel(int count);

  /// No description provided for @mealPlanDayEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn món'**
  String get mealPlanDayEmpty;

  /// No description provided for @mealPlanDayNutrition.
  ///
  /// In vi, this message translates to:
  /// **'Tổng dự kiến · {kcal} kcal'**
  String mealPlanDayNutrition(int kcal);

  /// No description provided for @purchasePresetDays.
  ///
  /// In vi, this message translates to:
  /// **'+{days} ngày'**
  String purchasePresetDays(int days);

  /// No description provided for @paywallCompareFree.
  ///
  /// In vi, this message translates to:
  /// **'Hiện tại · Miễn phí'**
  String get paywallCompareFree;

  /// No description provided for @paywallComparePro.
  ///
  /// In vi, this message translates to:
  /// **'Premium · Sắp ra mắt'**
  String get paywallComparePro;

  /// No description provided for @settingsCookedStats.
  ///
  /// In vi, this message translates to:
  /// **'{count} món đã nấu'**
  String settingsCookedStats(int count);

  /// No description provided for @settingsSavedStats.
  ///
  /// In vi, this message translates to:
  /// **'{count} nguyên liệu đã cứu'**
  String settingsSavedStats(int count);

  /// No description provided for @passportSavedMass.
  ///
  /// In vi, this message translates to:
  /// **'Đã cứu'**
  String get passportSavedMass;

  /// No description provided for @passportOnTime.
  ///
  /// In vi, this message translates to:
  /// **'Kịp hạn'**
  String get passportOnTime;

  /// No description provided for @passportMeals.
  ///
  /// In vi, this message translates to:
  /// **'Món đã nấu'**
  String get passportMeals;

  /// No description provided for @passportFavoritesCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} đã lưu'**
  String passportFavoritesCount(int count);

  /// No description provided for @safetySyncPending.
  ///
  /// In vi, this message translates to:
  /// **'Thay đổi chưa được máy chủ xác nhận. Hãy kết nối và thử lại trước khi dùng gợi ý hoặc thực đơn.'**
  String get safetySyncPending;

  /// No description provided for @safetySyncLoading.
  ///
  /// In vi, this message translates to:
  /// **'Đang kiểm tra tùy chọn an toàn. Gợi ý và thực đơn chưa khả dụng cho đến khi kiểm tra xong.'**
  String get safetySyncLoading;

  /// No description provided for @safetySyncConflict.
  ///
  /// In vi, this message translates to:
  /// **'Tùy chọn trên máy và máy chủ khác nhau. Hãy xem các giá trị trước khi lựa chọn.'**
  String get safetySyncConflict;

  /// No description provided for @safetySyncRetry.
  ///
  /// In vi, this message translates to:
  /// **'Thử lại'**
  String get safetySyncRetry;

  /// No description provided for @safetySyncReview.
  ///
  /// In vi, this message translates to:
  /// **'Xem khác biệt'**
  String get safetySyncReview;

  /// No description provided for @safetySyncServer.
  ///
  /// In vi, this message translates to:
  /// **'Máy chủ'**
  String get safetySyncServer;

  /// No description provided for @safetySyncDevice.
  ///
  /// In vi, this message translates to:
  /// **'Thiết bị này'**
  String get safetySyncDevice;

  /// No description provided for @safetySyncMissing.
  ///
  /// In vi, this message translates to:
  /// **'(chưa đặt)'**
  String get safetySyncMissing;

  /// No description provided for @safetySyncUseServer.
  ///
  /// In vi, this message translates to:
  /// **'Dùng giá trị máy chủ'**
  String get safetySyncUseServer;

  /// No description provided for @safetySyncKeepDevice.
  ///
  /// In vi, this message translates to:
  /// **'Giữ giá trị trên máy'**
  String get safetySyncKeepDevice;

  /// No description provided for @safetySyncClose.
  ///
  /// In vi, this message translates to:
  /// **'Đóng'**
  String get safetySyncClose;

  /// No description provided for @mealPlanNoDates.
  ///
  /// In vi, this message translates to:
  /// **'Không còn ngày đã chọn trong tuần này sau ngày bắt đầu của bạn.'**
  String get mealPlanNoDates;

  /// No description provided for @mealTimePassed.
  ///
  /// In vi, this message translates to:
  /// **'Bữa đã qua'**
  String get mealTimePassed;

  /// No description provided for @mealSlotsAllPassed.
  ///
  /// In vi, this message translates to:
  /// **'Các bữa đã chọn đều đã qua. Hãy chọn bữa khác hoặc tuần sau.'**
  String get mealSlotsAllPassed;

  /// No description provided for @mealProposalExpired.
  ///
  /// In vi, this message translates to:
  /// **'Một bữa trong đề xuất đã qua giờ. Hãy tạo đề xuất mới cho các bữa còn lại.'**
  String get mealProposalExpired;

  /// No description provided for @safetySyncDiet.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ ăn'**
  String get safetySyncDiet;

  /// No description provided for @safetySyncAllergies.
  ///
  /// In vi, this message translates to:
  /// **'Dị ứng'**
  String get safetySyncAllergies;

  /// No description provided for @safetySyncConditions.
  ///
  /// In vi, this message translates to:
  /// **'Tình trạng sức khỏe'**
  String get safetySyncConditions;

  /// No description provided for @safetySyncHousehold.
  ///
  /// In vi, this message translates to:
  /// **'Số người trong gia đình'**
  String get safetySyncHousehold;

  /// No description provided for @safetySyncDisliked.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu không thích'**
  String get safetySyncDisliked;

  /// No description provided for @safetySyncNull.
  ///
  /// In vi, this message translates to:
  /// **'(giá trị rỗng)'**
  String get safetySyncNull;

  /// No description provided for @safetySyncError.
  ///
  /// In vi, this message translates to:
  /// **'Không thể hoàn tất thao tác. Hãy kiểm tra kết nối và thử lại.'**
  String get safetySyncError;

  /// No description provided for @safetySyncDiscardPending.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ thay đổi trên máy và tải lại'**
  String get safetySyncDiscardPending;

  /// No description provided for @safetySyncUnpatchedNotice.
  ///
  /// In vi, this message translates to:
  /// **'Các tùy chọn an toàn khác không được sửa trên thiết bị có thể đã thay đổi trên máy chủ và sẽ giữ giá trị máy chủ.'**
  String get safetySyncUnpatchedNotice;

  /// No description provided for @safetyAllergyQuestion.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có dị ứng thực phẩm nào không?'**
  String get safetyAllergyQuestion;

  /// No description provided for @safetyAllergyExplanation.
  ///
  /// In vi, this message translates to:
  /// **'Chúng tôi lọc chất gây dị ứng đã biết dựa trên dữ liệu nguyên liệu hiện có. Dữ liệu thiếu hoặc chưa đầy đủ không thể xác nhận an toàn; hãy luôn kiểm tra nguyên liệu.'**
  String get safetyAllergyExplanation;

  /// No description provided for @safetyNoAllergies.
  ///
  /// In vi, this message translates to:
  /// **'Không có dị ứng đã biết'**
  String get safetyNoAllergies;

  /// No description provided for @safetyNoAllergiesDescription.
  ///
  /// In vi, this message translates to:
  /// **'Chưa chọn nhóm dị ứng'**
  String get safetyNoAllergiesDescription;

  /// No description provided for @mealPlanNoAccountableRecipes.
  ///
  /// In vi, this message translates to:
  /// **'Không có món nào có thể được kiểm tra theo tùy chọn an toàn với dữ liệu nguyên liệu hiện có.'**
  String get mealPlanNoAccountableRecipes;

  /// No description provided for @mealPlanPartialNutrition.
  ///
  /// In vi, this message translates to:
  /// **'Một số dữ liệu dinh dưỡng còn thiếu. Tổng dinh dưỡng có thể chưa đầy đủ.'**
  String get mealPlanPartialNutrition;

  /// No description provided for @safetyCookUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Không thể kiểm tra món này theo tùy chọn an toàn của bạn. Hãy kiểm tra kết nối và thử lại.'**
  String get safetyCookUnavailable;

  /// No description provided for @findPantryAlternative.
  ///
  /// In vi, this message translates to:
  /// **'Tìm món khác từ cùng tủ'**
  String get findPantryAlternative;

  /// No description provided for @noPantryAlternative.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tìm thấy món khác đủ điều kiện'**
  String get noPantryAlternative;

  /// No description provided for @noPantryAlternativeBody.
  ///
  /// In vi, this message translates to:
  /// **'Với nguyên liệu trong tủ và các hạn chế của bạn, hiện chưa có món khác đủ căn cứ để gợi ý.'**
  String get noPantryAlternativeBody;

  /// No description provided for @safetyDiagnosticIntro.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có món phù hợp từ tủ hiện tại'**
  String get safetyDiagnosticIntro;

  /// No description provided for @safetyEmptySubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Các món khớp với tủ lạnh đang xung đột với hồ sơ ăn uống của bạn.'**
  String get safetyEmptySubtitle;

  /// No description provided for @safetyDiagnosticSummaryTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lý do lọc theo hồ sơ'**
  String get safetyDiagnosticSummaryTitle;

  /// No description provided for @safetyDiagnosticCount.
  ///
  /// In vi, this message translates to:
  /// **'{count} hạn chế'**
  String safetyDiagnosticCount(int count);

  /// No description provided for @safetyDiagnosticAllergyPrefix.
  ///
  /// In vi, this message translates to:
  /// **'Dị ứng {name}'**
  String safetyDiagnosticAllergyPrefix(String name);

  /// No description provided for @safetyDiagnosticInSteps.
  ///
  /// In vi, this message translates to:
  /// **'Trong bước chế biến'**
  String get safetyDiagnosticInSteps;

  /// No description provided for @safetyDiagnosticFooterNote.
  ///
  /// In vi, this message translates to:
  /// **'Bộ lọc chỉ tham khảo dữ liệu công thức, không xác nhận an toàn tuyệt đối.'**
  String get safetyDiagnosticFooterNote;

  /// No description provided for @safetyDiagnosticConstraint.
  ///
  /// In vi, this message translates to:
  /// **'Hạn chế'**
  String get safetyDiagnosticConstraint;

  /// No description provided for @safetyDiagnosticConflict.
  ///
  /// In vi, this message translates to:
  /// **'Một nguyên liệu trong công thức xung đột với hạn chế này.'**
  String get safetyDiagnosticConflict;

  /// No description provided for @safetyDiagnosticUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Chưa đủ bằng chứng được duyệt để đánh giá hạn chế này.'**
  String get safetyDiagnosticUnknown;

  /// No description provided for @safetyDiagnosticIngredient.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu trong công thức'**
  String get safetyDiagnosticIngredient;

  /// No description provided for @allergyUnverifiedWarning.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ý dị ứng: Công thức chỉ được kiểm tra theo thông tin hiện có, không bảo đảm an toàn. Kiểm tra kỹ nhãn, thành phần và nguy cơ tiếp xúc chéo trước khi mua hoặc ăn.'**
  String get allergyUnverifiedWarning;

  /// No description provided for @fridgeReviewTitle.
  ///
  /// In vi, this message translates to:
  /// **'Duyệt nguyên liệu'**
  String get fridgeReviewTitle;

  /// No description provided for @fridgeReviewMissingDetails.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên và số lượng cho từng món đã chọn.'**
  String get fridgeReviewMissingDetails;

  /// No description provided for @fridgeReviewMissingQuantity.
  ///
  /// In vi, this message translates to:
  /// **'Chưa có số lượng'**
  String get fridgeReviewMissingQuantity;

  /// No description provided for @fridgeReviewIdentityHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn nguyên liệu trong danh mục hoặc nhập tên thủ công.'**
  String get fridgeReviewIdentityHint;

  /// No description provided for @fridgeReviewUseManual.
  ///
  /// In vi, this message translates to:
  /// **'Dùng tên nhập tay'**
  String get fridgeReviewUseManual;

  /// No description provided for @homeGreetingWithCount.
  ///
  /// In vi, this message translates to:
  /// **'{greeting} · Kho có {count} món'**
  String homeGreetingWithCount(String greeting, int count);

  /// No description provided for @homeNearExpiryTitle.
  ///
  /// In vi, this message translates to:
  /// **'{count} món đến hạn trong 2 ngày'**
  String homeNearExpiryTitle(int count);

  /// No description provided for @homeNearExpiryExtra.
  ///
  /// In vi, this message translates to:
  /// **' · +{count} món'**
  String homeNearExpiryExtra(int count);

  /// No description provided for @homeRescueNowCta.
  ///
  /// In vi, this message translates to:
  /// **'Cứu ngay'**
  String get homeRescueNowCta;

  /// No description provided for @homeOpenPantryCta.
  ///
  /// In vi, this message translates to:
  /// **'Mở kho ›'**
  String get homeOpenPantryCta;

  /// No description provided for @homeFindFromPantryCta.
  ///
  /// In vi, this message translates to:
  /// **'Tìm món từ đồ sẵn có ›'**
  String get homeFindFromPantryCta;

  /// No description provided for @homeCookNowCountCta.
  ///
  /// In vi, this message translates to:
  /// **'Nấu ngay được {count} món từ đồ sẵn có ›'**
  String homeCookNowCountCta(int count);

  /// No description provided for @homeUpcomingMealTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bữa ăn sắp tới'**
  String get homeUpcomingMealTitle;

  /// No description provided for @homeFullWeekScheduleCta.
  ///
  /// In vi, this message translates to:
  /// **'Lịch cả tuần'**
  String get homeFullWeekScheduleCta;

  /// No description provided for @homeMealMinutes.
  ///
  /// In vi, this message translates to:
  /// **'{minutes} phút'**
  String homeMealMinutes(int minutes);

  /// No description provided for @homeMealServings.
  ///
  /// In vi, this message translates to:
  /// **'{servings} phần'**
  String homeMealServings(num servings);

  /// No description provided for @homeMealUnscheduled.
  ///
  /// In vi, this message translates to:
  /// **'Bữa này chưa lên lịch'**
  String get homeMealUnscheduled;

  /// No description provided for @homeMealSelectedFallback.
  ///
  /// In vi, this message translates to:
  /// **'Món đã chọn'**
  String get homeMealSelectedFallback;

  /// No description provided for @homeMealUnscheduledHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn món từ nguyên liệu trong kho'**
  String get homeMealUnscheduledHint;

  /// No description provided for @homeMealPickForSlotCta.
  ///
  /// In vi, this message translates to:
  /// **'Chọn món cho bữa {slot}'**
  String homeMealPickForSlotCta(String slot);

  /// No description provided for @homeMealViewRecipeAgainCta.
  ///
  /// In vi, this message translates to:
  /// **'Xem lại công thức'**
  String get homeMealViewRecipeAgainCta;

  /// No description provided for @homeMealViewCookGuideCta.
  ///
  /// In vi, this message translates to:
  /// **'Xem cách nấu'**
  String get homeMealViewCookGuideCta;

  /// No description provided for @homeWeeklyPlanTitle.
  ///
  /// In vi, this message translates to:
  /// **'Kế hoạch tuần này'**
  String get homeWeeklyPlanTitle;

  /// No description provided for @homeWeeklyPlanSetupTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thiết lập thực đơn tuần'**
  String get homeWeeklyPlanSetupTitle;

  /// No description provided for @homeWeeklyPlanTargetSummary.
  ///
  /// In vi, this message translates to:
  /// **'{kcal} kcal · {protein}g đạm/ngày'**
  String homeWeeklyPlanTargetSummary(String kcal, int protein);

  /// No description provided for @homeWeeklyPlanSetupHint.
  ///
  /// In vi, this message translates to:
  /// **'Cá nhân hóa calo & ưu tiên đồ sắp hết hạn'**
  String get homeWeeklyPlanSetupHint;

  /// No description provided for @homeWeeklyPlanMealsUnit.
  ///
  /// In vi, this message translates to:
  /// **'bữa'**
  String get homeWeeklyPlanMealsUnit;

  /// No description provided for @homeWeekDayShortMon.
  ///
  /// In vi, this message translates to:
  /// **'T2'**
  String get homeWeekDayShortMon;

  /// No description provided for @homeWeekDayShortTue.
  ///
  /// In vi, this message translates to:
  /// **'T3'**
  String get homeWeekDayShortTue;

  /// No description provided for @homeWeekDayShortWed.
  ///
  /// In vi, this message translates to:
  /// **'T4'**
  String get homeWeekDayShortWed;

  /// No description provided for @homeWeekDayShortThu.
  ///
  /// In vi, this message translates to:
  /// **'T5'**
  String get homeWeekDayShortThu;

  /// No description provided for @homeWeekDayShortFri.
  ///
  /// In vi, this message translates to:
  /// **'T6'**
  String get homeWeekDayShortFri;

  /// No description provided for @homeWeekDayShortSat.
  ///
  /// In vi, this message translates to:
  /// **'T7'**
  String get homeWeekDayShortSat;

  /// No description provided for @homeWeekDayShortSun.
  ///
  /// In vi, this message translates to:
  /// **'CN'**
  String get homeWeekDayShortSun;

  /// No description provided for @homeWeekDotSemantic.
  ///
  /// In vi, this message translates to:
  /// **'{day}, {todayPrefix}{status}'**
  String homeWeekDotSemantic(String day, String todayPrefix, String status);

  /// No description provided for @homeWeekDotTodayPrefix.
  ///
  /// In vi, this message translates to:
  /// **'hôm nay, '**
  String get homeWeekDotTodayPrefix;

  /// No description provided for @homeWeekDotCooked.
  ///
  /// In vi, this message translates to:
  /// **'đã nấu'**
  String get homeWeekDotCooked;

  /// No description provided for @homeWeekDotNotCooked.
  ///
  /// In vi, this message translates to:
  /// **'chưa nấu'**
  String get homeWeekDotNotCooked;

  /// No description provided for @homeRescueLogTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nhật ký giải cứu'**
  String get homeRescueLogTitle;

  /// No description provided for @homeDetailsCta.
  ///
  /// In vi, this message translates to:
  /// **'Chi tiết ›'**
  String get homeDetailsCta;

  /// No description provided for @homeMonthLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tháng {month}'**
  String homeMonthLabel(int month);

  /// No description provided for @homeReportUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Không thể tải báo cáo lúc này.'**
  String get homeReportUnavailable;

  /// No description provided for @homeReportEmptyHint.
  ///
  /// In vi, this message translates to:
  /// **'Dùng nguyên liệu sắp hạn để bắt đầu ghi nhận thành tích tháng này.'**
  String get homeReportEmptyHint;

  /// No description provided for @homeRescueSavedLabel.
  ///
  /// In vi, this message translates to:
  /// **'Đã cứu'**
  String get homeRescueSavedLabel;

  /// No description provided for @homeRescueOnTimeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Kịp hạn'**
  String get homeRescueOnTimeLabel;

  /// No description provided for @homeRescueItemsLabel.
  ///
  /// In vi, this message translates to:
  /// **'Món đã cứu'**
  String get homeRescueItemsLabel;

  /// No description provided for @homeRescueItemsValue.
  ///
  /// In vi, this message translates to:
  /// **'{count} món'**
  String homeRescueItemsValue(int count);

  /// No description provided for @persBackSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Quay lại'**
  String get persBackSemantics;

  /// No description provided for @persStepProgressSemantics.
  ///
  /// In vi, this message translates to:
  /// **'Bước {current} trên {total}'**
  String persStepProgressSemantics(int current, int total);

  /// No description provided for @persQuickSheetTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thực đơn tuần thông minh'**
  String get persQuickSheetTitle;

  /// No description provided for @persQuickSheetSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên nguyên liệu sắp hết hạn trong tủ lạnh kết hợp mục tiêu của bạn.'**
  String get persQuickSheetSubtitle;

  /// No description provided for @persQuickSheetOnePerson.
  ///
  /// In vi, this message translates to:
  /// **'1 người'**
  String get persQuickSheetOnePerson;

  /// No description provided for @persQuickSheetKcalPerDay.
  ///
  /// In vi, this message translates to:
  /// **'{kcal} kcal/ngày'**
  String persQuickSheetKcalPerDay(int kcal);

  /// No description provided for @persQuickSheetProtein.
  ///
  /// In vi, this message translates to:
  /// **'{protein}g đạm'**
  String persQuickSheetProtein(int protein);

  /// No description provided for @persQuickSheetDays.
  ///
  /// In vi, this message translates to:
  /// **'{days} ngày'**
  String persQuickSheetDays(int days);

  /// No description provided for @persQuickSheetGenerateCta.
  ///
  /// In vi, this message translates to:
  /// **'Tạo thực đơn ngay'**
  String get persQuickSheetGenerateCta;

  /// No description provided for @persRepeatVarietyHigh.
  ///
  /// In vi, this message translates to:
  /// **'Đổi món liên tục'**
  String get persRepeatVarietyHigh;

  /// No description provided for @persRepeatVarietyHighDesc.
  ///
  /// In vi, this message translates to:
  /// **'Không lặp quá 2 lần cả tuần. Đa dạng nhất.'**
  String get persRepeatVarietyHighDesc;

  /// No description provided for @persRepeatBalanced.
  ///
  /// In vi, this message translates to:
  /// **'Cân bằng tiện lợi'**
  String get persRepeatBalanced;

  /// No description provided for @persRepeatBalancedDesc.
  ///
  /// In vi, this message translates to:
  /// **'Vài bữa trưa nấu gọn 2 lần, bữa tối đổi món đa dạng.'**
  String get persRepeatBalancedDesc;

  /// No description provided for @persRepeatBatchHeavy.
  ///
  /// In vi, this message translates to:
  /// **'Nấu 1 mẻ nhiều bữa'**
  String get persRepeatBatchHeavy;

  /// No description provided for @persRepeatBatchHeavyTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nấu 1 mẻ ăn nhiều bữa'**
  String get persRepeatBatchHeavyTitle;

  /// No description provided for @persRepeatBatchHeavyDesc.
  ///
  /// In vi, this message translates to:
  /// **'Nấu 1 nồi lớn cho nhiều bữa trưa. Ít đứng bếp nhất.'**
  String get persRepeatBatchHeavyDesc;

  /// No description provided for @persBasicsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Thông tin cơ bản của bạn'**
  String get persBasicsTitle;

  /// No description provided for @persBasicsSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Giúp SweepFood gợi ý khẩu phần và dinh dưỡng sát với thể trạng của bạn.'**
  String get persBasicsSubtitle;

  /// No description provided for @persSexMale.
  ///
  /// In vi, this message translates to:
  /// **'Nam'**
  String get persSexMale;

  /// No description provided for @persSexFemale.
  ///
  /// In vi, this message translates to:
  /// **'Nữ'**
  String get persSexFemale;

  /// No description provided for @persAgeLabel.
  ///
  /// In vi, this message translates to:
  /// **'Tuổi'**
  String get persAgeLabel;

  /// No description provided for @persAgeUnit.
  ///
  /// In vi, this message translates to:
  /// **'tuổi'**
  String get persAgeUnit;

  /// No description provided for @persHeightWeightTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chiều cao & Cân nặng'**
  String get persHeightWeightTitle;

  /// No description provided for @persHeightWeightSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Cuộn chọn chiều cao và kéo thước cân nặng.'**
  String get persHeightWeightSubtitle;

  /// No description provided for @persHeightLabel.
  ///
  /// In vi, this message translates to:
  /// **'Chiều cao'**
  String get persHeightLabel;

  /// No description provided for @persWeightLabel.
  ///
  /// In vi, this message translates to:
  /// **'Cân nặng'**
  String get persWeightLabel;

  /// No description provided for @persDietHealthTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có theo chế độ ăn hay kiêng khem gì không?'**
  String get persDietHealthTitle;

  /// No description provided for @persDietHealthSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Mặc định gợi ý mọi món ngon. Chọn nếu bạn cần lọc riêng.'**
  String get persDietHealthSubtitle;

  /// No description provided for @persDietBalancedTitle.
  ///
  /// In vi, this message translates to:
  /// **'Ăn uống cân bằng'**
  String get persDietBalancedTitle;

  /// No description provided for @persDietBalancedSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Không kiêng đặc biệt — mọi nguyên liệu trong kho'**
  String get persDietBalancedSubtitle;

  /// No description provided for @persDietPrioritySection.
  ///
  /// In vi, this message translates to:
  /// **'Chế độ ưu tiên'**
  String get persDietPrioritySection;

  /// No description provided for @persHealthNotesSection.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ý sức khỏe (chọn nhiều)'**
  String get persHealthNotesSection;

  /// No description provided for @persTargetProteinUnit.
  ///
  /// In vi, this message translates to:
  /// **'g đạm / ngày'**
  String get persTargetProteinUnit;

  /// No description provided for @persTargetKcalUnit.
  ///
  /// In vi, this message translates to:
  /// **'kcal / ngày'**
  String get persTargetKcalUnit;

  /// No description provided for @persTargetEditProteinTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh mục tiêu đạm (g)'**
  String get persTargetEditProteinTitle;

  /// No description provided for @persTargetEditKcalTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chỉnh mục tiêu calo (kcal)'**
  String get persTargetEditKcalTitle;

  /// No description provided for @persTargetCustomHint.
  ///
  /// In vi, this message translates to:
  /// **'Đang dùng chỉ số bạn tự nhập (chạm số để sửa)'**
  String get persTargetCustomHint;

  /// No description provided for @persTargetAutoHint.
  ///
  /// In vi, this message translates to:
  /// **'Tính tự động theo công thức · chạm vào số để chỉnh tay'**
  String get persTargetAutoHint;

  /// No description provided for @persTargetResetCta.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại'**
  String get persTargetResetCta;

  /// No description provided for @persTargetValidRange.
  ///
  /// In vi, this message translates to:
  /// **'Giá trị hợp lệ từ {min} đến {max}'**
  String persTargetValidRange(int min, int max);

  /// No description provided for @persTargetApplyCta.
  ///
  /// In vi, this message translates to:
  /// **'Áp dụng'**
  String get persTargetApplyCta;

  /// No description provided for @persFormulaTitle.
  ///
  /// In vi, this message translates to:
  /// **'Công thức tính minh bạch'**
  String get persFormulaTitle;

  /// No description provided for @persFormulaCustomNote.
  ///
  /// In vi, this message translates to:
  /// **'Bạn đang dùng chỉ số tự nhập. Chọn \"Đặt lại\" ở thẻ trên nếu muốn tính lại theo Mifflin-St Jeor.'**
  String get persFormulaCustomNote;

  /// No description provided for @persFormulaBmrLabel.
  ///
  /// In vi, this message translates to:
  /// **'Chuyển hóa cơ bản (Mifflin-St Jeor)'**
  String get persFormulaBmrLabel;

  /// No description provided for @persFormulaGoalDeltaLabel.
  ///
  /// In vi, this message translates to:
  /// **'{sign} điều chỉnh theo mục tiêu'**
  String persFormulaGoalDeltaLabel(String sign);

  /// No description provided for @persFormulaMinProteinLabel.
  ///
  /// In vi, this message translates to:
  /// **'Đạm tối thiểu ({factor}g × {weight} kg)'**
  String persFormulaMinProteinLabel(String factor, int weight);

  /// No description provided for @persMilestoneBefore.
  ///
  /// In vi, this message translates to:
  /// **'{count} lần mỗi tuần phải nghĩ hôm nay ăn gì.'**
  String persMilestoneBefore(int count);

  /// No description provided for @persMilestoneAfter.
  ///
  /// In vi, this message translates to:
  /// **'Giờ chỉ còn 1 kế hoạch gọn gàng — ưu tiên dùng hết đồ sắp hết hạn trong tủ của bạn.'**
  String get persMilestoneAfter;

  /// No description provided for @persActivityTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mức độ vận động của bạn?'**
  String get persActivityTitle;

  /// No description provided for @persActivitySubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tính cả tập thể dục và cường độ đi lại trong công việc hàng ngày.'**
  String get persActivitySubtitle;

  /// No description provided for @persActivitySedentary.
  ///
  /// In vi, this message translates to:
  /// **'Ít vận động'**
  String get persActivitySedentary;

  /// No description provided for @persActivitySedentaryDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ngồi văn phòng là chính, ít tập thể dục'**
  String get persActivitySedentaryDesc;

  /// No description provided for @persActivityLight.
  ///
  /// In vi, this message translates to:
  /// **'Vận động nhẹ'**
  String get persActivityLight;

  /// No description provided for @persActivityLightDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tập nhẹ 1–2 buổi/tuần hoặc hay đi bộ'**
  String get persActivityLightDesc;

  /// No description provided for @persActivityModerate.
  ///
  /// In vi, this message translates to:
  /// **'Vận động vừa'**
  String get persActivityModerate;

  /// No description provided for @persActivityModerateDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tập thể thao 3–4 buổi/tuần'**
  String get persActivityModerateDesc;

  /// No description provided for @persActivityVery.
  ///
  /// In vi, this message translates to:
  /// **'Rất năng động'**
  String get persActivityVery;

  /// No description provided for @persActivityVeryDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tập nặng 5–6 buổi/tuần'**
  String get persActivityVeryDesc;

  /// No description provided for @persActivityAthlete.
  ///
  /// In vi, this message translates to:
  /// **'Cường độ cao'**
  String get persActivityAthlete;

  /// No description provided for @persActivityAthleteDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tập mỗi ngày hoặc công việc lao động thể lực'**
  String get persActivityAthleteDesc;

  /// No description provided for @persTargetsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Mục tiêu mỗi ngày của bạn'**
  String get persTargetsTitle;

  /// No description provided for @persTargetsSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Thực đơn tuần sẽ cố gắng bám sát hai con số này mỗi ngày.'**
  String get persTargetsSubtitle;

  /// No description provided for @persTargetsActivityMultiplier.
  ///
  /// In vi, this message translates to:
  /// **'× {factor} mức độ vận động'**
  String persTargetsActivityMultiplier(String factor);

  /// No description provided for @persStyleTitle.
  ///
  /// In vi, this message translates to:
  /// **'Gu ăn uống trong tuần của bạn?'**
  String get persStyleTitle;

  /// No description provided for @persStyleSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tối đa 3 phong cách và thêm nguyên liệu bạn thích hoặc muốn tránh.'**
  String get persStyleSubtitle;

  /// No description provided for @persStyleHomeRice.
  ///
  /// In vi, this message translates to:
  /// **'Cơm nhà quen thuộc'**
  String get persStyleHomeRice;

  /// No description provided for @persStyleHomeRiceDesc.
  ///
  /// In vi, this message translates to:
  /// **'Món mặn, canh, rau'**
  String get persStyleHomeRiceDesc;

  /// No description provided for @persStyleQuickEasy.
  ///
  /// In vi, this message translates to:
  /// **'Nhanh gọn'**
  String get persStyleQuickEasy;

  /// No description provided for @persStyleQuickEasyDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ít công đoạn'**
  String get persStyleQuickEasyDesc;

  /// No description provided for @persStyleBatch.
  ///
  /// In vi, this message translates to:
  /// **'Nấu 1 lần nhiều bữa'**
  String get persStyleBatch;

  /// No description provided for @persStyleBatchDesc.
  ///
  /// In vi, this message translates to:
  /// **'Tiết kiệm thời gian đứng bếp'**
  String get persStyleBatchDesc;

  /// No description provided for @persStyleSpicy.
  ///
  /// In vi, this message translates to:
  /// **'Đậm đà / Cay nồng'**
  String get persStyleSpicy;

  /// No description provided for @persStyleSpicyDesc.
  ///
  /// In vi, this message translates to:
  /// **'Kho tiêu, sả ớt'**
  String get persStyleSpicyDesc;

  /// No description provided for @persStyleLightVeggie.
  ///
  /// In vi, this message translates to:
  /// **'Thanh đạm nhiều rau'**
  String get persStyleLightVeggie;

  /// No description provided for @persStyleLightVeggieDesc.
  ///
  /// In vi, this message translates to:
  /// **'Luộc, hấp, canh'**
  String get persStyleLightVeggieDesc;

  /// No description provided for @persStyleEatClean.
  ///
  /// In vi, this message translates to:
  /// **'Eat Clean'**
  String get persStyleEatClean;

  /// No description provided for @persStyleEatCleanDesc.
  ///
  /// In vi, this message translates to:
  /// **'Ít dầu mỡ'**
  String get persStyleEatCleanDesc;

  /// No description provided for @persStyleNoodleSoup.
  ///
  /// In vi, this message translates to:
  /// **'Món nước đổi gió'**
  String get persStyleNoodleSoup;

  /// No description provided for @persStyleNoodleSoupDesc.
  ///
  /// In vi, this message translates to:
  /// **'Bún, phở, miến'**
  String get persStyleNoodleSoupDesc;

  /// No description provided for @persStyleBudget.
  ///
  /// In vi, this message translates to:
  /// **'Tiết kiệm bình dân'**
  String get persStyleBudget;

  /// No description provided for @persStyleBudgetDesc.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu dễ mua'**
  String get persStyleBudgetDesc;

  /// No description provided for @persAvoidIngredientsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu muốn tránh'**
  String get persAvoidIngredientsTitle;

  /// No description provided for @persAvoidIngredientsSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Sẽ không đưa vào thực đơn tuần của bạn.'**
  String get persAvoidIngredientsSubtitle;

  /// No description provided for @persAvoidIngredientsHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm nguyên liệu'**
  String get persAvoidIngredientsHint;

  /// No description provided for @persLovedIngredientsTitle.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu yêu thích'**
  String get persLovedIngredientsTitle;

  /// No description provided for @persLovedIngredientsSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên xuất hiện thường xuyên hơn khi phù hợp.'**
  String get persLovedIngredientsSubtitle;

  /// No description provided for @persLovedIngredientsHint.
  ///
  /// In vi, this message translates to:
  /// **'Tìm nguyên liệu'**
  String get persLovedIngredientsHint;

  /// No description provided for @persTasteNotAllergyNote.
  ///
  /// In vi, this message translates to:
  /// **'Mục này chỉ điều chỉnh sở thích — không thay thế cài đặt Dị ứng an toàn.'**
  String get persTasteNotAllergyNote;

  /// No description provided for @persScheduleTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lên kế hoạch cho bữa nào và ngày nào?'**
  String get persScheduleTitle;

  /// No description provided for @persScheduleSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Tắt những bữa bạn tự ăn ngoài để thực đơn gọn và sát thực tế.'**
  String get persScheduleSubtitle;

  /// No description provided for @persSlotBreakfast.
  ///
  /// In vi, this message translates to:
  /// **'Bữa sáng'**
  String get persSlotBreakfast;

  /// No description provided for @persSlotLunch.
  ///
  /// In vi, this message translates to:
  /// **'Bữa trưa'**
  String get persSlotLunch;

  /// No description provided for @persSlotDinner.
  ///
  /// In vi, this message translates to:
  /// **'Bữa tối'**
  String get persSlotDinner;

  /// No description provided for @persBreakfastSkip.
  ///
  /// In vi, this message translates to:
  /// **'Mình không ăn sáng'**
  String get persBreakfastSkip;

  /// No description provided for @persBreakfastSelfManaged.
  ///
  /// In vi, this message translates to:
  /// **'Mình tự lo bữa sáng'**
  String get persBreakfastSelfManaged;

  /// No description provided for @persSnackMorning.
  ///
  /// In vi, this message translates to:
  /// **'Bữa phụ sáng'**
  String get persSnackMorning;

  /// No description provided for @persSnackAfternoon.
  ///
  /// In vi, this message translates to:
  /// **'Bữa phụ chiều'**
  String get persSnackAfternoon;

  /// No description provided for @persPlannedDaysSection.
  ///
  /// In vi, this message translates to:
  /// **'Các ngày lên thực đơn'**
  String get persPlannedDaysSection;

  /// No description provided for @persStartDateSection.
  ///
  /// In vi, this message translates to:
  /// **'Ngày bắt đầu'**
  String get persStartDateSection;

  /// No description provided for @persWeekdayMon.
  ///
  /// In vi, this message translates to:
  /// **'Thứ 2'**
  String get persWeekdayMon;

  /// No description provided for @persWeekdayTue.
  ///
  /// In vi, this message translates to:
  /// **'Thứ 3'**
  String get persWeekdayTue;

  /// No description provided for @persWeekdayWed.
  ///
  /// In vi, this message translates to:
  /// **'Thứ 4'**
  String get persWeekdayWed;

  /// No description provided for @persWeekdayThu.
  ///
  /// In vi, this message translates to:
  /// **'Thứ 5'**
  String get persWeekdayThu;

  /// No description provided for @persWeekdayFri.
  ///
  /// In vi, this message translates to:
  /// **'Thứ 6'**
  String get persWeekdayFri;

  /// No description provided for @persWeekdaySat.
  ///
  /// In vi, this message translates to:
  /// **'Thứ 7'**
  String get persWeekdaySat;

  /// No description provided for @persWeekdaySun.
  ///
  /// In vi, this message translates to:
  /// **'Chủ nhật'**
  String get persWeekdaySun;

  /// No description provided for @persToday.
  ///
  /// In vi, this message translates to:
  /// **'Hôm nay'**
  String get persToday;

  /// No description provided for @persTomorrow.
  ///
  /// In vi, this message translates to:
  /// **'Ngày mai'**
  String get persTomorrow;

  /// No description provided for @persRepeatTitle.
  ///
  /// In vi, this message translates to:
  /// **'Bạn thoải mái ăn lặp món tới mức nào?'**
  String get persRepeatTitle;

  /// No description provided for @persRepeatSubtitle.
  ///
  /// In vi, this message translates to:
  /// **'Nấu một lần ăn 2–3 bữa giúp tiết kiệm thời gian bếp núc, nhưng có người lại thích đổi món liên tục.'**
  String get persRepeatSubtitle;

  /// No description provided for @scoreCoreCoverage.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm cốt lõi theo khối lượng'**
  String get scoreCoreCoverage;

  /// No description provided for @scoreSecondaryCoverage.
  ///
  /// In vi, this message translates to:
  /// **'Nhóm phụ theo khối lượng'**
  String get scoreSecondaryCoverage;

  /// No description provided for @persIngredientScallion.
  ///
  /// In vi, this message translates to:
  /// **'Hành lá'**
  String get persIngredientScallion;

  /// No description provided for @persIngredientCilantro.
  ///
  /// In vi, this message translates to:
  /// **'Rau mùi'**
  String get persIngredientCilantro;

  /// No description provided for @persIngredientMushroom.
  ///
  /// In vi, this message translates to:
  /// **'Nấm'**
  String get persIngredientMushroom;

  /// No description provided for @persIngredientTofu.
  ///
  /// In vi, this message translates to:
  /// **'Đậu phụ'**
  String get persIngredientTofu;

  /// No description provided for @persIngredientChili.
  ///
  /// In vi, this message translates to:
  /// **'Ớt cay'**
  String get persIngredientChili;

  /// No description provided for @persIngredientBitterMelon.
  ///
  /// In vi, this message translates to:
  /// **'Khổ qua'**
  String get persIngredientBitterMelon;

  /// No description provided for @persIngredientChicken.
  ///
  /// In vi, this message translates to:
  /// **'Thịt gà'**
  String get persIngredientChicken;

  /// No description provided for @persIngredientBeef.
  ///
  /// In vi, this message translates to:
  /// **'Thịt bò'**
  String get persIngredientBeef;

  /// No description provided for @persIngredientPork.
  ///
  /// In vi, this message translates to:
  /// **'Thịt heo'**
  String get persIngredientPork;

  /// No description provided for @persIngredientShrimp.
  ///
  /// In vi, this message translates to:
  /// **'Tôm'**
  String get persIngredientShrimp;

  /// No description provided for @persIngredientEgg.
  ///
  /// In vi, this message translates to:
  /// **'Trứng'**
  String get persIngredientEgg;

  /// No description provided for @persIngredientSweetPotato.
  ///
  /// In vi, this message translates to:
  /// **'Khoai lang'**
  String get persIngredientSweetPotato;

  /// No description provided for @nutritionDisclaimerCompact.
  ///
  /// In vi, this message translates to:
  /// **'Gợi ý không thay thế tư vấn y khoa.'**
  String get nutritionDisclaimerCompact;

  /// No description provided for @freshcheckImagesUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Bộ câu hỏi này chưa có ảnh minh họa. Bạn vẫn có thể trả lời theo mô tả.'**
  String get freshcheckImagesUnavailable;

  /// No description provided for @onbFoodProfileTitle.
  ///
  /// In vi, this message translates to:
  /// **'Món ăn hợp với bạn'**
  String get onbFoodProfileTitle;

  /// No description provided for @onbFoodProfileBody.
  ///
  /// In vi, this message translates to:
  /// **'Cho SweepFood biết thói quen ăn uống để gợi ý món phù hợp hơn.'**
  String get onbFoodProfileBody;

  /// No description provided for @onbFoodProfileEditHint.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể chỉnh sửa sau trong Cài đặt.'**
  String get onbFoodProfileEditHint;

  /// No description provided for @persKeepOneMeal.
  ///
  /// In vi, this message translates to:
  /// **'Cần giữ ít nhất 1 bữa chính.'**
  String get persKeepOneMeal;

  /// No description provided for @persKeepOneDay.
  ///
  /// In vi, this message translates to:
  /// **'Cần giữ ít nhất 1 ngày.'**
  String get persKeepOneDay;

  /// No description provided for @persMonShort.
  ///
  /// In vi, this message translates to:
  /// **'T2'**
  String get persMonShort;

  /// No description provided for @persTueShort.
  ///
  /// In vi, this message translates to:
  /// **'T3'**
  String get persTueShort;

  /// No description provided for @persWedShort.
  ///
  /// In vi, this message translates to:
  /// **'T4'**
  String get persWedShort;

  /// No description provided for @persThuShort.
  ///
  /// In vi, this message translates to:
  /// **'T5'**
  String get persThuShort;

  /// No description provided for @persFriShort.
  ///
  /// In vi, this message translates to:
  /// **'T6'**
  String get persFriShort;

  /// No description provided for @persSatShort.
  ///
  /// In vi, this message translates to:
  /// **'T7'**
  String get persSatShort;

  /// No description provided for @persSunShort.
  ///
  /// In vi, this message translates to:
  /// **'CN'**
  String get persSunShort;

  /// No description provided for @persIngredientSearchUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Chưa tải được gợi ý. Bạn có thể nhập tên rồi nhấn +.'**
  String get persIngredientSearchUnavailable;

  /// No description provided for @persProfileCompleteTitle.
  ///
  /// In vi, this message translates to:
  /// **'Hồ sơ ăn uống đã sẵn sàng'**
  String get persProfileCompleteTitle;

  /// No description provided for @persProfileCompleteBody.
  ///
  /// In vi, this message translates to:
  /// **'Đã lưu lựa chọn của bạn. SweepFood sẽ dùng hồ sơ này để gợi ý món ăn phù hợp hơn.'**
  String get persProfileCompleteBody;

  /// No description provided for @allergyNoticeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Lưu ý dị ứng'**
  String get allergyNoticeTitle;

  /// No description provided for @allergyCheckRequiredTitle.
  ///
  /// In vi, this message translates to:
  /// **'Cần kiểm tra dị ứng'**
  String get allergyCheckRequiredTitle;

  /// No description provided for @allergyBannerSummary.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra nhãn và thành phần.'**
  String get allergyBannerSummary;

  /// No description provided for @allergyNoticeDetails.
  ///
  /// In vi, this message translates to:
  /// **'Xem chi tiết'**
  String get allergyNoticeDetails;

  /// No description provided for @cookAllReviewTitle.
  ///
  /// In vi, this message translates to:
  /// **'Dùng hết các lô nguyên liệu này?'**
  String get cookAllReviewTitle;

  /// No description provided for @cookAllReviewBody.
  ///
  /// In vi, this message translates to:
  /// **'Toàn bộ lượng còn lại dưới đây sẽ được trừ khỏi kho, kể cả phần nhiều hơn công thức cần. Chỉ xác nhận nếu bạn đã thực sự dùng hết.'**
  String get cookAllReviewBody;

  /// No description provided for @cookReviewAgain.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xác nhận được việc cập nhật kho. Đóng bảng này, kiểm tra kho và lịch sử nấu trước khi thử lại.'**
  String get cookReviewAgain;

  /// No description provided for @mealChooseDestination.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ngày và bữa ăn'**
  String get mealChooseDestination;

  /// No description provided for @mealDestinationHint.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có thể thêm món hoặc thay một món chưa nấu.'**
  String get mealDestinationHint;

  /// No description provided for @mealUsePlannedDish.
  ///
  /// In vi, this message translates to:
  /// **'Dùng món đã có trong thực đơn'**
  String get mealUsePlannedDish;

  /// No description provided for @mealAddDish.
  ///
  /// In vi, this message translates to:
  /// **'Thêm món vào bữa này'**
  String get mealAddDish;

  /// No description provided for @mealReplaceDish.
  ///
  /// In vi, this message translates to:
  /// **'Thay món'**
  String get mealReplaceDish;

  /// No description provided for @mealCompletedPreserved.
  ///
  /// In vi, this message translates to:
  /// **'Món đã nấu được giữ lại trong lịch sử.'**
  String get mealCompletedPreserved;

  /// No description provided for @mealAddToPlan.
  ///
  /// In vi, this message translates to:
  /// **'Thêm vào thực đơn'**
  String get mealAddToPlan;

  /// No description provided for @mealSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã cập nhật thực đơn'**
  String get mealSaved;

  /// No description provided for @mealStatusPlanned.
  ///
  /// In vi, this message translates to:
  /// **'Chưa nấu'**
  String get mealStatusPlanned;

  /// No description provided for @mealItemUnavailable.
  ///
  /// In vi, this message translates to:
  /// **'Món trong thực đơn đã thay đổi hoặc không còn khả dụng. Hãy mở lại thực đơn.'**
  String get mealItemUnavailable;

  /// No description provided for @mealStatusCompleted.
  ///
  /// In vi, this message translates to:
  /// **'Đã nấu'**
  String get mealStatusCompleted;

  /// No description provided for @mealStatusSkipped.
  ///
  /// In vi, this message translates to:
  /// **'Đã bỏ qua'**
  String get mealStatusSkipped;

  /// No description provided for @mealRemove.
  ///
  /// In vi, this message translates to:
  /// **'Xóa khỏi thực đơn'**
  String get mealRemove;

  /// No description provided for @mealRemoveConfirm.
  ///
  /// In vi, this message translates to:
  /// **'Xóa “{dish}” khỏi bữa này?'**
  String mealRemoveConfirm(Object dish);

  /// No description provided for @mealRemoved.
  ///
  /// In vi, this message translates to:
  /// **'Đã xóa «{dish}» khỏi bữa này.'**
  String mealRemoved(Object dish);

  /// No description provided for @mealRemoveFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xóa được món. Vui lòng thử lại.'**
  String get mealRemoveFailed;

  /// No description provided for @mealSkip.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ qua món này'**
  String get mealSkip;

  /// No description provided for @mealRestore.
  ///
  /// In vi, this message translates to:
  /// **'Lên lịch lại'**
  String get mealRestore;

  /// No description provided for @mealMove.
  ///
  /// In vi, this message translates to:
  /// **'Đổi ngày / bữa'**
  String get mealMove;

  /// No description provided for @mealNutritionBasis.
  ///
  /// In vi, this message translates to:
  /// **'Dinh dưỡng cho 1 người; nguyên liệu theo số khẩu phần nấu.'**
  String get mealNutritionBasis;

  /// No description provided for @mealAlreadyPlanned.
  ///
  /// In vi, this message translates to:
  /// **'Các bữa đã có trong thực đơn. Bạn có thể thêm hoặc đổi từng món tại màn Thực đơn.'**
  String get mealAlreadyPlanned;

  /// No description provided for @correctionTitle.
  ///
  /// In vi, this message translates to:
  /// **'Sửa lượng đã dùng'**
  String get correctionTitle;

  /// No description provided for @correctionHint.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tổng lượng thực tế đã dùng từ lô này. Kho và thống kê sẽ được điều chỉnh; lịch sử gốc được giữ lại.'**
  String get correctionHint;

  /// No description provided for @correctionCurrent.
  ///
  /// In vi, this message translates to:
  /// **'Lượng đã ghi nhận'**
  String get correctionCurrent;

  /// No description provided for @correctionStock.
  ///
  /// In vi, this message translates to:
  /// **'Lượng hiện còn trong kho'**
  String get correctionStock;

  /// No description provided for @correctionActual.
  ///
  /// In vi, this message translates to:
  /// **'Lượng thực tế đã dùng'**
  String get correctionActual;

  /// No description provided for @correctionInvalid.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số không âm, khác lượng hiện tại và không vượt lượng có thể dùng.'**
  String get correctionInvalid;

  /// No description provided for @correctionFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xác nhận được thay đổi. Thử lại cùng số lượng hoặc đóng và kiểm tra lịch sử trước khi sửa lại.'**
  String get correctionFailed;

  /// No description provided for @correctionSaved.
  ///
  /// In vi, this message translates to:
  /// **'Đã điều chỉnh lượng đã dùng'**
  String get correctionSaved;

  /// No description provided for @correctionLoadFailed.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được thông tin để sửa lượng đã dùng.'**
  String get correctionLoadFailed;

  /// No description provided for @correctionOriginalHint.
  ///
  /// In vi, this message translates to:
  /// **'Đây là lượng ghi nhận ban đầu. Chọn biểu tượng sửa để xem hoặc thay lượng thực tế hiện tại.'**
  String get correctionOriginalHint;

  /// No description provided for @shoppingScopeTitle.
  ///
  /// In vi, this message translates to:
  /// **'Chọn bữa cần mua sắm'**
  String get shoppingScopeTitle;

  /// No description provided for @shoppingScopeAll.
  ///
  /// In vi, this message translates to:
  /// **'Chọn cả tuần'**
  String get shoppingScopeAll;

  /// No description provided for @shoppingScopeHint.
  ///
  /// In vi, this message translates to:
  /// **'Chọn từng ngày hoặc bữa, rồi xem trước nguyên liệu cần mua.'**
  String get shoppingScopeHint;

  /// No description provided for @shoppingScopePreserve.
  ///
  /// In vi, this message translates to:
  /// **'Các mục tự tạo sẽ được cập nhật. Món thêm tay, đã chọn và đã mua vẫn được giữ lại.'**
  String get shoppingScopePreserve;

  /// No description provided for @shoppingPreviewButton.
  ///
  /// In vi, this message translates to:
  /// **'Xem trước'**
  String get shoppingPreviewButton;

  /// No description provided for @shoppingConfirmButton.
  ///
  /// In vi, this message translates to:
  /// **'Cập nhật danh sách'**
  String get shoppingConfirmButton;

  /// No description provided for @shoppingPreviewEmpty.
  ///
  /// In vi, this message translates to:
  /// **'Không có nguyên liệu cần mua cho các bữa đã chọn.'**
  String get shoppingPreviewEmpty;

  /// No description provided for @shoppingPreviewRequired.
  ///
  /// In vi, this message translates to:
  /// **'Cần'**
  String get shoppingPreviewRequired;

  /// No description provided for @shoppingPreviewStock.
  ///
  /// In vi, this message translates to:
  /// **'Từ kho cho bữa đã chọn'**
  String get shoppingPreviewStock;

  /// No description provided for @shoppingPreviewCart.
  ///
  /// In vi, this message translates to:
  /// **'Đã có trong giỏ'**
  String get shoppingPreviewCart;

  /// No description provided for @shoppingPreviewMissing.
  ///
  /// In vi, this message translates to:
  /// **'Cần mua thêm'**
  String get shoppingPreviewMissing;

  /// No description provided for @shoppingSelectMeal.
  ///
  /// In vi, this message translates to:
  /// **'Chọn ít nhất một bữa để tiếp tục.'**
  String get shoppingSelectMeal;

  /// No description provided for @ledgerCorrectionReason.
  ///
  /// In vi, this message translates to:
  /// **'Sửa lượng đã dùng khi nấu'**
  String get ledgerCorrectionReason;

  /// No description provided for @ledgerCookReason.
  ///
  /// In vi, this message translates to:
  /// **'Hoàn tất nấu ăn'**
  String get ledgerCookReason;

  /// No description provided for @ledgerShoppingReason.
  ///
  /// In vi, this message translates to:
  /// **'Nhập từ danh sách mua sắm'**
  String get ledgerShoppingReason;

  /// No description provided for @dishNoDeduction.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi nhận món nấu, không trừ nguyên liệu.'**
  String get dishNoDeduction;

  /// No description provided for @usageFull.
  ///
  /// In vi, this message translates to:
  /// **'Dùng đủ lượng đề xuất'**
  String get usageFull;

  /// No description provided for @usageEdit.
  ///
  /// In vi, this message translates to:
  /// **'Nhập lượng đã dùng'**
  String get usageEdit;

  /// No description provided for @usageRange.
  ///
  /// In vi, this message translates to:
  /// **'Nhập từ 0 đến lượng đề xuất'**
  String get usageRange;

  /// No description provided for @itemNameMissing.
  ///
  /// In vi, this message translates to:
  /// **'Nhập tên món cần mua'**
  String get itemNameMissing;

  /// No description provided for @itemAmountMissing.
  ///
  /// In vi, this message translates to:
  /// **'Nhập số lớn hơn 0'**
  String get itemAmountMissing;

  /// No description provided for @itemSaveFailed.
  ///
  /// In vi, this message translates to:
  /// **'Chưa lưu được. Vui lòng thử lại.'**
  String get itemSaveFailed;

  /// No description provided for @pantryKinds.
  ///
  /// In vi, this message translates to:
  /// **'loại'**
  String get pantryKinds;

  /// No description provided for @pantryLots.
  ///
  /// In vi, this message translates to:
  /// **'lô'**
  String get pantryLots;

  /// No description provided for @weeklySavedMass.
  ///
  /// In vi, this message translates to:
  /// **'Khối lượng theo tuần'**
  String get weeklySavedMass;

  /// No description provided for @savedFoods.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu đã tận dụng'**
  String get savedFoods;

  /// No description provided for @mealPortions.
  ///
  /// In vi, this message translates to:
  /// **'phần'**
  String get mealPortions;

  /// No description provided for @filterClear.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ lọc'**
  String get filterClear;

  /// No description provided for @pastExpiry.
  ///
  /// In vi, this message translates to:
  /// **'Quá hạn · kiểm tra lại'**
  String get pastExpiry;

  /// No description provided for @selectIngredientHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm biểu tượng để chọn'**
  String get selectIngredientHint;

  /// No description provided for @rescueAction.
  ///
  /// In vi, this message translates to:
  /// **'Tìm món dùng đồ cận hạn'**
  String get rescueAction;

  /// No description provided for @homeKitchenSoon.
  ///
  /// In vi, this message translates to:
  /// **'Dùng sớm'**
  String get homeKitchenSoon;

  /// No description provided for @homeCheckExpired.
  ///
  /// In vi, this message translates to:
  /// **'Xem các lô quá hạn hoặc không nên dùng'**
  String get homeCheckExpired;

  /// No description provided for @overdueBatchReminderTitle.
  ///
  /// In vi, this message translates to:
  /// **'Có {count} lô thực phẩm đã quá hạn'**
  String overdueBatchReminderTitle(int count);

  /// No description provided for @overdueBatchReminderBody.
  ///
  /// In vi, this message translates to:
  /// **'Bạn có muốn xem để bỏ các lô này không? Chỉ lô bạn xác nhận bỏ mới được lấy ra khỏi kho.'**
  String get overdueBatchReminderBody;

  /// No description provided for @reviewOverdueBatches.
  ///
  /// In vi, this message translates to:
  /// **'Xem lô quá hạn'**
  String get reviewOverdueBatches;

  /// No description provided for @stockRescue.
  ///
  /// In vi, this message translates to:
  /// **'Ưu tiên dùng'**
  String get stockRescue;

  /// No description provided for @stockShortage.
  ///
  /// In vi, this message translates to:
  /// **'Còn thiếu'**
  String get stockShortage;

  /// No description provided for @stockReady.
  ///
  /// In vi, this message translates to:
  /// **'Đã có'**
  String get stockReady;

  /// No description provided for @weekHighlights.
  ///
  /// In vi, this message translates to:
  /// **'Tuần này trong bếp'**
  String get weekHighlights;

  /// No description provided for @monthHighlights.
  ///
  /// In vi, this message translates to:
  /// **'Tháng này trong bếp'**
  String get monthHighlights;

  /// No description provided for @noSavedWeight.
  ///
  /// In vi, this message translates to:
  /// **'Đã ghi nhận các món bạn nấu. Chưa có khối lượng thực phẩm cận hạn được tận dụng trong kỳ này.'**
  String get noSavedWeight;

  /// No description provided for @mostSavedIngredient.
  ///
  /// In vi, this message translates to:
  /// **'Tận dụng nhiều nhất'**
  String get mostSavedIngredient;

  /// No description provided for @restartTimer.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại đồng hồ'**
  String get restartTimer;

  /// No description provided for @cookedCount.
  ///
  /// In vi, this message translates to:
  /// **'Số món đã nấu'**
  String get cookedCount;

  /// No description provided for @pantrySelectItem.
  ///
  /// In vi, this message translates to:
  /// **'Chọn'**
  String get pantrySelectItem;

  /// No description provided for @pantryDeselectItem.
  ///
  /// In vi, this message translates to:
  /// **'Bỏ chọn'**
  String get pantryDeselectItem;

  /// No description provided for @readyStockUnknown.
  ///
  /// In vi, this message translates to:
  /// **'Chưa xác nhận đủ nguyên liệu'**
  String get readyStockUnknown;

  /// No description provided for @pantryExpiredCount.
  ///
  /// In vi, this message translates to:
  /// **'Quá hạn'**
  String get pantryExpiredCount;

  /// No description provided for @noUrgentStock.
  ///
  /// In vi, this message translates to:
  /// **'Không có lô cần dùng sớm'**
  String get noUrgentStock;

  /// No description provided for @planTodayLabel.
  ///
  /// In vi, this message translates to:
  /// **'Thực đơn hôm nay'**
  String get planTodayLabel;

  /// No description provided for @timerChoose.
  ///
  /// In vi, this message translates to:
  /// **'Chọn thời gian hẹn'**
  String get timerChoose;

  /// No description provided for @homeBrowse.
  ///
  /// In vi, this message translates to:
  /// **'Khám phá thêm'**
  String get homeBrowse;

  /// No description provided for @homeRecipe.
  ///
  /// In vi, this message translates to:
  /// **'Xem công thức'**
  String get homeRecipe;

  /// No description provided for @homeSoon.
  ///
  /// In vi, this message translates to:
  /// **'cận hạn'**
  String get homeSoon;

  /// No description provided for @homePicks.
  ///
  /// In vi, this message translates to:
  /// **'gợi ý'**
  String get homePicks;

  /// No description provided for @homeInStock.
  ///
  /// In vi, this message translates to:
  /// **'trong kho'**
  String get homeInStock;

  /// No description provided for @profileDaily.
  ///
  /// In vi, this message translates to:
  /// **'Mục tiêu mỗi ngày'**
  String get profileDaily;

  /// No description provided for @profileEnergy.
  ///
  /// In vi, this message translates to:
  /// **'Năng lượng'**
  String get profileEnergy;

  /// No description provided for @profileProtein.
  ///
  /// In vi, this message translates to:
  /// **'Chất đạm'**
  String get profileProtein;

  /// No description provided for @profileBasis.
  ///
  /// In vi, this message translates to:
  /// **'Mục tiêu cho 1 người, dù bạn nấu bao nhiêu phần.'**
  String get profileBasis;

  /// No description provided for @profileHealth.
  ///
  /// In vi, this message translates to:
  /// **'Sức khỏe và dị ứng'**
  String get profileHealth;

  /// No description provided for @profileTaste.
  ///
  /// In vi, this message translates to:
  /// **'Khẩu vị của bạn'**
  String get profileTaste;

  /// No description provided for @profileStyle.
  ///
  /// In vi, this message translates to:
  /// **'Phong cách nấu ăn'**
  String get profileStyle;

  /// No description provided for @profileLoved.
  ///
  /// In vi, this message translates to:
  /// **'Nguyên liệu yêu thích'**
  String get profileLoved;

  /// No description provided for @profileHabits.
  ///
  /// In vi, this message translates to:
  /// **'Thói quen ăn uống'**
  String get profileHabits;

  /// No description provided for @profileSchedule.
  ///
  /// In vi, this message translates to:
  /// **'Lịch ăn trong tuần'**
  String get profileSchedule;

  /// No description provided for @profileRepeat.
  ///
  /// In vi, this message translates to:
  /// **'Tần suất lặp món'**
  String get profileRepeat;

  /// No description provided for @profileAbout.
  ///
  /// In vi, this message translates to:
  /// **'Thể trạng và vận động'**
  String get profileAbout;

  /// No description provided for @profileExtra.
  ///
  /// In vi, this message translates to:
  /// **'và {count} loại khác'**
  String profileExtra(int count);

  /// No description provided for @freshCompare.
  ///
  /// In vi, this message translates to:
  /// **'So sánh'**
  String get freshCompare;

  /// No description provided for @freshComparePhotos.
  ///
  /// In vi, this message translates to:
  /// **'So sánh ảnh'**
  String get freshComparePhotos;

  /// No description provided for @freshHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm vào ảnh để xem lớn, chạm vào mô tả để chọn.'**
  String get freshHint;

  /// No description provided for @freshFit.
  ///
  /// In vi, this message translates to:
  /// **'Vừa khung'**
  String get freshFit;

  /// No description provided for @freshZoomIn.
  ///
  /// In vi, this message translates to:
  /// **'Phóng to'**
  String get freshZoomIn;

  /// No description provided for @freshZoomOut.
  ///
  /// In vi, this message translates to:
  /// **'Thu nhỏ'**
  String get freshZoomOut;

  /// No description provided for @freshPick.
  ///
  /// In vi, this message translates to:
  /// **'Chọn tình trạng này'**
  String get freshPick;

  /// No description provided for @freshPickSide.
  ///
  /// In vi, this message translates to:
  /// **'Chọn {side}'**
  String freshPickSide(String side);

  /// No description provided for @freshReset.
  ///
  /// In vi, this message translates to:
  /// **'Đặt lại'**
  String get freshReset;

  /// No description provided for @freshPairHint.
  ///
  /// In vi, this message translates to:
  /// **'Chạm hai lần hoặc dùng hai ngón để zoom từng ảnh.'**
  String get freshPairHint;

  /// No description provided for @freshError.
  ///
  /// In vi, this message translates to:
  /// **'Không tải được ảnh.'**
  String get freshError;

  /// No description provided for @freshView.
  ///
  /// In vi, this message translates to:
  /// **'Xem ảnh'**
  String get freshView;

  /// No description provided for @allergyIngredientHint.
  ///
  /// In vi, this message translates to:
  /// **'Kiểm tra thành phần trên nhãn'**
  String get allergyIngredientHint;
}

class _AppL10nDelegate extends LocalizationsDelegate<AppL10n> {
  const _AppL10nDelegate();

  @override
  Future<AppL10n> load(Locale locale) {
    return SynchronousFuture<AppL10n>(lookupAppL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppL10nDelegate old) => false;
}

AppL10n lookupAppL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppL10nEn();
    case 'vi':
      return AppL10nVi();
  }

  throw FlutterError(
    'AppL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
