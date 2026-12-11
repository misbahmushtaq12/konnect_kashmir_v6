// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Urdu (`ur`).
class AppLocalizationsUr extends AppLocalizations {
  AppLocalizationsUr([String locale = 'ur']) : super(locale);

  @override
  String get navHome => 'ہوم';

  @override
  String get navMyBusiness => 'میرا کاروبار';

  @override
  String get navProfile => 'پروفائل';

  @override
  String get continueLabel => 'جاری رکھیں';

  @override
  String get language => 'زبان';

  @override
  String get chooseLanguage => 'اپنی زبان منتخب کریں';

  @override
  String get chooseLanguageHint =>
      'آپ اسے کبھی بھی پروفائل سے تبدیل کر سکتے ہیں۔';

  @override
  String get retry => 'دوبارہ کوشش کریں';

  @override
  String get cancel => 'منسوخ کریں';

  @override
  String get confirm => 'تصدیق کریں';

  @override
  String get signIn => 'سائن اِن کریں';

  @override
  String get signOut => 'سائن آؤٹ';

  @override
  String get noInternet => 'انٹرنیٹ کنکشن نہیں ہے';

  @override
  String get checkConnection => 'اپنا کنکشن چیک کریں اور دوبارہ کوشش کریں۔';

  @override
  String get somethingWrong => 'کچھ غلط ہو گیا';

  @override
  String get tryAgainMoment => 'براہِ کرم تھوڑی دیر بعد دوبارہ کوشش کریں۔';

  @override
  String get editProfile => 'پروفائل میں ترمیم کریں';

  @override
  String get fullName => 'پورا نام';

  @override
  String get enterYourName => 'اپنا نام درج کریں';

  @override
  String phoneLabel(String phone) {
    return 'فون: $phone';
  }

  @override
  String get saveChanges => 'تبدیلیاں محفوظ کریں';

  @override
  String get validNameError => 'براہِ کرم درست نام درج کریں';

  @override
  String get profileUpdated => 'پروفائل اپ ڈیٹ ہو گئی';

  @override
  String get couldntSave => 'محفوظ نہیں ہو سکا۔ دوبارہ کوشش کریں۔';

  @override
  String get legal => 'شرائط و پالیسیاں';

  @override
  String get termsOfService => 'سروس کی شرائط';

  @override
  String get privacyPolicy => 'رازداری کی پالیسی';

  @override
  String get refundPolicy => 'ریفنڈ پالیسی';

  @override
  String get grievanceRedressal => 'شکایات کا ازالہ';

  @override
  String get signOutConfirm => 'کیا آپ واقعی سائن آؤٹ کرنا چاہتے ہیں؟';

  @override
  String get yourName => 'آپ کا نام';

  @override
  String get adCredits => 'اشتہاری کریڈٹس';

  @override
  String get transactionHistory => 'لین دین کی تاریخ';

  @override
  String get contactUs => 'ہم سے رابطہ کریں';

  @override
  String get theme => 'تھیم';

  @override
  String get themeLight => 'لائٹ';

  @override
  String get themeDark => 'ڈارک';

  @override
  String get sessionExpiredTitle => 'سیشن ختم ہو گیا';

  @override
  String get sessionExpiredMsg =>
      'آپ کی حفاظت کے لیے، اپنی لیڈز اور کریڈٹس دیکھنے کے لیے دوبارہ سائن اِن کریں۔';

  @override
  String get noCreditsBanner =>
      'کوئی کریڈٹ باقی نہیں۔ لیڈز دیکھنے کے لیے اشتہار دیکھیں۔';

  @override
  String get watchAd => 'اشتہار دیکھیں';

  @override
  String get noBusinessYet => 'آپ نے ابھی تک کوئی کاروبار درج نہیں کیا';

  @override
  String get listBusinessIntro =>
      'اپنی خدمات درج کریں اور پورے کشمیر کے گاہکوں تک پہنچیں۔';

  @override
  String get listMyBusiness => 'میرا کاروبار درج کریں';

  @override
  String get edit => 'ترمیم';

  @override
  String get leads => 'لیڈز';

  @override
  String get noLeadsYet => 'ابھی کوئی لیڈ نہیں';

  @override
  String get noLeadsHint => 'دلچسپی ظاہر کرنے والے گاہک یہاں نظر آئیں گے۔';

  @override
  String get revealCostsCredit => 'رابطہ دیکھنے پر 1 کریڈٹ لگتا ہے۔';

  @override
  String get call => 'کال';

  @override
  String get chatOnWhatsapp => 'واٹس ایپ پر چیٹ کریں';

  @override
  String get getLead => 'لیڈ حاصل کریں';

  @override
  String get statusActive => 'فعال';

  @override
  String get statusPending => 'زیر التواء';

  @override
  String get customer => 'گاہک';

  @override
  String get timeJustNow => 'ابھی ابھی';

