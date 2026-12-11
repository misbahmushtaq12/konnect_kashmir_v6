// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get navHome => 'होम';

  @override
  String get navMyBusiness => 'मेरा व्यवसाय';

  @override
  String get navProfile => 'प्रोफ़ाइल';

  @override
  String get continueLabel => 'जारी रखें';

  @override
  String get language => 'भाषा';

  @override
  String get chooseLanguage => 'अपनी भाषा चुनें';

  @override
  String get chooseLanguageHint => 'आप इसे कभी भी प्रोफ़ाइल से बदल सकते हैं।';

  @override
  String get retry => 'दोबारा कोशिश करें';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get confirm => 'पुष्टि करें';

  @override
  String get signIn => 'साइन इन करें';

  @override
  String get signOut => 'साइन आउट';

  @override
  String get noInternet => 'इंटरनेट कनेक्शन नहीं है';

  @override
  String get checkConnection => 'अपना कनेक्शन जाँचें और फिर कोशिश करें।';

  @override
  String get somethingWrong => 'कुछ गड़बड़ हो गई';

  @override
  String get tryAgainMoment => 'कृपया थोड़ी देर बाद फिर कोशिश करें।';

  @override
  String get editProfile => 'प्रोफ़ाइल संपादित करें';

  @override
  String get fullName => 'पूरा नाम';

  @override
  String get enterYourName => 'अपना नाम दर्ज करें';

  @override
  String phoneLabel(String phone) {
    return 'फ़ोन: $phone';
  }

  @override
  String get saveChanges => 'बदलाव सहेजें';

  @override
  String get validNameError => 'कृपया सही नाम दर्ज करें';

  @override
  String get profileUpdated => 'प्रोफ़ाइल अपडेट हो गई';

  @override
  String get couldntSave => 'सहेजा नहीं जा सका। फिर कोशिश करें।';

  @override
  String get legal => 'नियम और नीतियां';

  @override
  String get termsOfService => 'सेवा की शर्तें';

  @override
  String get privacyPolicy => 'गोपनीयता नीति';

  @override
  String get refundPolicy => 'रिफ़ंड नीति';

  @override
  String get grievanceRedressal => 'शिकायत निवारण';

  @override
  String get signOutConfirm => 'क्या आप सच में साइन आउट करना चाहते हैं?';

  @override
  String get yourName => 'आपका नाम';

  @override
  String get adCredits => 'विज्ञापन क्रेडिट';

  @override
  String get transactionHistory => 'लेन-देन का इतिहास';

  @override
  String get contactUs => 'हमसे संपर्क करें';

  @override
  String get theme => 'थीम';

  @override
  String get themeLight => 'लाइट';

  @override
  String get themeDark => 'डार्क';

  @override
  String get sessionExpiredTitle => 'सत्र समाप्त हो गया';

  @override
  String get sessionExpiredMsg =>
      'आपकी सुरक्षा के लिए, अपनी लीड और क्रेडिट देखने के लिए फिर से साइन इन करें।';

  @override
  String get noCreditsBanner =>
      'कोई क्रेडिट नहीं बचा। लीड देखने के लिए विज्ञापन देखें।';

  @override
  String get watchAd => 'विज्ञापन देखें';

  @override
  String get noBusinessYet => 'आपने अभी तक कोई व्यवसाय नहीं जोड़ा है';

  @override
  String get listBusinessIntro =>
      'अपनी सेवाएँ जोड़ें और पूरे कश्मीर के ग्राहकों तक पहुँचें।';

  @override
  String get listMyBusiness => 'मेरा व्यवसाय जोड़ें';

  @override
  String get edit => 'संपादित करें';

  @override
  String get leads => 'लीड';

  @override
  String get noLeadsYet => 'अभी कोई लीड नहीं';

  @override
  String get noLeadsHint => 'रुचि दिखाने वाले ग्राहक यहाँ दिखेंगे।';

  @override
  String get revealCostsCredit => 'संपर्क देखने पर 1 क्रेडिट लगता है।';

  @override
  String get call => 'कॉल';

  @override
  String get chatOnWhatsapp => 'व्हाट्सऐप पर चैट करें';

  @override
  String get getLead => 'लीड पाएँ';

  @override
  String get statusActive => 'सक्रिय';

  @override
  String get statusPending => 'लंबित';

  @override
  String get customer => 'ग्राहक';

  @override
  String get timeJustNow => 'अभी अभी';

  @override
  String minutesAgo(int count) {
    return '$count मिनट पहले';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count घंटे पहले',
      one: '1 घंटा पहले',
    );
    return '$_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count दिन पहले',
      one: '1 दिन पहले',
    );
    return '$_temp0';
  }

  @override
  String get snackRevealedNoBalance =>
      'संपर्क दिख गया, लेकिन आपका क्रेडिट बैलेंस अपडेट नहीं हो सका।';

  @override
  String get snackNotEnoughCredits =>
      'क्रेडिट कम हैं। क्रेडिट कमाने के लिए विज्ञापन देखें।';

  @override
  String get snackCouldNotReveal =>
      'संपर्क नहीं दिखाया जा सका। फिर कोशिश करें।';

  @override
  String get snackNetworkError => 'नेटवर्क त्रुटि। कृपया फिर कोशिश करें।';

  @override
  String get snackSessionExpiredLeads =>
      'आपका सत्र समाप्त हो गया है, इसलिए लीड लोड नहीं हो सकीं। कृपया फिर साइन इन करें।';

  @override
  String snackCouldntRefreshLeads(String detail) {
    return 'लीड रिफ़्रेश नहीं हो सकीं। $detail';
  }

  @override
  String get couldntLoadBusiness => 'आपका व्यवसाय लोड नहीं हो सका';

  @override
  String get couldntOpenWhatsapp => 'व्हाट्सऐप नहीं खुल सका';

  @override
  String get sponsored => 'प्रायोजित';

  @override
  String get couldntOpenLink => 'लिंक नहीं खुल सका';

  @override
  String get salam => 'आदाब';

  @override
  String greeting(String name) {
    return 'आदाब, $name';
  }

  @override
  String get heroLine1 => 'भरोसेमंद स्थानीय विशेषज्ञ,';

  @override
  String get heroLine2 => 'बस एक टैप दूर।';

  @override
  String get searchVendors => 'विक्रेता खोजें...';

  @override
  String get allDistricts => 'सभी ज़िले';

  @override
  String get allLocalities => 'सभी इलाके';

  @override
  String get selectDistrictFirst => 'पहले ज़िला चुनें';

  @override
  String get filterByDistrict => 'ज़िले के अनुसार फ़िल्टर करें';

  @override
  String localitiesIn(String district) {
    return '$district के इलाके';
  }

  @override
  String get ourServices => 'हमारी सेवाएँ';

  @override
  String get popularCategories => 'लोकप्रिय सेवा श्रेणियाँ';

  @override
  String get popularCategoriesHint =>
      'सेवाएँ देखें, अपनी ज़रूरत के अनुसार फ़िल्टर करें और क्रम लगाएँ।';

  @override
  String get sort => 'क्रम';

  @override
  String sortValue(String option) {
    return 'क्रम: $option';
  }

  @override
  String get apply => 'लागू करें';

  @override
  String get showAll => 'सभी दिखाएँ';

  @override
  String get showLess => 'कम दिखाएँ';

  @override
  String get showMore => 'और दिखाएँ';

  @override
  String providerCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString प्रदाता',
      one: '1 प्रदाता',
    );
    return '$_temp0';
  }

  @override
  String get findingProviders => 'प्रदाता खोज रहे हैं…';

  @override
  String get noProvidersFound => 'कोई प्रदाता नहीं मिला';

  @override
  String get noSavedProviders => 'आपने यहाँ अभी तक कोई प्रदाता सहेजा नहीं है।';

  @override
  String get tryDifferentSearch => 'कोई और खोज आज़माएँ या फ़िल्टर बदलें।';

  @override
  String get clearAllFilters => 'सभी फ़िल्टर हटाएँ';

  @override
  String get homeVisit => 'घर पर सेवा';

  @override
  String get onlinePay => 'ऑनलाइन भुगतान';

  @override
  String yrs(String years) {
    return '$years वर्ष';
  }

  @override
  String get whatsapp => 'व्हाट्सऐप';

  @override
  String get unlocked => 'अनलॉक हो गया';

  @override
  String get contact => 'संपर्क';

  @override
  String get hide => 'छिपाएँ';

  @override
  String get rateReviewReport => 'रेटिंग, समीक्षा या रिपोर्ट';

  @override
  String get signInToUnlock => 'अनलॉक के लिए साइन इन करें';

  @override
  String get unlockOneCredit => 'अनलॉक · 1 क्रेडिट';

  @override
  String get unlockContact => 'संपर्क अनलॉक करें';

  @override
  String get watchAdToUnlock => 'अनलॉक के लिए विज्ञापन देखें';

  @override
  String get filters => 'फ़िल्टर';

  @override
  String get reset => 'रीसेट';

  @override
  String get district => 'ज़िला';

  @override
  String get locality => 'इलाका';

  @override
  String get loading => 'लोड हो रहा है…';

  @override
  String get verifiedProvidersOnly => 'केवल सत्यापित प्रदाता';

  @override
  String get savedProvidersOnly => 'केवल सहेजे हुए प्रदाता';

  @override
  String get sortBy => 'इसके अनुसार क्रमबद्ध करें';

  @override
  String get sortNewest => 'सबसे नए';

  @override
  String get sortVerifiedFirst => 'सत्यापित पहले';

  @override
  String get sortName => 'नाम A–Z';

  @override
  String get showResults => 'नतीजे दिखाएँ';

  @override
  String get snackNoAds => 'अभी कोई विज्ञापन उपलब्ध नहीं है।';

  @override
  String get snackNoCreditsNoAds => 'न क्रेडिट हैं, न विज्ञापन। बाद में देखें।';

  @override
  String get snackNotEnoughAfterAd =>
      'विज्ञापन के बाद भी क्रेडिट कम हैं। कृपया फिर कोशिश करें।';

  @override
  String get snackCouldNotUnlock =>
      'संपर्क अनलॉक नहीं हो सका। कृपया फिर कोशिश करें।';

  @override
  String get contactUnlocked => 'संपर्क अनलॉक हो गया!';

  @override
  String get contactDetails => 'संपर्क विवरण';

  @override
  String contactInfoFor(String name) {
    return '$name की संपर्क जानकारी';
  }

  @override
  String get phoneNotAvailable => 'फ़ोन उपलब्ध नहीं है';

  @override
  String get callNow => 'अभी कॉल करें';

  @override
  String get loginTagline => 'कश्मीर की स्थानीय सेवाएँ और व्यवसाय निर्देशिका';

  @override
  String get signInRegister => 'साइन इन / रजिस्टर';

  @override
  String get enterMobileToStart =>
      'शुरू करने के लिए अपना मोबाइल नंबर दर्ज करें';

  @override
  String get mobileNumber => 'मोबाइल नंबर';

  @override
  String get sendVerificationOtp => 'सत्यापन OTP भेजें';

  @override
  String get safeSecure => 'सुरक्षित और संरक्षित';

  @override
  String get byContinuing => 'जारी रखकर, आप KonnectKashmir की';

  @override
  String get andWord => 'और';

  @override
  String get errPhoneRequired => 'कृपया फ़ोन नंबर दर्ज करें';

  @override
  String get errPhoneInvalid => 'सही 10 अंकों का भारतीय मोबाइल नंबर दर्ज करें';

  @override
  String get errAuthFailed => 'प्रमाणीकरण विफल';

  @override
  String get errSendOtp => 'OTP भेजने में विफल';

  @override
  String get otpEnterComplete => 'कृपया पूरा 4 अंकों का OTP दर्ज करें';

  @override
  String get otpInvalid => 'अमान्य OTP';

  @override
  String get otpExpired => 'यह OTP समाप्त हो गया है। कृपया नया OTP मँगवाएँ।';

  @override
  String get otpResendFailed => 'OTP दोबारा भेजने में विफल';

  @override
  String get verifyYourPhone => 'अपना फ़ोन नंबर सत्यापित करें';

  @override
  String get otpVerification => 'OTP सत्यापन';

  @override
  String get otpCodeSentTo => 'इस नंबर पर भेजा गया 4 अंकों का कोड दर्ज करें';

  @override
  String get verifyAndProceed => 'सत्यापित करें और आगे बढ़ें';

  @override
  String get resendOtp => 'OTP दोबारा भेजें';

  @override
  String resendOtpIn(String seconds) {
    return '$seconds सेकंड में OTP दोबारा भेजें';
  }

  @override
  String get otpResent => 'OTP सफलतापूर्वक दोबारा भेजा गया';

  @override
  String get editBusinessTitle => 'व्यवसाय संपादित करें';

  @override
  String get listYourBusiness => 'अपना व्यवसाय जोड़ें';

  @override
  String get updateBusinessInfo => 'अपने व्यवसाय की जानकारी अपडेट करें';

  @override
  String get getBusinessListed => 'अपने व्यवसाय को KonnectKashmir पर जोड़ें';

  @override
  String get businessDetails => 'व्यवसाय का विवरण';

  @override
  String get businessName => 'व्यवसाय का नाम *';

  @override
  String get businessNameHint => 'जैसे, अहमद प्लंबिंग सर्विस';

  @override
  String get serviceCategoriesLabel => 'सेवा श्रेणियाँ * (अधिकतम 3 चुनें)';

  @override
  String get selectUpTo3 => 'अधिकतम 3 श्रेणियाँ चुनें';

  @override
  String get searchCategories => 'श्रेणियाँ खोजें...';

  @override
  String categoriesSelected(int count) {
    return '$count/3 श्रेणियाँ चुनी गईं';
  }

  @override
  String get districtLabel => 'ज़िला *';

  @override
  String get selectDistrict => 'ज़िला चुनें';

  @override
  String get localityLabel => 'इलाका *';

  @override
  String get selectLocality => 'इलाका चुनें';

  @override
  String get businessDescriptionOptional => 'व्यवसाय का विवरण (वैकल्पिक)';

  @override
  String get descriptionHint => 'ग्राहकों को अपनी सेवाओं के बारे में बताएँ...';

  @override
  String get contactInfo => 'संपर्क जानकारी';

  @override
  String get businessPhoneLabel => 'व्यवसाय का फ़ोन नंबर *';

  @override
  String get sameOrDifferent => 'वही या अलग';

  @override
  String get email => 'ईमेल';

  @override
  String get address => 'पता';

  @override
  String get shopOfficeAddress => 'दुकान/कार्यालय का पता';

  @override
  String get homeServiceAvailable => 'घर पर सेवा उपलब्ध';

  @override
  String get acceptOnlinePayment => 'ऑनलाइन भुगतान स्वीकार करें';

  @override
  String get listingReviewNote =>
      'आपकी लिस्टिंग की 24-48 घंटों में समीक्षा की जाएगी';

  @override
  String get submit => 'जमा करें';

  @override
  String get fieldRequired => 'यह फ़ील्ड आवश्यक है';

  @override
  String get pleaseSelectOption => 'कृपया एक विकल्प चुनें';

  @override
  String get selectAtLeastOneService => 'कृपया कम से कम एक सेवा चुनें';

  @override
  String get fillRequiredFields => 'कृपया सभी ज़रूरी फ़ील्ड भरें';

  @override
  String get networkCheckConnection =>
      'नेटवर्क त्रुटि। कृपया अपना कनेक्शन जाँचें।';

  @override
  String get successTitle => 'सफल';

  @override
  String get errorTitle => 'त्रुटि';

  @override
  String get ok => 'ठीक है';

  @override
  String get businessUpdatedMsg => 'आपका व्यवसाय सफलतापूर्वक अपडेट हो गया है!';

  @override
  String get businessSubmittedMsg =>
      'आपकी व्यवसाय लिस्टिंग समीक्षा के लिए जमा हो गई है!';

  @override
  String get yourBalance => 'आपका बैलेंस';

  @override
  String get watchAndEarn => 'देखें और कमाएँ';

  @override
  String get noAdsNow => 'अभी कोई विज्ञापन उपलब्ध नहीं';

  @override
  String get noAdsHint => 'क्रेडिट कमाने के नए तरीकों के लिए बाद में देखें।';

  @override
  String get sponsoredVideo => 'प्रायोजित वीडियो';

  @override
  String get watchBtn => 'देखें';

  @override
  String get txnContactUnlocked => 'संपर्क अनलॉक हुआ';

  @override
  String get txnVendorRevealed => 'विक्रेता का संपर्क दिखाया गया';

  @override
  String get txnWelcomeBonus => 'स्वागत बोनस';

  @override
  String get txnNewAccountReward => 'नए खाते का इनाम';

  @override
  String get txnReferralBonus => 'रेफ़रल बोनस';

  @override
  String get txnReferralReward => 'रेफ़रल क्रेडिट इनाम';

  @override
  String get txnCreditPurchase => 'क्रेडिट खरीद';

  @override
  String get txnCreditsAdded => 'क्रेडिट जुड़े';

  @override
  String get txnRefund => 'रिफ़ंड';

  @override
  String get txnCreditsRefunded => 'क्रेडिट वापस किए गए';

  @override
  String get txnAdReward => 'विज्ञापन इनाम';

  @override
  String get txnWatchedAd => 'विज्ञापन देखा';

  @override
  String get txnCreditsSpent => 'क्रेडिट खर्च हुए';

  @override
  String get txnCreditUsed => 'क्रेडिट इस्तेमाल हुआ';

  @override
  String get noTransactionsYet => 'अभी कोई लेन-देन नहीं';

  @override
  String get noTransactionsHint =>
      'आपके कमाए या खर्च किए क्रेडिट यहाँ दिखेंगे।';

  @override
  String get errNameRequired => 'कृपया अपना पूरा नाम दर्ज करें';

  @override
  String get errNameShort => 'नाम कम से कम 2 अक्षरों का होना चाहिए';

  @override
  String get errRequestTimeout =>
      'अनुरोध का समय समाप्त हो गया। कृपया फिर कोशिश करें।';

  @override
  String get completeYourProfile => 'अपनी प्रोफ़ाइल पूरी करें';

  @override
  String get enterNameToContinue =>
      'KonnectKashmir का उपयोग जारी रखने के लिए अपना नाम दर्ज करें';

  @override
  String get yourFullName => 'आपका पूरा नाम';

  @override
  String get enterFullName => 'अपना पूरा नाम दर्ज करें';

  @override
  String get visibleToVendors =>
      'जब आप विक्रेताओं से संपर्क करेंगे तब यह उन्हें दिखेगा';

  @override
  String get backToHome => 'होम पर वापस';

  @override
  String get ourOffice => 'हमारा कार्यालय';

  @override
  String get callUs => 'हमें कॉल करें';

  @override
  String get chatWithUsWhatsapp => 'व्हाट्सऐप पर हमसे चैट करें';

  @override
  String get businessHours => 'कार्य समय';

  @override
  String get mondaySaturday => 'सोमवार - शनिवार';

  @override
  String get sunday => 'रविवार';

  @override
  String get closed => 'बंद';

  @override
  String get categoryAll => 'सभी';

  @override
  String get navDeen => 'दीन';

  @override
  String get addCredit => 'क्रेडिट जोड़ें';

  @override
  String get deenPrayerTimes => 'नमाज़ के समय';

  @override
  String get prayerFajr => 'फ़ज्र';

  @override
  String get prayerDhuhr => 'ज़ुहर';

  @override
  String get prayerAsr => 'अस्र';

  @override
  String get prayerMaghrib => 'मग़रिब';

  @override
  String get prayerIsha => 'इशा';

  @override
  String get deenCurrentLocation => 'वर्तमान स्थान';

  @override
  String get deenLocating => 'आपका स्थान खोजा जा रहा है…';

  @override
  String deenNextPrayer(String name, String time) {
    return 'अगली: $name, $time में';
  }

  @override
  String get deenQibla => 'क़िब्ला';

  @override
  String deenQiblaAngle(String deg) {
    return 'क़िब्ला कोण: उत्तर से $deg°';
  }

  @override
  String deenQiblaFromNorth(String deg) {
    return 'क़िब्ला: उत्तर से $deg°';
  }

  @override
  String get audioNowPlaying => 'अभी चल रहा है';

  @override
  String get audioQueue => 'कतार';

  @override
  String get audioRead => 'पढ़ें';

  @override
  String get audioShuffle => 'शफ़ल';

  @override
  String get audioRepeat => 'यह सूरह दोहराएँ';

  @override
  String get audioPrevious => 'पिछला';

  @override
  String get audioNext => 'अगला';

  @override
  String get audioPlay => 'चलाएँ';

  @override
  String get audioPause => 'रोकें';

  @override
  String get deenQiblaAligned => 'आप क़िब्ले की ओर हैं';

  @override
  String get deenQiblaHint =>
      'फ़ोन को सीधा पकड़ें और तीर के क़िब्ले की ओर आने तक घुमाएँ।';

  @override
  String get deenCompassMissing =>
      'इस फ़ोन में कम्पास उपलब्ध नहीं है। ऊपर दिए कोण को कम्पास के साथ इस्तेमाल करें।';

  @override
  String get deenLocationOff =>
      'नमाज़ के समय और क़िब्ले की दिशा देखने के लिए लोकेशन चालू करें';

  @override
  String get deenLocationDenied =>
      'नमाज़ के समय और क़िब्ले की दिशा के लिए लोकेशन की अनुमति चाहिए';

  @override
  String get deenLocationBlocked => 'लोकेशन बंद है। ऐप सेटिंग्स से अनुमति दें।';

  @override
  String get deenAllowLocation => 'लोकेशन की अनुमति दें';

  @override
  String get deenOpenSettings => 'सेटिंग्स खोलें';

  @override
  String get deenQuran => 'क़ुरआन';

  @override
  String get deenAudio => 'ऑडियो';

  @override
  String get deenDuas => 'दुआएँ';

  @override
  String get deenIslamicAudio => 'इस्लामी ऑडियो';

  @override
  String get deenContinueReading => 'पढ़ना जारी रखें';

  @override
  String get deenStartReading => 'क़ुरआन पढ़ना शुरू करें';

  @override
  String deenLastRead(String surah, String verse) {
    return '$surah · आयत $verse';
  }

  @override
  String get deenSearchSurah => 'सूरह खोजें';

  @override
  String deenVerses(String count) {
    return '$count आयतें';
  }

  @override
  String get deenShowEarlier => 'पिछली आयतें दिखाएँ';

  @override
  String get deenReciter => 'क़ारी';

  @override
  String get deenAudioError => 'यह तिलावत नहीं चल सकी। इंटरनेट जाँचें।';

  @override
  String deenDuaSource(String source) {
    return 'स्रोत: $source';
  }

  @override
  String txnReference(String id) {
    return 'संदर्भ #$id';
  }

  @override
  String txnStatusIs(String status) {
    return 'स्थिति: $status';
  }

  @override
  String get prayerSettings => 'नमाज़ सेटिंग्स';

  @override
  String get madhhabAsr => 'मज़हब / अस्र की गणना';

  @override
  String get madhhabHanafi => 'हनफ़ी';

  @override
  String get madhhabShafi => 'शाफ़ई';

  @override
  String get madhhabMaliki => 'मालिकी';

  @override
  String get madhhabHanbali => 'हंबली';

  @override
  String get madhhabJafari => 'जाफ़री';

  @override
  String get calcMethod => 'गणना पद्धति';

  @override
  String get prayerSettingsInfo =>
      'मज़हब अस्र का समय तय करता है। गणना पद्धति खगोलीय गणना (फ़ज्र, इशा आदि) तय करती है।';

  @override
  String get prayerSettingsJafariNote =>
      'जाफ़री के लिए जाफ़री गणना पद्धति इस्तेमाल होती है।';

  @override
  String get doneLabel => 'हो गया';

  @override
  String get deenGreeting => 'अस्सलामु अलैकुम';

  @override
  String get deenQiblaTurnTo => 'क़िब्ले की ओर घूमें';

  @override
  String deenVerseN(String verse) {
    return 'आयत $verse';
  }

  @override
  String get deenContinue => 'जारी रखें';

  @override
  String get deleteAccount => 'अकाउंट हटाएँ';

  @override
  String get deleteAccountTitle => 'अपना अकाउंट हटाएँ?';

  @override
  String get deleteAccountMsg =>
      'इससे आपका अकाउंट, आपके व्यवसाय, लीड्स और क्रेडिट हमेशा के लिए हट जाएँगे। इसे वापस नहीं किया जा सकता।';

  @override
  String get deleteAccountFailed =>
      'अभी आपका अकाउंट नहीं हटाया जा सका। कृपया info@konnectkashmir.com पर ईमेल करें, हम इसे हटा देंगे।';

  @override
  String get filterLabel => 'फ़िल्टर';

  @override
  String get textSize => 'टेक्स्ट का आकार';

  @override
  String get deleteAccountEnterPhone =>
      'पुष्टि के लिए अपना रजिस्टर्ड फ़ोन नंबर दर्ज करें';

  @override
  String get deleteAccountDone =>
      'अकाउंट सफलतापूर्वक हटा दिया गया। आप कभी भी दोबारा साइन अप कर सकते हैं।';

  @override
  String get deleteAccountBadPhone =>
      'इस अकाउंट का 10 अंकों का फ़ोन नंबर दर्ज करें।';

  @override
  String get watchAdsTitle => 'क्रेडिट कमाने के लिए विज्ञापन देखें';

  @override
  String get watchAdsSubtitle =>
      'मुफ़्त क्रेडिट कमाने के लिए एक छोटा वीडियो देखें';

  @override
  String plusCredits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count क्रेडिट',
      one: '+1 क्रेडिट',
    );
    return '$_temp0';
  }

  @override
  String adsLeft(int count) {
    return '$count बाकी';
  }

  @override
  String creditsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count क्रेडिट',
      one: '1 क्रेडिट',
    );
    return '$_temp0';
  }

  @override
  String get findServices => 'सेवाएँ खोजें';

  @override
  String hiName(String name) {
    return 'नमस्ते, $name';
  }

  @override
  String get searchByNameOrService => 'नाम या सेवा से खोजें';

  @override
  String get searchMinChars => 'खोजने के लिए कम से कम 3 अक्षर लिखें';

  @override
  String get useMyLocation => 'मेरी वर्तमान लोकेशन उपयोग करें';

  @override
  String get findingLocation => 'लोकेशन खोजी जा रही है…';

  @override
  String get showInMap => 'मैप में दिखाएँ';

  @override
  String get replaceAddressTitle => 'पता बदलें?';

  @override
  String get replaceAddressBody =>
      'इससे आपका लिखा हुआ पता और मैप लोकेशन बदल जाएगा।';

  @override
  String get replaceLabel => 'बदलें';

  @override
  String get addressLocationOff => 'अपना पता भरने के लिए लोकेशन चालू करें';

  @override
  String get addressLocationDenied =>
      'अपना पता भरने के लिए लोकेशन की अनुमति चाहिए। इसे फ़ोन की सेटिंग में दें।';

  @override
  String get addressNotFound =>
      'इस जगह का पता नहीं मिला। मैप पिन सेव हो गया है, कृपया पता खुद लिखें।';

  @override
  String get couldntOpenMap => 'Google Maps नहीं खुल सका';

  @override
  String get filterVerifiedOnly => 'केवल सत्यापित';

  @override
  String get filterSaved => 'सहेजे हुए';

  @override
  String creditsEarned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count क्रेडिट मिले!',
      one: '+1 क्रेडिट मिला!',
    );
    return '$_temp0';
  }

  @override
  String creditsEarnedBalance(int count, int balance) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count क्रेडिट मिले! अब आपके पास $balance क्रेडिट हैं।',
      one: '+1 क्रेडिट मिला! अब आपके पास $balance क्रेडिट हैं।',
    );
    return '$_temp0';
  }

  @override
  String get couldntAddCredits => 'क्रेडिट नहीं जुड़ सके। फिर से कोशिश करें।';

  @override
  String callingPhone(String phone) {
    return '+91 $phone पर कॉल हो रही है…';
  }

  @override
  String get creditUnlocksOne => '1 क्रेडिट से 1 प्रदाता का संपर्क खुलता है।';

  @override
  String adRewardProgress(int reward, int watched, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      reward,
      locale: localeName,
      other: '+$reward क्रेडिट',
      one: '+1 क्रेडिट',
    );
    return '$_temp0 · $watched/$max देखे';
  }

  @override
  String creditsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count क्रेडिट जुड़ गए!',
      one: '+1 क्रेडिट जुड़ गया!',
    );
    return '$_temp0';
  }

  @override
  String get seeMore => 'और देखें';

  @override
  String get seeLess => 'कम देखें';

  @override
  String get sameAsBusinessNumber => 'व्यवसाय नंबर जैसा ही';

  @override
  String get prayerAlarms => 'नमाज़ अलार्म';

  @override
  String get prayerAlarmsMaster => 'नमाज़ के वक़्त बीप';

  @override
  String prayerAlarmNotifTitle(String prayer) {
    return '$prayer का वक़्त';
  }

  @override
  String prayerAlarmNotifBody(String prayer) {
    return '$prayer की नमाज़ का वक़्त हो गया है।';
  }

  @override
  String prayerAlarmNotifEndsTomorrow(String prayer) {
    return 'नमाज़ अलार्म कल खत्म हो जाएंगे: इन्हें चालू रखने के लिए ऐप खोलें। $prayer की नमाज़ का वक़्त हो गया है।';
  }

  @override
  String prayerAlarmNotifEndsToday(String prayer) {
    return 'नमाज़ अलार्म आज खत्म हो जाएंगे: इन्हें चालू रखने के लिए ऐप खोलें। $prayer की नमाज़ का वक़्त हो गया है।';
  }

  @override
  String get prayerAlarmNotifLastTitle => 'नमाज़ अलार्म खत्म हो गए';

  @override
  String prayerAlarmNotifLastBody(String prayer) {
    return 'जारी रखने के लिए Konnect Kashmir खोलें: अब आपको नमाज़ की सूचनाएं नहीं मिलेंगी। $prayer की नमाज़ का वक़्त हो गया है।';
  }

  @override
  String get prayerAlarmNotifBlocked =>
      'Konnect Kashmir के लिए नोटिफ़िकेशन बंद हैं, इसलिए अलार्म नहीं बज सकते।';

  @override
  String get prayerAlarmAllowNotifications => 'नोटिफ़िकेशन की अनुमति दें';

  @override
  String get prayerAlarmOpenSettings => 'सेटिंग्स खोलें';

  @override
  String get prayerAlarmExactOff =>
      'सटीक अलार्म की अनुमति बंद है, इसलिए जब तक आप अनुमति नहीं देते, नमाज़ अलार्म शायद न बजें।';

  @override
  String get prayerAlarmAllowExact => 'सटीक अलार्म की अनुमति दें';

  @override
  String get prayerAlarmNoLocation =>
      'एक बार लोकेशन की अनुमति दें ताकि आपकी जगह के हिसाब से नमाज़ के वक़्त निकाले जा सकें।';

  @override
  String get prayerAlarmNoTimes =>
      'नमाज़ के वक़्त अभी लोड नहीं हो सके। इंटरनेट से जुड़कर फिर कोशिश करें।';

  @override
  String get prayerAlarmNoRoom =>
      'इस फ़ोन में और अलार्म के लिए जगह नहीं बची है।';

  @override
  String get prayerAlarmFooter =>
      'बीप आपके फ़ोन की आवाज़, साइलेंट मोड और डू नॉट डिस्टर्ब सेटिंग्स का पालन करती है।';

  @override
  String get prayerAlarmRefresh => 'अलार्म ताज़ा करें';

  @override
  String get prayerAlarmFailed =>
      'कुछ अलार्म सेट नहीं हो सके। “अलार्म ताज़ा करें” दबाकर देखें।';

  @override
  String get shareBusiness => 'शेयर करें';

  @override
  String shareBusinessIntro(String name) {
    return 'Konnect Kashmir पर $name देखें';
  }

  @override
  String shareBusinessCategory(String value) {
    return 'श्रेणी: $value';
  }

  @override
  String shareBusinessAddress(String value) {
    return 'पता: $value';
  }

  @override
  String shareBusinessArea(String value) {
    return 'इलाका: $value';
  }

  @override
  String shareBusinessPhone(String value) {
    return 'फ़ोन: $value';
  }

  @override
  String shareBusinessLink(String url) {
    return 'विवरण देखें: $url';
  }

  @override
  String get shareBusinessFailed =>
      'शेयर विंडो नहीं खुल सकी। कृपया फिर कोशिश करें।';

  @override
  String get sharedBusinessTitle => 'आपके साथ शेयर किया गया';

  @override
  String get sharedBusinessMissing => 'यह बिज़नेस अब उपलब्ध नहीं है।';

  @override
  String get detailsAbout => 'परिचय';

  @override
  String get detailsServices => 'सेवाएँ';

  @override
  String get detailsWorkingHours => 'कार्य समय';

  @override
  String get detailsPriceRange => 'कीमत सीमा';

  @override
  String get detailsExperience => 'अनुभव';

  @override
  String get detailsContactLocation => 'संपर्क और पता';

  @override
  String get detailsPhone => 'फ़ोन';

  @override
  String get detailsAddress => 'पता';

  @override
  String get detailsArea => 'इलाका';

  @override
  String get detailsDirections => 'दिशा-निर्देश';

  @override
  String get detailsLocked =>
      'फ़ोन नंबर और पूरा पता देखने के लिए इस बिज़नेस का संपर्क अनलॉक करें।';

  @override
  String get detailsReviews => 'रिव्यू';

  @override
  String get detailsNoReviews => 'अभी कोई रिव्यू नहीं';

  @override
  String detailsReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count रिव्यू',
      one: '1 रिव्यू',
    );
    return '$_temp0';
  }

  @override
  String detailsShowAllReviews(int count) {
    return 'सभी $count रिव्यू देखें';
  }

  @override
  String get detailsShowFewerReviews => 'कम दिखाएँ';

  @override
  String get detailsReport => 'इस बिज़नेस की शिकायत करें';

  @override
  String get detailsNotFound => 'यह बिज़नेस अब उपलब्ध नहीं है।';

  @override
  String detailsPhotoLabel(int n, int total) {
    return 'फ़ोटो $n / $total';
  }

  @override
  String get detailsVerified => 'सत्यापित';

  @override
  String get prayerAlarmExactDialogTitle => 'सटीक अलार्म की अनुमति दें';

  @override
  String get prayerAlarmExactDialogBody =>
      'ठीक नमाज़ के वक़्त पर बजने के लिए Android को सटीक अलार्म की आपकी अनुमति चाहिए। इसके बिना नमाज़ अलार्म देर से बज सकते हैं या बज ही नहीं सकते।\n\n“अनुमति दें” दबाएँ, फिर अगली स्क्रीन पर Konnect Kashmir को चालू करें।';

  @override
  String get prayerAlarmGrantPermission => 'अनुमति दें';

  @override
  String get prayerAlarmExactStillNeeded =>
      'नमाज़ अलार्म ठीक वक़्त पर बजें, इसके लिए सटीक अलार्म की अनुमति अभी भी चाहिए।';

  @override
  String get prayerAlarmWarningTooltip => 'नमाज़ अलार्म को अनुमति चाहिए';

  @override
  String get prayerAlarmNotifDialogTitle => 'नोटिफ़िकेशन की अनुमति दें';

  @override
  String get prayerAlarmNotifDialogBody =>
      '“सेटिंग्स खोलें” दबाएँ, फिर नोटिफ़िकेशन (और आवाज़) चालू करें।';

  @override
  String get prayerAlarmNotSetTooltip => 'नमाज़ अलार्म सेट नहीं हो सके';

  @override
  String get prayerAlarmNotifBlockedAndroid =>
      'Konnect Kashmir के “Prayer alarms” नोटिफ़िकेशन बंद या मौन हैं, इसलिए बीप नहीं बज सकती।';

  @override
  String get prayerAlarmNotifDialogBodyAndroid =>
      '“सेटिंग्स खोलें” दबाएँ, फिर नोटिफ़िकेशन में “Prayer alarms” चालू करें।';

  @override
  String get blockedTitle => 'खाता ब्लॉक है';

  @override
  String get blockedBody =>
      'दुरुपयोग या नीति के उल्लंघन के कारण आपका खाता ब्लॉक कर दिया गया है।';

  @override
  String blockedReason(String reason) {
    return 'कारण: $reason';
  }

  @override
  String get blockedContactHelp =>
      'अगर आपको लगता है कि यह गलती है, तो कृपया सहायता से संपर्क करें।';

  @override
  String get blockedContactButton => 'सहायता से संपर्क करें';

  @override
  String get deenWeather => 'मौसम';

  @override
  String weatherFeelsLike(String temp) {
    return 'महसूस होता है $temp';
  }

  @override
  String get weatherHumidity => 'नमी';

  @override
  String get weatherWind => 'हवा';

  @override
  String weatherWindValue(String speed) {
    return '$speed किमी/घंटा';
  }

  @override
  String get weatherSunrise => 'सूर्योदय';

  @override
  String get weatherSunset => 'सूर्यास्त';

  @override
  String get weatherClear => 'साफ़ आसमान';

  @override
  String get weatherPartlyCloudy => 'आंशिक बादल';

  @override
  String get weatherCloudy => 'बादल छाए';

  @override
  String get weatherDrizzle => 'बूंदाबांदी';

  @override
  String get weatherRain => 'बारिश';

  @override
  String get weatherThunderstorm => 'गरज के साथ बारिश';

  @override
  String get weatherSnow => 'बर्फ़बारी';

  @override
  String get weatherFog => 'कोहरा';

  @override
  String get weatherHaze => 'धुंध';

  @override
  String get weatherDust => 'धूल';

  @override
  String get weatherStorm => 'तेज़ हवाएं';

  @override
  String get signInToContinue => 'जारी रखने के लिए कृपया साइन इन करें';

  @override
  String get weatherCreditMet => 'डेटा: MET Norway';

  @override
  String get businessPhotos => 'व्यवसाय की फ़ोटो';

  @override
  String get optionalTag => 'वैकल्पिक';

  @override
  String photosSubtitle(int max) {
    return 'अपने व्यवसाय को दिखाने के लिए $max तक फ़ोटो जोड़ें';
  }

  @override
  String photosCount(int count, int max) {
    return 'फ़ोटो ($count/$max)';
  }

  @override
  String get addPhotos => 'फ़ोटो जोड़ें';

  @override
  String photosLimitReached(int max) {
    return 'आप $max फ़ोटो की सीमा तक पहुँच गए हैं। नई फ़ोटो जोड़ने के लिए पहले एक हटाएँ।';
  }

  @override
  String get photosUploadedOnSubmit => 'आपकी फ़ोटो सबमिट करते समय अपलोड होंगी।';

  @override
  String get movePhotoEarlier => 'पहले करें';

  @override
  String get movePhotoLater => 'बाद में करें';

  @override
  String get deletePhoto => 'फ़ोटो हटाएँ';

  @override
  String get deletePhotoTitle => 'यह फ़ोटो हटाएँ?';

  @override
  String get deletePhotoBody => 'यह सभी के लिए आपके व्यवसाय से हटा दी जाएगी।';

  @override
  String photoCompressed(String name, int before, int after) {
    return 'कंप्रेस हुई: $name: $before KB -> $after KB';
  }

  @override
  String photoCompressedMore(int count) {
    return '+$count और';
  }

  @override
  String photosNotAddedLimit(int count, int max) {
    return '$count फ़ोटो नहीं जोड़ी गईं। एक व्यवसाय में अधिकतम $max फ़ोटो हो सकती हैं।';
  }

  @override
  String photoTooLarge(String name, int mb) {
    return '$name $mb MB से बड़ी है, इसलिए नहीं जोड़ी गई।';
  }

  @override
  String photoUnsupported(String name) {
    return '$name JPG, PNG या WEBP फ़ोटो नहीं है, इसलिए नहीं जोड़ी गई।';
  }

  @override
  String photoUnreadable(String name) {
    return '$name पढ़ी नहीं जा सकी, इसलिए नहीं जोड़ी गई।';
  }

  @override
  String photosSkipped(int count, int mb) {
    return '$count फ़ोटो नहीं जोड़ी गईं। केवल $mb MB तक की JPG, PNG या WEBP फ़ाइलें जोड़ी जा सकती हैं।';
  }

  @override
  String photosUploadFailed(int count) {
    return '$count फ़ोटो अपलोड नहीं हो सकीं। इंटरनेट जाँचकर फिर कोशिश करें।';
  }

  @override
  String get photoDeleteFailed =>
      'फ़ोटो हटाई नहीं जा सकी। इंटरनेट जाँचकर फिर कोशिश करें।';

  @override
  String get photoMoveFailed =>
      'नया क्रम सहेजा नहीं जा सका। इंटरनेट जाँचकर फिर कोशिश करें।';

  @override
  String get photosLoadFailed => 'आपकी फ़ोटो लोड नहीं हो सकीं। इंटरनेट जाँचें।';

  @override
  String businessSubmittedPhotosFailed(int count) {
    return '$count फ़ोटो अपलोड नहीं हो सकीं। उन्हें दोबारा जोड़ने के लिए व्यवसाय संपादित करें खोलें।';
  }

  @override
  String get noPhotosTitle => 'कोई फ़ोटो उपलब्ध नहीं';

  @override
  String get noPhotosSubtitle => 'व्यवसाय की फ़ोटो यहाँ दिखाई देंगी';

  @override
  String get photoUnderReview => 'समीक्षा में';

  @override
  String get photoNotApproved => 'स्वीकृत नहीं';

  @override
  String photoNotApprovedReason(String reason) {
    return 'स्वीकृत नहीं: $reason';
  }

  @override
  String get photosShownAfterReview =>
      'फ़ोटो एडमिन की समीक्षा के बाद दिखाई जाती हैं।';

  @override
  String get photoReasonTitle => 'यह फ़ोटो स्वीकृत क्यों नहीं हुई';

  @override
  String get notificationsTitle => 'सूचनाएँ';

  @override
  String notificationsUnread(int count) {
    return '$count अपठित';
  }

  @override
  String get markAllRead => 'सभी को पढ़ा हुआ चिह्नित करें';

  @override
  String get noNotificationsYet => 'अभी कोई सूचना नहीं';

  @override
  String get noNotificationsBody =>
      'आपके व्यवसाय में कुछ बदलने पर यहाँ दिखेगा।';

  @override
  String get deenGreetingLine => 'अस्सलामु अलैकुम,';

  @override
  String get deenBlessing => 'अल्लाह आपके आमाल क़बूल फ़रमाए।';

  @override
  String get deenQiblaDirection => 'क़िब्ले की दिशा';

  @override
  String get deenFromNorth => 'उत्तर से';

  @override
  String get deenReadQuran => 'क़ुरआन पढ़ें';

  @override
  String get deenCloserToAllah => 'अल्लाह के और क़रीब आएँ';

  @override
  String get weatherNextDays => 'आने वाले दिन';

  @override
  String get weatherTomorrow => 'कल';

  @override
  String get weatherNoForecast =>
      'आने वाले दिनों का पूर्वानुमान अभी उपलब्ध नहीं है। कृपया थोड़ी देर बाद फिर कोशिश करें।';

  @override
  String weatherHighLow(String high, String low) {
    return 'अधिकतम $high, न्यूनतम $low';
  }

  @override
  String weatherRainAmount(String mm) {
    return '$mm मिमी';
  }

  @override
  String get homeProvidersTitle => 'स्थानीय सेवा प्रदाता';

  @override
  String get viewAll => 'सभी देखें';

  @override
  String get viewLess => 'कम देखें';

  @override
  String get homeProvidersSubtitle => 'लोकप्रिय स्थानीय सेवा प्रदाता';

  @override
  String deliveringAround(String place) {
    return '$place के आसपास डिलीवरी';
  }

  @override
  String get gettingStartedTitle => 'शुरू करना आसान है';

  @override
  String get stepDiscover => 'खोजें';

  @override
  String get stepDiscoverHint => 'सेवा चुनें';

  @override
  String get stepCompare => 'तुलना करें';

  @override
  String get stepCompareHint => 'स्थानीय विशेषज्ञ देखें';

  @override
  String get stepConnect => 'संपर्क करें';

  @override
  String get stepConnectHint => 'सीधे संपर्क करें';

  @override
  String get bizAllLeads => 'सभी लीड';

  @override
  String get bizLast7Days => 'पिछले 7 दिन';

  @override
  String get bizNotOpened => 'नहीं खोली गईं';

  @override
  String get bizNotOpenedStat => 'नहीं खोली गईं';

  @override
  String get bizOpened => 'खोली गईं';

  @override
  String get bizNotLive =>
      'अभी लाइव नहीं है। मंज़ूरी के बाद ग्राहक इसे देख सकेंगे।';

  @override
  String get bizLatestLeads => 'नवीनतम लीड';

  @override
  String bizSeeAll(int count) {
    return 'सभी देखें ($count)';
  }

  @override
  String get bizAllBusinesses =>
      'कुछ लीड यह नहीं बतातीं कि वे किस व्यवसाय के लिए हैं, इसलिए वे हर व्यवसाय में दिखती हैं।';

  @override
  String bizLowCredits(int credits, int count) {
    return 'आपके पास $credits क्रेडिट हैं। अभी तक न खोली गई लीड: $count।';
  }

  @override
  String get bizLeadsFailed => 'आपकी लीड लोड नहीं हो सकीं।';

  @override
  String get bizNoneHere => 'यहाँ कोई लीड नहीं है।';

  @override
  String categorySearchHint(String category) {
    return '$category में खोजें';
  }

  @override
  String categoryEmptyTitle(String category) {
    return 'अभी कोई $category प्रदाता नहीं है';
  }

  @override
  String get categoryEmptyHint => 'नए प्रदाता जुड़ते ही यहाँ दिखेंगे।';

  @override
  String get forceUpdateMessage => 'ऐप इस्तेमाल करने के लिए अपडेट करें';

  @override
  String get forceUpdateButton => 'अपडेट करें';
}
