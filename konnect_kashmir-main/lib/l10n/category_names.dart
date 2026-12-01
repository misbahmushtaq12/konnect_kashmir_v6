import 'package:flutter/widgets.dart';

import '../services/category_catalog.dart';
import '../services/category_groups.dart';

/// Hindi / Urdu names for the service categories, keyed by slug: [hindi, urdu].
/// English comes from the category data itself, so unknown slugs fall back to it.
const Map<String, List<String>> _categoryNames = {
  'home_services': ['घरेलू सेवाएँ', 'گھریلو خدمات'],
  'electrician': ['इलेक्ट्रीशियन', 'الیکٹریشن'],
  'plumber': ['प्लंबर', 'پلمبر'],
  'carpenter': ['बढ़ई', 'بڑھئی'],
  'painter': ['पेंटर', 'پینٹر'],
  'mason_dasil': ['राजमिस्त्री (दासिल)', 'معمار (دسِل)'],
  'labour': ['मज़दूर / हेल्पर', 'مزدور / ہیلپر'],
  'gardener': ['माली', 'مالی'],
  'tailor': ['दर्ज़ी', 'درزی'],
  'cleaner': ['सफ़ाई', 'صفائی'],
  'home_tutor': ['ट्यूटर', 'ٹیوٹرز'],
  'professional_instructor': ['पेशेवर प्रशिक्षक', 'پیشہ ور انسٹرکٹرز'],
  'education_consultant': ['शिक्षा', 'تعلیم'],
  'pharmacy': ['स्वास्थ्य और दवाइयाँ', 'صحت اور ادویات'],
  'psychiatrist_therapist': ['मनोचिकित्सक / थेरेपिस्ट', 'ماہرِ نفسیات / تھراپسٹ'],
  'physiotherapist': ['फ़िज़ियो', 'فزیو'],
  'laptop_mobile_repair': ['लैपटॉप / मोबाइल मरम्मत', 'لیپ ٹاپ / موبائل مرمت'],
  'appliance_repair': ['उपकरण मरम्मत', 'آلات کی مرمت'],
  'laundry': ['लॉन्ड्री', 'لانڈری'],
  'food_beverages': ['खान-पान', 'کھانا پینا'],
  'mechanic': ['मैकेनिक', 'مکینک'],
  'driver': ['ड्राइवर', 'ڈرائیور'],
  'car_rental': ['कार किराया', 'کار کرایہ'],
  'car_detailing': ['कार वॉश / डिटेलिंग', 'کار واش / ڈیٹیلنگ'],
  'Furniture & Fixture': ['फ़र्नीचर', 'فرنیچر'],
  'architect': ['आर्किटेक्ट और इंजीनियर', 'آرکیٹیکٹ اور انجینئرز'],
  'lawyer': ['वकील', 'وکیل'],
  'chartered_accountant': ['सीए और अकाउंटिंग', 'سی اے اور اکاؤنٹنگ'],
  'property_dealer': ['प्रॉपर्टी डीलर', 'پراپرٹی ڈیلرز'],
  'buliders_developers': ['बिल्डर और डेवलपर', 'بلڈرز اور ڈویلپرز'],
  'insurance_agent': ['बीमा एजेंट / ब्रोकर', 'انشورنس ایجنٹ / بروکر'],
  'designer': ['डिजिटल / ऑनलाइन सेवाएँ', 'ڈیجیٹل / آن لائن خدمات'],
  'web_mobile': ['वेब / मोबाइल डेवलपमेंट', 'ویب / موبائل ڈویلپمنٹ'],
  'kashmiri_art_artisans': ['कश्मीरी कला और कारीगर', 'کشمیری فن اور کاریگر'],
  'copperware': ['तांबे के बर्तन', 'تانبے کے برتن'],
  'steel_iron_works': ['स्टील और लोहे का काम', 'اسٹیل اور لوہے کا کام'],
  'Transport_cargo': ['परिवहन और कार्गो', 'ٹرانسپورٹ اور کارگو'],
  'courier_cargo_services': ['मूवर्स और पैकर्स', 'موورز اور پیکرز'],
  'wedding': ['शादी की सेवाएँ', 'شادی کی خدمات'],
  'middleman_manzimyor': ['बिचौलिया (मंज़िमयोर)', 'ثالث (منزِمیور)'],
  'photography': ['फ़ोटोग्राफ़ी', 'فوٹوگرافی'],
  'tent': ['टेंट और इवेंट', 'ٹینٹ اور ایونٹس'],
  'catering': ['कैटरिंग', 'کیٹرنگ'],
  'bakery': ['बेकरी', 'بیکری'],
  'mehndi_artist': ['मेहंदी', 'مہندی'],
  'makeup_artist': ['मेकअप', 'میک اپ'],
  'custom_gifting': ['कस्टम गिफ़्टिंग', 'کسٹم گفٹنگ'],
  'tour_travels': ['टूर और ट्रैवल्स', 'ٹور اینڈ ٹریولز'],
  'hijama': ['हिजामा', 'حجامہ'],
  'advertisement_hoardings': ['विज्ञापन और होर्डिंग', 'اشتہارات اور ہورڈنگز'],
  'hajj_umrah': ['हज और उमरा', 'حج اور عمرہ'],
  'pet_care': ['पालतू जानवरों की देखभाल', 'پالتو جانوروں کی دیکھ بھال'],
  'cctv_security': ['सीसीटीवी', 'سی سی ٹی وی'],
  'solar_installer': ['सोलर', 'سولر'],
  'scrap_dealer': ['कबाड़ी', 'کباڑی'],
  'sales_marketing': ['सेल्स और मार्केटिंग', 'سیلز اور مارکیٹنگ'],
  'musician': ['संगीत और कला', 'موسیقی اور فنون'],
  // Added on the website later (pinned Instagram Shops, shopping, health, food...).
  'instagram-shops': ['इंस्टाग्राम शॉप्स', 'انسٹاگرام شاپس'],
  'books_stationary': ['किताबें और स्टेशनरी', 'کتابیں اور اسٹیشنری'],
  'flooring_and_furnishing': ['फ़्लोरिंग और फ़र्निशिंग', 'فلورنگ اور فرنشنگ'],
  'hotels_guest_houses': ['होटल और गेस्ट हाउस', 'ہوٹل اور گیسٹ ہاؤسز'],
  'auto_e_rickshaw': ['ऑटो और ई-रिक्शा', 'آٹو اور ای رکشہ'],
  'training_fitness': ['ट्रेनिंग और फ़िटनेस', 'ٹریننگ اور فٹنس'],
  'agriculture_farming': ['कृषि और खेती', 'زراعت اور کاشتکاری'],
  'labs_diagnostics': ['लैब और डायग्नोस्टिक्स', 'لیبز اور ڈائیگنوسٹکس'],
  'building_material': ['निर्माण सामग्री', 'تعمیراتی سامان'],
  'car_bike': ['कार और बाइक', 'کار اور بائیک'],
  'mens-clothing': ['पुरुषों के कपड़े', 'مردانہ کپڑے'],
  'womens-clothing': ['महिलाओं के कपड़े', 'زنانہ کپڑے'],
  'shoes': ['जूते', 'جوتے'],
  'kidswear': ['बच्चों के कपड़े', 'بچوں کے کپڑے'],
  'clinics': ['क्लिनिक', 'کلینکس'],
  'heating-hamams': ['हीटिंग और हमाम', 'ہیٹنگ اور حمام'],
  'interior-designers': ['इंटीरियर डिज़ाइनर', 'انٹیریئر ڈیزائنرز'],
  'grocery': ['किराना', 'گروسری'],
  'beverages': ['पेय पदार्थ', 'مشروبات'],
  'food-items': ['खाद्य पदार्थ', 'اشیائے خوردونوش'],
  'jobseekers': ['नौकरी चाहने वाले', 'ملازمت کے متلاشی'],
  'other': ['अन्य', 'دیگر'],
};