  @override
  String minutesAgo(int count) {
    return '$count منٹ پہلے';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count گھنٹے پہلے',
      one: '1 گھنٹہ پہلے',
    );
    return '$_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count دن پہلے',
      one: '1 دن پہلے',
    );
    return '$_temp0';
  }

  @override
  String get snackRevealedNoBalance =>
      'رابطہ ظاہر ہو گیا، لیکن آپ کا کریڈٹ بیلنس اپ ڈیٹ نہیں ہو سکا۔';

  @override
  String get snackNotEnoughCredits =>
      'کریڈٹس کم ہیں۔ کریڈٹس کمانے کے لیے اشتہار دیکھیں۔';

  @override
  String get snackCouldNotReveal =>
      'رابطہ ظاہر نہیں کیا جا سکا۔ دوبارہ کوشش کریں۔';

  @override
  String get snackNetworkError =>
      'نیٹ ورک کی خرابی۔ براہِ کرم دوبارہ کوشش کریں۔';

  @override
  String get snackSessionExpiredLeads =>
      'آپ کا سیشن ختم ہو گیا ہے، اس لیے لیڈز لوڈ نہیں ہو سکیں۔ براہِ کرم دوبارہ سائن اِن کریں۔';

  @override
  String snackCouldntRefreshLeads(String detail) {
    return 'لیڈز ریفریش نہیں ہو سکیں۔ $detail';
  }

  @override
  String get couldntLoadBusiness => 'آپ کا کاروبار لوڈ نہیں ہو سکا';

  @override
  String get couldntOpenWhatsapp => 'واٹس ایپ نہیں کھل سکا';

  @override
  String get sponsored => 'اسپانسرڈ';

  @override
  String get couldntOpenLink => 'لنک نہیں کھل سکا';

  @override
  String get salam => 'آداب';

  @override
  String greeting(String name) {
    return 'آداب، $name';
  }

  @override
  String get heroLine1 => 'قابلِ اعتماد مقامی ماہرین،';

  @override
  String get heroLine2 => 'بس ایک ٹیپ کی دوری پر۔';

  @override
  String get searchVendors => 'وینڈرز تلاش کریں...';

  @override
  String get allDistricts => 'تمام اضلاع';

  @override
  String get allLocalities => 'تمام علاقے';

  @override
  String get selectDistrictFirst => 'پہلے ضلع منتخب کریں';

  @override
  String get filterByDistrict => 'ضلع کے مطابق فلٹر کریں';

  @override
  String localitiesIn(String district) {
    return '$district کے علاقے';
  }

  @override
  String get ourServices => 'ہماری خدمات';

  @override
  String get popularCategories => 'مقبول سروس کیٹیگریز';

  @override
  String get popularCategoriesHint =>
      'خدمات دیکھیں، اپنی ضرورت کے مطابق فلٹر اور ترتیب دیں۔';

  @override
  String get sort => 'ترتیب';

  @override
  String sortValue(String option) {
    return 'ترتیب: $option';
  }

  @override
  String get apply => 'لاگو کریں';

  @override
  String get showAll => 'سب دکھائیں';

  @override
  String get showLess => 'کم دکھائیں';

  @override
  String get showMore => 'مزید دکھائیں';

  @override
  String providerCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString فراہم کنندگان',
      one: '1 فراہم کنندہ',
    );
    return '$_temp0';
  }

  @override
  String get findingProviders => 'فراہم کنندگان تلاش کیے جا رہے ہیں…';

  @override
  String get noProvidersFound => 'کوئی فراہم کنندہ نہیں ملا';

  @override
  String get noSavedProviders =>
      'آپ نے یہاں ابھی تک کوئی فراہم کنندہ محفوظ نہیں کیا۔';

  @override
  String get tryDifferentSearch => 'کوئی اور تلاش آزمائیں یا فلٹر تبدیل کریں۔';

  @override
  String get clearAllFilters => 'تمام فلٹر ہٹائیں';

  @override
  String get homeVisit => 'گھر پر سروس';

  @override
  String get onlinePay => 'آن لائن ادائیگی';

  @override
  String yrs(String years) {
    return '$years سال';
  }

  @override
  String get whatsapp => 'واٹس ایپ';

  @override
  String get unlocked => 'ان لاک ہو گیا';

  @override
  String get contact => 'رابطہ';

  @override
  String get hide => 'چھپائیں';

  @override
  String get rateReviewReport => 'ریٹنگ، جائزہ یا رپورٹ';

  @override
  String get signInToUnlock => 'ان لاک کے لیے سائن اِن کریں';

  @override
  String get unlockOneCredit => 'ان لاک · 1 کریڈٹ';

  @override
  String get unlockContact => 'رابطہ ان لاک کریں';

  @override
  String get watchAdToUnlock => 'ان لاک کے لیے اشتہار دیکھیں';

  @override
  String get filters => 'فلٹرز';

  @override
  String get reset => 'ری سیٹ';

  @override
  String get district => 'ضلع';

  @override
  String get locality => 'علاقہ';

  @override
  String get loading => 'لوڈ ہو رہا ہے…';

  @override
  String get verifiedProvidersOnly => 'صرف تصدیق شدہ فراہم کنندگان';

  @override
  String get savedProvidersOnly => 'صرف محفوظ کردہ فراہم کنندگان';

  @override
  String get sortBy => 'ترتیب بلحاظ';

  @override
  String get sortNewest => 'سب سے نئے';

  @override
  String get sortVerifiedFirst => 'تصدیق شدہ پہلے';

  @override
  String get sortName => 'نام A–Z';

  @override
  String get showResults => 'نتائج دکھائیں';

  @override
  String get snackNoAds => 'اس وقت کوئی اشتہار دستیاب نہیں۔';

  @override
  String get snackNoCreditsNoAds => 'نہ کریڈٹس ہیں نہ اشتہار۔ بعد میں دیکھیں۔';

  @override
  String get snackNotEnoughAfterAd =>
      'اشتہار کے بعد بھی کریڈٹس کم ہیں۔ براہِ کرم دوبارہ کوشش کریں۔';

  @override
  String get snackCouldNotUnlock =>
      'رابطہ ان لاک نہیں ہو سکا۔ براہِ کرم دوبارہ کوشش کریں۔';

  @override
  String get contactUnlocked => 'رابطہ ان لاک ہو گیا!';

  @override
  String get contactDetails => 'رابطے کی تفصیلات';

  @override
  String contactInfoFor(String name) {
    return '$name کی رابطہ معلومات';
  }

  @override
  String get phoneNotAvailable => 'فون دستیاب نہیں';

  @override
  String get callNow => 'ابھی کال کریں';

  @override
  String get loginTagline => 'کشمیر کی مقامی خدمات اور کاروباری ڈائریکٹری';

  @override
  String get signInRegister => 'سائن اِن / رجسٹر';

  @override
  String get enterMobileToStart => 'شروع کرنے کے لیے اپنا موبائل نمبر درج کریں';

  @override
  String get mobileNumber => 'موبائل نمبر';

  @override
  String get sendVerificationOtp => 'تصدیقی OTP بھیجیں';

  @override
  String get safeSecure => 'محفوظ اور سیکیور';

  @override
  String get byContinuing => 'جاری رکھ کر، آپ KonnectKashmir کی';

  @override
  String get andWord => 'اور';

  @override
  String get errPhoneRequired => 'براہِ کرم فون نمبر درج کریں';

  @override
  String get errPhoneInvalid => 'درست 10 ہندسوں کا بھارتی موبائل نمبر درج کریں';

  @override
  String get errAuthFailed => 'تصدیق ناکام';

  @override
  String get errSendOtp => 'OTP بھیجنے میں ناکامی';

  @override
  String get otpEnterComplete => 'براہِ کرم پورا 4 ہندسوں کا OTP درج کریں';

  @override
  String get otpInvalid => 'غلط OTP';

  @override
  String get otpExpired => 'یہ OTP ختم ہو چکا ہے۔ براہِ کرم نیا OTP منگوائیں۔';

  @override
  String get otpResendFailed => 'OTP دوبارہ بھیجنے میں ناکامی';

  @override
  String get verifyYourPhone => 'اپنا فون نمبر تصدیق کریں';

  @override
  String get otpVerification => 'OTP کی تصدیق';

  @override
  String get otpCodeSentTo => 'اس نمبر پر بھیجا گیا 4 ہندسوں کا کوڈ درج کریں';

  @override
  String get verifyAndProceed => 'تصدیق کریں اور آگے بڑھیں';

  @override
  String get resendOtp => 'OTP دوبارہ بھیجیں';

  @override
  String resendOtpIn(String seconds) {
    return '$seconds سیکنڈ میں OTP دوبارہ بھیجیں';
  }

  @override
  String get otpResent => 'OTP کامیابی سے دوبارہ بھیجا گیا';

  @override
  String get editBusinessTitle => 'کاروبار میں ترمیم';

  @override
  String get listYourBusiness => 'اپنا کاروبار درج کریں';

  @override
  String get updateBusinessInfo => 'اپنے کاروبار کی معلومات اپ ڈیٹ کریں';

  @override
  String get getBusinessListed =>
      'اپنے کاروبار کو KonnectKashmir پر درج کروائیں';

  @override
  String get businessDetails => 'کاروبار کی تفصیلات';

  @override
  String get businessName => 'کاروبار کا نام *';

  @override
  String get businessNameHint => 'مثلاً، احمد پلمبنگ سروس';

  @override
  String get serviceCategoriesLabel =>
      'سروس کیٹیگریز * (زیادہ سے زیادہ 3 منتخب کریں)';

  @override
  String get selectUpTo3 => 'زیادہ سے زیادہ 3 کیٹیگریز منتخب کریں';

  @override
  String get searchCategories => 'کیٹیگریز تلاش کریں...';

  @override
  String categoriesSelected(int count) {
    return '$count/3 کیٹیگریز منتخب';
  }

  @override
  String get districtLabel => 'ضلع *';

  @override
  String get selectDistrict => 'ضلع منتخب کریں';

  @override
  String get localityLabel => 'علاقہ *';

  @override
  String get selectLocality => 'علاقہ منتخب کریں';

  @override
  String get businessDescriptionOptional => 'کاروبار کی تفصیل (اختیاری)';

  @override
  String get descriptionHint => 'گاہکوں کو اپنی خدمات کے بارے میں بتائیں...';

  @override
  String get contactInfo => 'رابطہ معلومات';

  @override
  String get businessPhoneLabel => 'کاروباری فون نمبر *';

  @override
  String get sameOrDifferent => 'وہی یا مختلف';

  @override
  String get email => 'ای میل';

  @override
  String get address => 'پتہ';

  @override
  String get shopOfficeAddress => 'دکان/دفتر کا پتہ';

  @override
  String get homeServiceAvailable => 'گھر پر سروس دستیاب';

  @override
  String get acceptOnlinePayment => 'آن لائن ادائیگی قبول کریں';

  @override
  String get listingReviewNote =>
      'آپ کی لسٹنگ کا 24-48 گھنٹوں میں جائزہ لیا جائے گا';

  @override
  String get submit => 'جمع کریں';

  @override
  String get fieldRequired => 'یہ فیلڈ ضروری ہے';

  @override
  String get pleaseSelectOption => 'براہِ کرم ایک آپشن منتخب کریں';

  @override
  String get selectAtLeastOneService =>
      'براہِ کرم کم از کم ایک سروس منتخب کریں';

  @override
  String get fillRequiredFields => 'براہِ کرم تمام ضروری فیلڈز پُر کریں';

  @override
  String get networkCheckConnection =>
      'نیٹ ورک کی خرابی۔ براہِ کرم اپنا کنکشن چیک کریں۔';

  @override
  String get successTitle => 'کامیابی';

  @override
  String get errorTitle => 'خرابی';

  @override
  String get ok => 'ٹھیک ہے';

  @override
  String get businessUpdatedMsg => 'آپ کا کاروبار کامیابی سے اپ ڈیٹ ہو گیا ہے!';

  @override
  String get businessSubmittedMsg =>
      'آپ کی کاروباری لسٹنگ جائزے کے لیے جمع ہو گئی ہے!';

  @override
  String get yourBalance => 'آپ کا بیلنس';

  @override
  String get watchAndEarn => 'دیکھیں اور کمائیں';

  @override
  String get noAdsNow => 'اس وقت کوئی اشتہار دستیاب نہیں';

  @override
  String get noAdsHint => 'کریڈٹس کمانے کے نئے طریقوں کے لیے بعد میں دیکھیں۔';

  @override
  String get sponsoredVideo => 'اسپانسرڈ ویڈیو';

  @override
  String get watchBtn => 'دیکھیں';

  @override
  String get txnContactUnlocked => 'رابطہ ان لاک ہوا';

  @override
  String get txnVendorRevealed => 'وینڈر کا رابطہ ظاہر کیا گیا';

  @override
  String get txnWelcomeBonus => 'ویلکم بونس';

  @override
  String get txnNewAccountReward => 'نئے اکاؤنٹ کا انعام';

  @override
  String get txnReferralBonus => 'ریفرل بونس';

  @override
  String get txnReferralReward => 'ریفرل کریڈٹ انعام';

  @override
  String get txnCreditPurchase => 'کریڈٹ خریداری';

  @override
  String get txnCreditsAdded => 'کریڈٹس شامل ہوئے';

  @override
  String get txnRefund => 'ریفنڈ';

  @override
  String get txnCreditsRefunded => 'کریڈٹس واپس کیے گئے';

  @override
  String get txnAdReward => 'اشتہار کا انعام';

  @override
  String get txnWatchedAd => 'اشتہار دیکھا';

  @override
  String get txnCreditsSpent => 'کریڈٹس خرچ ہوئے';

  @override
  String get txnCreditUsed => 'کریڈٹ استعمال ہوا';

  @override
  String get noTransactionsYet => 'ابھی کوئی لین دین نہیں';

  @override
  String get noTransactionsHint =>
      'آپ کے کمائے یا خرچ کیے گئے کریڈٹس یہاں نظر آئیں گے۔';

  @override
  String get errNameRequired => 'براہِ کرم اپنا پورا نام درج کریں';

  @override
  String get errNameShort => 'نام کم از کم 2 حروف کا ہونا چاہیے';

  @override
  String get errRequestTimeout =>
      'درخواست کا وقت ختم ہو گیا۔ براہِ کرم دوبارہ کوشش کریں۔';

  @override
  String get completeYourProfile => 'اپنی پروفائل مکمل کریں';

  @override
  String get enterNameToContinue =>
      'KonnectKashmir کا استعمال جاری رکھنے کے لیے اپنا نام درج کریں';

  @override
  String get yourFullName => 'آپ کا پورا نام';

  @override
  String get enterFullName => 'اپنا پورا نام درج کریں';

  @override
  String get visibleToVendors =>
      'جب آپ وینڈرز سے رابطہ کریں گے تو یہ انہیں نظر آئے گا';

  @override
  String get backToHome => 'ہوم پر واپس';

  @override
  String get ourOffice => 'ہمارا دفتر';

  @override
  String get callUs => 'ہمیں کال کریں';

  @override
  String get chatWithUsWhatsapp => 'واٹس ایپ پر ہم سے چیٹ کریں';

  @override
  String get businessHours => 'کاروباری اوقات';

  @override
  String get mondaySaturday => 'پیر - ہفتہ';

  @override
  String get sunday => 'اتوار';

  @override
  String get closed => 'بند';

  @override
  String get categoryAll => 'سب';

  @override
  String get navDeen => 'دین';

  @override
  String get addCredit => 'کریڈٹ شامل کریں';

  @override
  String get deenPrayerTimes => 'نماز کے اوقات';

  @override
  String get prayerFajr => 'فجر';

  @override
  String get prayerDhuhr => 'ظہر';

  @override
  String get prayerAsr => 'عصر';

  @override
  String get prayerMaghrib => 'مغرب';

  @override
  String get prayerIsha => 'عشاء';

  @override
  String get deenCurrentLocation => 'موجودہ مقام';

  @override
  String get deenLocating => 'آپ کا مقام تلاش کیا جا رہا ہے…';

  @override
  String deenNextPrayer(String name, String time) {
    return 'اگلی: $name، $time میں';
  }

  @override
  String get deenQibla => 'قبلہ';

  @override
  String deenQiblaAngle(String deg) {
    return 'قبلہ زاویہ: شمال سے $deg°';
  }

  @override
  String deenQiblaFromNorth(String deg) {
    return 'قبلہ: شمال سے $deg°';
  }

  @override
  String get audioNowPlaying => 'ابھی چل رہا ہے';

  @override
  String get audioQueue => 'قطار';

  @override
  String get audioRead => 'پڑھیں';

  @override
  String get audioShuffle => 'شفل';

  @override
  String get audioRepeat => 'یہ سورت دہرائیں';

  @override
  String get audioPrevious => 'پچھلی';

  @override
  String get audioNext => 'اگلی';

  @override
  String get audioPlay => 'چلائیں';

  @override
  String get audioPause => 'روکیں';

  @override
  String get deenQiblaAligned => 'آپ کا رخ قبلے کی طرف ہے';

  @override
  String get deenQiblaHint =>
      'فون کو سیدھا پکڑیں اور تیر کے قبلے کی طرف آنے تک گھمائیں۔';

  @override
  String get deenCompassMissing =>
      'اس فون میں کمپاس دستیاب نہیں۔ اوپر دیا گیا زاویہ کمپاس کے ساتھ استعمال کریں۔';

  @override
  String get deenLocationOff =>
      'نماز کے اوقات اور قبلے کی سمت دیکھنے کے لیے لوکیشن آن کریں';

  @override
  String get deenLocationDenied =>
      'نماز کے اوقات اور قبلے کی سمت کے لیے لوکیشن کی اجازت درکار ہے';

  @override
  String get deenLocationBlocked =>
      'لوکیشن بند ہے۔ ایپ کی سیٹنگز سے اجازت دیں۔';

  @override
  String get deenAllowLocation => 'لوکیشن کی اجازت دیں';

  @override
  String get deenOpenSettings => 'سیٹنگز کھولیں';

  @override
  String get deenQuran => 'قرآن';

  @override
  String get deenAudio => 'آڈیو';

  @override
  String get deenDuas => 'دعائیں';

  @override
  String get deenIslamicAudio => 'اسلامی آڈیو';

  @override
  String get deenContinueReading => 'پڑھنا جاری رکھیں';

  @override
  String get deenStartReading => 'قرآن پڑھنا شروع کریں';

  @override
  String deenLastRead(String surah, String verse) {
    return '$surah · آیت $verse';
  }

  @override
  String get deenSearchSurah => 'سورہ تلاش کریں';

  @override
  String deenVerses(String count) {
    return '$count آیات';
  }

  @override
  String get deenShowEarlier => 'پچھلی آیات دکھائیں';

  @override
  String get deenReciter => 'قاری';

  @override
  String get deenAudioError => 'یہ تلاوت نہیں چل سکی۔ انٹرنیٹ چیک کریں۔';

  @override
  String deenDuaSource(String source) {
    return 'ماخذ: $source';
  }

  @override
  String txnReference(String id) {
    return 'حوالہ #$id';
  }

  @override
  String txnStatusIs(String status) {
    return 'حالت: $status';
  }

  @override
  String get prayerSettings => 'نماز کی ترتیبات';

  @override
  String get madhhabAsr => 'مسلک / عصر کا حساب';

  @override
  String get madhhabHanafi => 'حنفی';

  @override
  String get madhhabShafi => 'شافعی';

  @override
  String get madhhabMaliki => 'مالکی';

  @override
  String get madhhabHanbali => 'حنبلی';

  @override
  String get madhhabJafari => 'جعفری';

  @override
  String get calcMethod => 'حساب کا طریقہ';

  @override
  String get prayerSettingsInfo =>
      'مسلک عصر کا وقت طے کرتا ہے۔ حساب کا طریقہ فلکیاتی حساب (فجر، عشاء وغیرہ) طے کرتا ہے۔';

  @override
  String get prayerSettingsJafariNote =>
      'جعفری کے لیے جعفری طریقۂ حساب استعمال ہوتا ہے۔';

  @override
  String get doneLabel => 'ہو گیا';

  @override
  String get deenGreeting => 'السلام علیکم';

  @override
  String get deenQiblaTurnTo => 'قبلے کی طرف مڑیں';

  @override
  String deenVerseN(String verse) {
    return 'آیت $verse';
  }

  @override
  String get deenContinue => 'جاری رکھیں';

  @override
  String get deleteAccount => 'اکاؤنٹ حذف کریں';

  @override
  String get deleteAccountTitle => 'اپنا اکاؤنٹ حذف کریں؟';

  @override
  String get deleteAccountMsg =>
      'اس سے آپ کا اکاؤنٹ، آپ کے کاروبار، لیڈز اور کریڈٹس ہمیشہ کے لیے حذف ہو جائیں گے۔ اسے واپس نہیں کیا جا سکتا۔';

  @override
  String get deleteAccountFailed =>
      'ابھی آپ کا اکاؤنٹ حذف نہیں ہو سکا۔ براہِ کرم info@konnectkashmir.com پر ای میل کریں، ہم اسے حذف کر دیں گے۔';

  @override
  String get filterLabel => 'فلٹر';

  @override
  String get textSize => 'متن کا سائز';

  @override
  String get deleteAccountEnterPhone =>
      'تصدیق کے لیے اپنا رجسٹرڈ فون نمبر درج کریں';

  @override
  String get deleteAccountDone =>
      'اکاؤنٹ کامیابی سے حذف ہو گیا۔ آپ کسی بھی وقت دوبارہ سائن اپ کر سکتے ہیں۔';

  @override
  String get deleteAccountBadPhone =>
      'اس اکاؤنٹ کا 10 ہندسوں کا فون نمبر درج کریں۔';

  @override
  String get watchAdsTitle => 'کریڈٹ کمانے کے لیے اشتہار دیکھیں';

  @override
  String get watchAdsSubtitle =>
      'مفت کریڈٹ کمانے کے لیے ایک مختصر ویڈیو دیکھیں';

  @override
  String plusCredits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count کریڈٹ',
      one: '+1 کریڈٹ',
    );
    return '$_temp0';
  }

  @override
  String adsLeft(int count) {
    return '$count باقی';
  }

  @override
  String creditsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count کریڈٹ',
      one: '1 کریڈٹ',
    );
    return '$_temp0';
  }

  @override
  String get findServices => 'سروسز تلاش کریں';

  @override
  String hiName(String name) {
    return 'ہیلو، $name';
  }

  @override
  String get searchByNameOrService => 'نام یا سروس سے تلاش کریں';

  @override
  String get searchMinChars => 'تلاش کے لیے کم از کم 3 حروف درج کریں';

  @override
  String get useMyLocation => 'میری موجودہ لوکیشن استعمال کریں';

  @override
  String get findingLocation => 'لوکیشن تلاش کی جا رہی ہے…';

  @override
  String get showInMap => 'نقشے میں دکھائیں';

  @override
  String get replaceAddressTitle => 'پتہ تبدیل کریں؟';

  @override
  String get replaceAddressBody =>
      'اس سے آپ کا لکھا ہوا پتہ اور میپ لوکیشن تبدیل ہو جائے گا۔';

  @override
  String get replaceLabel => 'تبدیل کریں';

  @override
  String get addressLocationOff => 'اپنا پتہ بھرنے کے لیے لوکیشن آن کریں';

  @override
  String get addressLocationDenied =>
      'اپنا پتہ بھرنے کے لیے لوکیشن کی اجازت درکار ہے۔ اسے فون کی سیٹنگز میں دیں۔';

  @override
  String get addressNotFound =>
      'اس جگہ کا پتہ نہیں ملا۔ میپ پن محفوظ ہو گیا ہے، براہِ کرم پتہ خود لکھیں۔';

  @override
  String get couldntOpenMap => 'گوگل میپس نہیں کھل سکا';

  @override
  String get filterVerifiedOnly => 'صرف تصدیق شدہ';

  @override
  String get filterSaved => 'محفوظ';

  @override
  String creditsEarned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count کریڈٹ ملے!',
      one: '+1 کریڈٹ ملا!',
    );
    return '$_temp0';
  }

  @override
  String creditsEarnedBalance(int count, int balance) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count کریڈٹ ملے! اب آپ کے پاس $balance کریڈٹ ہیں۔',
      one: '+1 کریڈٹ ملا! اب آپ کے پاس $balance کریڈٹ ہیں۔',
    );
    return '$_temp0';
  }

  @override
  String get couldntAddCredits => 'کریڈٹ شامل نہیں ہو سکے۔ دوبارہ کوشش کریں۔';

  @override
  String callingPhone(String phone) {
    return '+91 $phone پر کال ہو رہی ہے…';
  }

  @override
  String get creditUnlocksOne => '1 کریڈٹ سے 1 فراہم کنندہ کا رابطہ کھلتا ہے۔';

  @override
  String adRewardProgress(int reward, int watched, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      reward,
      locale: localeName,
      other: '+$reward کریڈٹ',
      one: '+1 کریڈٹ',
    );
    return '$_temp0 · $watched/$max دیکھے';
  }

  @override
  String creditsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count کریڈٹ شامل ہو گئے!',
      one: '+1 کریڈٹ شامل ہو گیا!',
    );
    return '$_temp0';
  }

  @override
  String get seeMore => 'مزید دیکھیں';

  @override
  String get seeLess => 'کم دیکھیں';

  @override
  String get sameAsBusinessNumber => 'کاروباری نمبر جیسا ہی';

  @override
  String get prayerAlarms => 'نماز الارم';

  @override
  String get prayerAlarmsMaster => 'نماز کے وقت بیپ';

  @override
  String prayerAlarmNotifTitle(String prayer) {
    return '$prayer کا وقت';
  }

  @override
  String prayerAlarmNotifBody(String prayer) {
    return '$prayer کی نماز کا وقت ہو گیا ہے۔';
  }

  @override
  String prayerAlarmNotifEndsTomorrow(String prayer) {
    return 'نماز کے الارم کل ختم ہو جائیں گے: انہیں جاری رکھنے کے لیے ایپ کھولیں۔ $prayer کی نماز کا وقت ہو گیا ہے۔';
  }

  @override
  String prayerAlarmNotifEndsToday(String prayer) {
    return 'نماز کے الارم آج ختم ہو جائیں گے: انہیں جاری رکھنے کے لیے ایپ کھولیں۔ $prayer کی نماز کا وقت ہو گیا ہے۔';
  }

  @override
  String get prayerAlarmNotifLastTitle => 'نماز کے الارم ختم ہو گئے';

  @override
  String prayerAlarmNotifLastBody(String prayer) {
    return 'جاری رکھنے کے لیے Konnect Kashmir کھولیں: اب آپ کو نماز کی اطلاعات نہیں ملیں گی۔ $prayer کی نماز کا وقت ہو گیا ہے۔';
  }

  @override
  String get prayerAlarmNotifBlocked =>
      'Konnect Kashmir کے لیے نوٹیفکیشنز بند ہیں، اس لیے الارم نہیں بج سکتے۔';

  @override
  String get prayerAlarmAllowNotifications => 'نوٹیفکیشنز کی اجازت دیں';

  @override
  String get prayerAlarmOpenSettings => 'سیٹنگز کھولیں';

  @override
  String get prayerAlarmExactOff =>
      'درست الارم کی اجازت بند ہے، اس لیے جب تک آپ اجازت نہیں دیتے، نماز الارم شاید نہ بجیں۔';

  @override
  String get prayerAlarmAllowExact => 'درست الارم کی اجازت دیں';

  @override
  String get prayerAlarmNoLocation =>
      'ایک بار لوکیشن کی اجازت دیں تاکہ آپ کی جگہ کے مطابق نماز کے اوقات نکالے جا سکیں۔';

  @override
  String get prayerAlarmNoTimes =>
      'نماز کے اوقات ابھی لوڈ نہیں ہو سکے۔ انٹرنیٹ سے جڑ کر دوبارہ کوشش کریں۔';

  @override
  String get prayerAlarmNoRoom => 'اس فون میں مزید الارم کے لیے جگہ نہیں بچی۔';

  @override
  String get prayerAlarmFooter =>
      'بیپ آپ کے فون کی آواز، سائلنٹ موڈ اور ڈو ناٹ ڈسٹرب کی سیٹنگز کے مطابق چلتی ہے۔';

  @override
  String get prayerAlarmRefresh => 'الارم تازہ کریں';

  @override
  String get prayerAlarmFailed =>
      'کچھ الارم سیٹ نہیں ہو سکے۔ “الارم تازہ کریں” دبا کر دیکھیں۔';

  @override
  String get shareBusiness => 'شیئر کریں';

  @override
  String shareBusinessIntro(String name) {
    return 'Konnect Kashmir پر $name دیکھیں';
  }

  @override
  String shareBusinessCategory(String value) {
    return 'زمرہ: $value';
  }

  @override
  String shareBusinessAddress(String value) {
    return 'پتہ: $value';
  }

  @override
  String shareBusinessArea(String value) {
    return 'علاقہ: $value';
  }

  @override
  String shareBusinessPhone(String value) {
    return 'فون: $value';
  }

  @override
  String shareBusinessLink(String url) {
    return 'تفصیلات دیکھیں: $url';
  }

  @override
  String get shareBusinessFailed =>
      'شیئر کی ونڈو نہیں کھل سکی۔ براہ کرم دوبارہ کوشش کریں۔';

  @override
  String get sharedBusinessTitle => 'آپ کے ساتھ شیئر کیا گیا';

  @override
  String get sharedBusinessMissing => 'یہ کاروبار اب دستیاب نہیں ہے۔';

  @override
  String get detailsAbout => 'تعارف';

  @override
  String get detailsServices => 'خدمات';

  @override
  String get detailsWorkingHours => 'کام کے اوقات';

  @override
  String get detailsPriceRange => 'قیمت کی حد';

  @override
  String get detailsExperience => 'تجربہ';

  @override
  String get detailsContactLocation => 'رابطہ اور پتہ';

  @override
  String get detailsPhone => 'فون';

  @override
  String get detailsAddress => 'پتہ';

  @override
  String get detailsArea => 'علاقہ';

  @override
  String get detailsDirections => 'راستہ';

  @override
  String get detailsLocked =>
      'فون نمبر اور مکمل پتہ دیکھنے کے لیے اس کاروبار کا رابطہ انلاک کریں۔';

  @override
  String get detailsReviews => 'ریویوز';

  @override
  String get detailsNoReviews => 'ابھی کوئی ریویو نہیں';

  @override
  String detailsReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ریویوز',
      one: '1 ریویو',
    );
    return '$_temp0';
  }

  @override
  String detailsShowAllReviews(int count) {
    return 'تمام $count ریویوز دیکھیں';
  }

  @override
  String get detailsShowFewerReviews => 'کم دکھائیں';

  @override
  String get detailsReport => 'اس کاروبار کی شکایت کریں';

  @override
  String get detailsNotFound => 'یہ کاروبار اب دستیاب نہیں ہے۔';

  @override
  String detailsPhotoLabel(int n, int total) {
    return 'تصویر $n / $total';
  }

  @override
  String get detailsVerified => 'تصدیق شدہ';

  @override
  String get prayerAlarmExactDialogTitle => 'درست الارم کی اجازت دیں';

  @override
  String get prayerAlarmExactDialogBody =>
      'ٹھیک نماز کے وقت پر بجنے کے لیے Android کو درست الارم کی آپ کی اجازت چاہیے۔ اس کے بغیر نماز الارم دیر سے بج سکتے ہیں یا بج ہی نہیں سکتے۔\n\n“اجازت دیں” دبائیں، پھر اگلی اسکرین پر Konnect Kashmir کو آن کریں۔';

  @override
  String get prayerAlarmGrantPermission => 'اجازت دیں';

  @override
  String get prayerAlarmExactStillNeeded =>
      'نماز الارم ٹھیک وقت پر بجیں، اس کے لیے درست الارم کی اجازت ابھی بھی چاہیے۔';

  @override
  String get prayerAlarmWarningTooltip => 'نماز الارم کو اجازت چاہیے';

  @override
  String get prayerAlarmNotifDialogTitle => 'نوٹیفکیشنز کی اجازت دیں';

  @override
  String get prayerAlarmNotifDialogBody =>
      '“سیٹنگز کھولیں” دبائیں، پھر نوٹیفکیشنز (اور آواز) آن کریں۔';

  @override
  String get prayerAlarmNotSetTooltip => 'نماز الارم سیٹ نہیں ہو سکے';

  @override
  String get prayerAlarmNotifBlockedAndroid =>
      'Konnect Kashmir کے “Prayer alarms” نوٹیفکیشنز بند یا خاموش ہیں، اس لیے بیپ نہیں بج سکتی۔';

  @override
  String get prayerAlarmNotifDialogBodyAndroid =>
      '“سیٹنگز کھولیں” دبائیں، پھر نوٹیفکیشنز میں “Prayer alarms” آن کریں۔';

  @override
  String get blockedTitle => 'اکاؤنٹ بلاک ہے';

  @override
  String get blockedBody =>
      'غلط استعمال یا پالیسی کی خلاف ورزی کی وجہ سے آپ کا اکاؤنٹ بلاک کر دیا گیا ہے۔';

  @override
  String blockedReason(String reason) {
    return 'وجہ: $reason';
  }

  @override
  String get blockedContactHelp =>
      'اگر آپ کو لگتا ہے کہ یہ غلطی ہے تو براہ کرم سپورٹ سے رابطہ کریں۔';

  @override
  String get blockedContactButton => 'سپورٹ سے رابطہ کریں';

  @override
  String get deenWeather => 'موسم';

  @override
  String weatherFeelsLike(String temp) {
    return 'محسوس ہوتا ہے $temp';
  }

  @override
  String get weatherHumidity => 'نمی';

  @override
  String get weatherWind => 'ہوا';

  @override
  String weatherWindValue(String speed) {
    return '$speed کلومیٹر/گھنٹہ';
  }

  @override
  String get weatherSunrise => 'طلوعِ آفتاب';

  @override
  String get weatherSunset => 'غروبِ آفتاب';

  @override
  String get weatherClear => 'صاف آسمان';

  @override
  String get weatherPartlyCloudy => 'جزوی ابر آلود';

  @override
  String get weatherCloudy => 'ابر آلود';

  @override
  String get weatherDrizzle => 'ہلکی پھوار';

  @override
  String get weatherRain => 'بارش';

  @override
  String get weatherThunderstorm => 'گرج چمک کے ساتھ بارش';

  @override
  String get weatherSnow => 'برفباری';

  @override
  String get weatherFog => 'دھند';

  @override
  String get weatherHaze => 'ہلکی دھند';

  @override
  String get weatherDust => 'گرد و غبار';

  @override
  String get weatherStorm => 'تیز ہوائیں';

  @override
  String get signInToContinue => 'جاری رکھنے کے لیے براہ کرم سائن ان کریں';

  @override
  String get weatherCreditMet => 'ڈیٹا: MET Norway';

  @override
  String get businessPhotos => 'کاروبار کی تصاویر';

  @override
  String get optionalTag => 'اختیاری';

  @override
  String photosSubtitle(int max) {
    return 'اپنے کاروبار کو دکھانے کے لیے $max تک تصاویر شامل کریں';
  }

  @override
  String photosCount(int count, int max) {
    return 'تصاویر ($count/$max)';
  }

  @override
  String get addPhotos => 'تصاویر شامل کریں';

  @override
  String photosLimitReached(int max) {
    return 'آپ $max تصاویر کی حد تک پہنچ گئے ہیں۔ نئی تصویر شامل کرنے کے لیے پہلے ایک حذف کریں۔';
  }

  @override
  String get photosUploadedOnSubmit =>
      'آپ کی تصاویر جمع کراتے وقت اپ لوڈ ہوں گی۔';

  @override
  String get movePhotoEarlier => 'پہلے کریں';

  @override
  String get movePhotoLater => 'بعد میں کریں';

  @override
  String get deletePhoto => 'تصویر حذف کریں';

  @override
  String get deletePhotoTitle => 'یہ تصویر حذف کریں؟';

  @override
  String get deletePhotoBody => 'یہ سب کے لیے آپ کے کاروبار سے ہٹا دی جائے گی۔';

  @override
  String photoCompressed(String name, int before, int after) {
    return 'کمپریس ہوئی: $name: $before KB -> $after KB';
  }

  @override
  String photoCompressedMore(int count) {
    return '+$count مزید';
  }

  @override
  String photosNotAddedLimit(int count, int max) {
    return '$count تصاویر شامل نہیں ہوئیں۔ ایک کاروبار میں زیادہ سے زیادہ $max تصاویر ہو سکتی ہیں۔';
  }

  @override
  String photoTooLarge(String name, int mb) {
    return '$name $mb MB سے بڑی ہے، اس لیے شامل نہیں ہوئی۔';
  }

  @override
  String photoUnsupported(String name) {
    return '$name JPG، PNG یا WEBP تصویر نہیں ہے، اس لیے شامل نہیں ہوئی۔';
  }

  @override
  String photoUnreadable(String name) {
    return '$name پڑھی نہیں جا سکی، اس لیے شامل نہیں ہوئی۔';
  }

  @override
  String photosSkipped(int count, int mb) {
    return '$count تصاویر شامل نہیں ہوئیں۔ صرف $mb MB تک کی JPG، PNG یا WEBP فائلیں شامل ہو سکتی ہیں۔';
  }

  @override
  String photosUploadFailed(int count) {
    return '$count تصاویر اپ لوڈ نہیں ہو سکیں۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔';
  }

  @override
  String get photoDeleteFailed =>
      'تصویر حذف نہیں ہو سکی۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔';

  @override
  String get photoMoveFailed =>
      'نئی ترتیب محفوظ نہیں ہو سکی۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔';

  @override
  String get photosLoadFailed =>
      'آپ کی تصاویر لوڈ نہیں ہو سکیں۔ انٹرنیٹ چیک کریں۔';

  @override
  String businessSubmittedPhotosFailed(int count) {
    return '$count تصاویر اپ لوڈ نہیں ہو سکیں۔ انہیں دوبارہ شامل کرنے کے لیے کاروبار میں ترمیم کھولیں۔';
  }

  @override
  String get noPhotosTitle => 'کوئی تصویر دستیاب نہیں';

  @override
  String get noPhotosSubtitle => 'کاروبار کی تصاویر یہاں دکھائی دیں گی';

  @override
  String get photoUnderReview => 'جائزے میں';

  @override
  String get photoNotApproved => 'منظور نہیں';

  @override
  String photoNotApprovedReason(String reason) {
    return 'منظور نہیں: $reason';
  }

  @override
  String get photosShownAfterReview =>
      'تصاویر ایڈمن کے جائزے کے بعد دکھائی جاتی ہیں۔';

  @override
  String get photoReasonTitle => 'یہ تصویر منظور کیوں نہیں ہوئی';

  @override
  String get notificationsTitle => 'اطلاعات';

  @override
  String notificationsUnread(int count) {
    return '$count غیر پڑھی';
  }

  @override
  String get markAllRead => 'سب کو پڑھا ہوا نشان زد کریں';

  @override
  String get noNotificationsYet => 'ابھی کوئی اطلاع نہیں';

  @override
  String get noNotificationsBody =>
      'آپ کے کاروبار میں کچھ بدلنے پر یہاں نظر آئے گا۔';

  @override
  String get deenGreetingLine => 'السلام علیکم،';

  @override
  String get deenBlessing => 'اللہ آپ کے اعمال قبول فرمائے۔';

  @override
  String get deenQiblaDirection => 'قبلے کی سمت';

  @override
  String get deenFromNorth => 'شمال سے';

  @override
  String get deenReadQuran => 'قرآن پڑھیں';

  @override
  String get deenCloserToAllah => 'اللہ کے اور قریب ہوں';

  @override
  String get weatherNextDays => 'آنے والے دن';

  @override
  String get weatherTomorrow => 'کل';

  @override
  String get weatherNoForecast =>
      'آنے والے دنوں کی پیش گوئی ابھی دستیاب نہیں۔ براہ کرم کچھ دیر بعد دوبارہ کوشش کریں۔';

  @override
  String weatherHighLow(String high, String low) {
    return 'زیادہ سے زیادہ $high، کم سے کم $low';
  }

  @override
  String weatherRainAmount(String mm) {
    return '$mm ملی میٹر';
  }

  @override
  String get homeProvidersTitle => 'مقامی خدمت فراہم کنندگان';

  @override
  String get viewAll => 'سب دیکھیں';

  @override
  String get viewLess => 'کم دیکھیں';

  @override
  String get homeProvidersSubtitle => 'مقبول مقامی خدمت فراہم کنندگان';

  @override
  String deliveringAround(String place) {
    return '$place کے آس پاس ڈیلیوری';
  }

  @override
  String get gettingStartedTitle => 'شروع کرنا آسان ہے';

  @override
  String get stepDiscover => 'تلاش کریں';

  @override
  String get stepDiscoverHint => 'سروس چنیں';

  @override
  String get stepCompare => 'موازنہ کریں';

  @override
  String get stepCompareHint => 'مقامی ماہرین دیکھیں';

  @override
  String get stepConnect => 'رابطہ کریں';

  @override
  String get stepConnectHint => 'براہِ راست رابطہ کریں';

  @override
  String get bizAllLeads => 'تمام لیڈز';

  @override
  String get bizLast7Days => 'پچھلے 7 دن';

  @override
  String get bizNotOpened => 'نہ کھولی گئیں';

  @override
  String get bizNotOpenedStat => 'نہ کھولی گئیں';

  @override
  String get bizOpened => 'کھولی گئیں';

  @override
  String get bizNotLive =>
      'ابھی لائیو نہیں۔ منظوری کے بعد گاہک اسے دیکھ سکیں گے۔';

  @override
  String get bizLatestLeads => 'تازہ ترین لیڈز';

  @override
  String bizSeeAll(int count) {
    return 'سب دیکھیں ($count)';
  }

  @override
  String get bizAllBusinesses =>
      'کچھ لیڈز یہ نہیں بتاتیں کہ وہ کس کاروبار کے لیے ہیں، اس لیے وہ ہر کاروبار میں دکھائی دیتی ہیں۔';

  @override
  String bizLowCredits(int credits, int count) {
    return 'آپ کے پاس $credits کریڈٹ ہیں۔ ابھی تک نہ کھولی گئی لیڈز: $count۔';
  }

  @override
  String get bizLeadsFailed => 'آپ کی لیڈز لوڈ نہ ہو سکیں۔';

  @override
  String get bizNoneHere => 'یہاں کوئی لیڈ نہیں۔';

  @override
  String categorySearchHint(String category) {
    return '$category میں تلاش کریں';
  }

  @override
  String categoryEmptyTitle(String category) {
    return 'ابھی کوئی $category فراہم کنندہ نہیں ہے';
  }

  @override
  String get categoryEmptyHint =>
      'نئے فراہم کنندگان شامل ہوتے ہی یہاں نظر آئیں گے۔';

  @override
  String get forceUpdateMessage => 'ایپ استعمال کرنے کے لیے اپ ڈیٹ کریں';

  @override
  String get forceUpdateButton => 'اپ ڈیٹ کریں';
}