/// Hindi / Urdu names of the category groups: [hindi, urdu].
const Map<CategoryGroup, List<String>> _groupNames = {
  CategoryGroup.featured: ['विशेष', 'نمایاں'],
  CategoryGroup.homeRepair: ['घर और मरम्मत', 'گھر اور مرمت'],
  CategoryGroup.healthEducation: ['स्वास्थ्य और शिक्षा', 'صحت اور تعلیم'],
  CategoryGroup.foodGrocery: ['खान-पान और किराना', 'کھانا اور گروسری'],
  CategoryGroup.fashionShopping: ['फ़ैशन और शॉपिंग', 'فیشن اور خریداری'],
  CategoryGroup.businessProfessional: ['व्यापार और पेशेवर', 'کاروبار اور پیشہ ورانہ'],
  CategoryGroup.eventsTravel: ['इवेंट और यात्रा', 'تقریبات اور سفر'],
  CategoryGroup.moreServices: ['अन्य सेवाएँ', 'مزید خدمات'],
  CategoryGroup.other: ['अन्य', 'دیگر'],
};

/// Name of a category group in the current app language.
String categoryGroupName(BuildContext context, CategoryGroup group) {
  final code = Localizations.localeOf(context).languageCode;
  if (code == 'en') return group.label;
  final names = _groupNames[group];
  if (names == null) return group.label;
  return code == 'hi' ? names[0] : names[1];
}

/// The name of a group of the backend's catalog in the current app language:
/// the backend's, or the app's own where the backend has no translation.
String catalogGroupName(BuildContext context, CatalogGroup group) {
  final code = Localizations.localeOf(context).languageCode;
  if (code == 'en') return group.nameEn;
  final sent = _translation(
      {'name_en': group.nameEn, 'name_hi': group.nameHi, 'name_ur': group.nameUr},
      code);
  if (sent != null) return sent;
  final known = group.isFeatured
      ? CategoryGroup.featured
      : CategoryGroup.fromKey(group.id);
  // (An unknown key reads as "Other": only the app's name for this very group.)
  return group.isFeatured || known.key == group.id
      ? categoryGroupName(context, known)
      : group.nameEn;
}

/// The backend's own Hindi or Urdu name in [data], or null where it has none
/// (it then repeats the English one).
String? _translation(Map<dynamic, dynamic>? data, String code) {
  if (data == null || (code != 'hi' && code != 'ur')) return null;
  final sent = data['name_$code']?.toString().trim();
  if (sent == null || sent.isEmpty) return null;
  final english = (data['name_en'] ?? data['name'])?.toString().trim();
  return sent == english ? null : sent;
}

/// Category name in the current app language. English is the data's own name
/// ([fallback]). In Hindi or Urdu: the backend's translation when [data] (the
/// category as the catalog sent it) has a real one, else the app's own, else
/// the English name.
String categoryName(BuildContext context, String? slug, String fallback,
    {Map<dynamic, dynamic>? data}) {
  final code = Localizations.localeOf(context).languageCode;
  if (code == 'en') return fallback;
  final sent = _translation(data, code);
  if (sent != null) return sent;
  final names = _categoryNames[slug];
  if (names == null) return fallback;
  return code == 'hi' ? names[0] : names[1];
}
