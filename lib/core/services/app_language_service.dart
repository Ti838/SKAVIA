import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Central reactive language localization service for SKAVIA.
/// Supports instant bilingual switching between English ('en') and Bengali ('bn')
/// with persistent local preference storage.
class AppLanguageService {
  static final AppLanguageService _instance = AppLanguageService._internal();
  factory AppLanguageService() => _instance;
  AppLanguageService._internal();

  /// Reactive notifier holding currently active language code ('en' or 'bn')
  static final ValueNotifier<String> localeNotifier = ValueNotifier<String>(
    'en',
  );

  static SharedPreferences? _prefs;

  static bool get isBengali => localeNotifier.value == 'bn';

  static Future<void> init({SharedPreferences? prefs}) async {
    try {
      _prefs = prefs ?? await SharedPreferences.getInstance();
      final saved = _prefs?.getString(AppConstants.languageStorageKey);
      if (saved == 'en' || saved == 'bn') {
        localeNotifier.value = saved!;
      }
    } catch (_) {}
  }

  static Future<void> _persist(String code) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await prefs.setString(AppConstants.languageStorageKey, code);
    } catch (_) {}
  }

  static void toggleLanguage() {
    setLanguage(isBengali ? 'en' : 'bn');
  }

  static void setLanguage(String code) {
    if (code == 'en' || code == 'bn') {
      localeNotifier.value = code;
      _persist(code);
    }
  }

  /// Bilingual translation dictionary
  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'app_name': 'SKAVIA',
      'super_admin': 'Super Admin',
      'company_admin': 'Company Admin',
      'branch_manager': 'Branch Manager',
      'worker': 'Worker',
      'individual_customer': 'Individual Customer',
      'business_client': 'Business Client',
      'organization': 'Organization',
      'client_mode': 'Client Mode',
      'worker_mode': 'Worker Mode',
      'enterprise_mode': 'Business Mode',
      'client': 'Client',
      'business': 'Business',
      'switch_mode': 'Switch Account Mode',
      'specialist_worker': 'Specialist / Worker',
      'hello': 'Hello',
      'welcome_subtitle': 'Verified on-demand services in',
      'worker_hub_title': 'Worker & Client Hub',
      'worker_hub_subtitle': 'Manage shifts, live requests & earnings',
      'search_hint': 'Search services, skills, or people...',
      'radar_title': 'Radar',
      'pros_active': 'Pros Active',
      'min_arrival': 'min arrival',
      'expand_radar': 'Radar',
      'book_service': 'Book Service',
      'post_job': 'Post Job',
      'earn_shifts': 'Earn / Shifts',
      'skavia_ai': 'SKAVIA AI',
      'skavia_ai_badge': 'SKAVIA AI',
      'skavia_ai_desc':
          'Proprietary AI diagnostics & instant project estimation',
      'active_service': 'Live Service in Progress',
      'view_otp': 'View Job OTP',
      'verified_shield': 'SKAVIA Verified Shield',
      'escrow_active': 'Escrow Protection Active',
      'featured_services': 'Featured Services',
      'popular_services': 'Popular Services',
      'featured_specialists': 'Featured Specialists',
      'see_all': 'See All',
      'electrical_title': 'Electrical Repair & Wiring',
      'electrical_desc': 'Certified Master Electricians',
      'ac_title': 'HVAC & AC Maintenance',
      'ac_desc': 'Gas Refill, Servicing & Repair',
      'plumbing_title': 'Sanitary & Plumbing',
      'plumbing_desc': 'Pipe Fitting & Water Systems',
      'carpentry_title': 'Civil & Carpentry',
      'carpentry_desc': 'Furniture, Door Locks & Woodcraft',
      'turnkey_title': 'Fitting out an office or shop?',
      'turnkey_desc': 'Get one team, with one leader, for the whole job.',
      'nid_verified': 'NID checks',
      'escrow_protected': 'Payment held',
      'helpline': 'Get help',
      'earnings': 'Earnings',
      'completed_jobs': 'Completed',
      'available_jobs': 'Available for Jobs in',
      'offline': 'Currently Offline',
      'incoming_requests': 'Incoming Job Requests',
      'no_requests': 'No pending job requests',
      'radar_active':
          'We will tell you as soon as someone nearby asks for you.',
      'review': 'Review',
      'profile': 'Profile',
      'messages': 'Messages',
      'services': 'Services',
      'home': 'Home',
      'saved_addresses': 'Saved Addresses',
      'my_bookings': 'My Bookings & Invoices',
      'turnkey_projects': 'Business projects',
      'trade_skills': 'Skills & Trade Certificates',
      'payout_account': 'Payout Account (bKash / Nagad)',
      'switch_to_worker': 'Switch to Worker Mode',
      'language': 'Language / ভাষা',
      'change_photo': 'Change Profile Photo',
      'edit_profile': 'Edit Personal Info',
      'delete_account': 'Delete Account',
      'logout': 'Sign Out of Account',
      'select_location': 'Select Service Location',
      'detect_gps': 'Detect Real GPS Location',
      'dhaka_zones': 'Dhaka Operating Zones',
      'quick_booking': 'Quick Booking',
      'starting_rate': 'Starting Rate',
      'book_now': 'Book Now',
      'dismiss': 'Dismiss',
      'cancel': 'Cancel',
      'confirm': 'Confirm',
      'live_job_feed': 'Live Job Feed',
      'browse_jobs': 'Browse Jobs',
      'open_jobs': 'Open Opportunities',
      'projects': 'Projects',
      'services_and_categories': 'Services & Categories',
      'all_services': 'All Services',
      'available_services': 'Available Services',
      'reset_filter': 'Reset Filter',
      'browse_by_trade': 'Browse by Trade Specialization',
      'search_service_hint': 'Search service or keyword...',
      'request_service': 'Request Service',
      'verified': 'Verified',
      'verified_balance': 'Verified balance',
      'zero_balance': 'Zero balance',
      'worker_verification_bio': 'Worker Verification & Bio',
      'worker_verification_desc': 'Upload NID, set hourly rate & working zones',
      'open_jobs_feed': 'Open Jobs Feed',
      'no_pending_requests': 'No pending job requests',
      'radar_alert_desc':
          'We will tell you as soon as someone nearby asks for you.',
      'rating': 'Rating',
      'jobs': 'Jobs',
      'days_su': 'Su',
      'days_mo': 'Mo',
      'days_tu': 'Tu',
      'days_we': 'We',
      'days_th': 'Th',
      'days_fr': 'Fr',
      'days_sa': 'Sa',
    },
    'bn': {
      'app_name': 'স্ক্যাভিয়া',
      'super_admin': 'সুপার অ্যাডমিন',
      'company_admin': 'কোম্পানি অ্যাডমিন',
      'branch_manager': 'ব্রাঞ্চ ম্যানেজার',
      'worker': 'কর্মী',
      'individual_customer': 'ব্যক্তিগত গ্রাহক',
      'business_client': 'বিজনেস ক্লায়েন্ট',
      'organization': 'প্রতিষ্ঠান',
      'client_mode': 'গ্রাহক মোড',
      'worker_mode': 'কর্মী মোড',
      'enterprise_mode': 'বিজনেস মোড',
      'client': 'গ্রাহক',
      'business': 'বিজনেস',
      'switch_mode': 'অ্যাকাউন্ট মোড পরিবর্তন',
      'specialist_worker': 'দক্ষ কর্মী',
      'hello': 'হ্যালো',
      'welcome_subtitle': 'ভেরিফায়েড অন-ডিমান্ড সার্ভিসেস —',
      'worker_hub_title': 'ওয়ার্কার ও ক্লায়েন্ট হাব',
      'worker_hub_subtitle': 'শিফট, লাইভ রিকোয়েস্ট ও উপার্জন পরিচালনা করুন',
      'search_hint': 'সার্ভিস, স্কিল বা কর্মী খুঁজুন...',
      'radar_title': 'রাডার',
      'pros_active': 'জন কারিগর সক্রিয়',
      'min_arrival': 'মিনিটে আগমন',
      'expand_radar': 'রাডার',
      'book_service': 'সার্ভিস বুক',
      'post_job': 'কাজ পোস্ট',
      'earn_shifts': 'আয় / শিফট',
      'skavia_ai': 'স্ক্যাভিয়া এআই',
      'skavia_ai_badge': 'স্ক্যাভিয়া এআই',
      'skavia_ai_desc':
          'স্বত্বাধিকারী এআই ডায়াগনস্টিক ও তাৎক্ষণিক প্রকল্প হিসাব',
      'active_service': 'রানিং সার্ভিস ট্র্যাকিং',
      'view_otp': 'কাজ শেষের কোড দেখুন',
      'verified_shield': 'স্ক্যাভিয়া ভেরিফায়েড শিল্ড',
      'escrow_active': 'এসক্রো সুরক্ষা সক্রিয়',
      'featured_services': 'জনপ্রিয় সার্ভিসসমূহ',
      'popular_services': 'জনপ্রিয় সার্ভিসসমূহ',
      'featured_specialists': 'শীর্ষ দক্ষ কারিগর',
      'see_all': 'সবগুলো দেখুন',
      'electrical_title': 'ইলেকট্রিক্যাল মেরামত ও ওয়্যারিং',
      'electrical_desc': 'সনদপ্রাপ্ত মাস্টার ইলেকট্রিশিয়ান',
      'ac_title': 'এইচভিএসি ও এসি মেইনটেন্যান্স',
      'ac_desc': 'গ্যাস রিফিল, সার্ভিসিং ও মেরামত',
      'plumbing_title': 'স্যানিটারি ও প্লাম্বিং',
      'plumbing_desc': 'পাইপ ফিটিং ও পানির মোটর সিস্টেম',
      'carpentry_title': 'সিভিল ও কার্পেন্ট্রি',
      'carpentry_desc': 'ফার্নিচার, দরজার লক ও কাঠের কাজ',
      'turnkey_title': 'অফিস বা দোকান সাজাবেন?',
      'turnkey_desc': 'পুরো কাজের জন্য একজন লিডারসহ একটি টিম নিন।',
      'nid_verified': 'এনআইডি যাচাই',
      'escrow_protected': 'টাকা জমা থাকে',
      'helpline': 'সাহায্য',
      'earnings': 'মোট উপার্জন',
      'completed_jobs': 'সম্পন্ন কাজ',
      'available_jobs': 'কাজের জন্য প্রস্তুত —',
      'offline': 'বর্তমানে অফলাইন',
      'incoming_requests': 'ইনকামিং জব রিকোয়েস্ট',
      'no_requests': 'কোনো পেন্ডিং রিকোয়েস্ট নেই',
      'radar_active': 'কাছের কেউ আপনাকে চাইলেই জানিয়ে দেব।',
      'review': 'রিভিউ',
      'profile': 'প্রোফাইল',
      'messages': 'মেসেজ',
      'services': 'সার্ভিসসমূহ',
      'home': 'হোম',
      'saved_addresses': 'সংরক্ষিত ঠিকানা',
      'my_bookings': 'বুকিং ও ইনভয়েস',
      'turnkey_projects': 'ব্যবসার প্রজেক্ট',
      'trade_skills': 'ট্রেড স্কিলস ও সার্টিফিকেট',
      'payout_account': 'টাকা তোলার অ্যাকাউন্ট (বিকাশ / নগদ)',
      'switch_to_worker': 'ওয়ার্কার মোডে যান',
      'language': 'ভাষা / Language',
      'change_photo': 'প্রোফাইল ছবি পরিবর্তন',
      'edit_profile': 'তথ্য এডিট করুন',
      'delete_account': 'অ্যাকাউন্ট মুছে ফেলুন',
      'logout': 'লগআউট করুন',
      'select_location': 'সার্ভিস এরিয়া নির্বাচন',
      'detect_gps': 'আসল GPS লোকেশন ডিটেক্ট করুন',
      'dhaka_zones': 'ঢাকার কর্মএলাকাসমূহ',
      'quick_booking': '১-ট্যাপ কুইক বুকিং',
      'starting_rate': 'শুরুর মূল্য',
      'book_now': 'বুক করুন',
      'dismiss': 'বন্ধ করুন',
      'cancel': 'বাতিল',
      'confirm': 'নিশ্চিত করুন',
      'live_job_feed': 'লাইভ কাজের ফিড',
      'browse_jobs': 'সব কাজ ব্রাউজ করুন',
      'open_jobs': 'কাজের সুযোগ',
      'projects': 'প্রজেক্ট',
      'services_and_categories': 'সার্ভিস ও ক্যাটাগরি',
      'all_services': 'সব সার্ভিস',
      'available_services': 'উপলব্ধ সার্ভিসসমূহ',
      'reset_filter': 'ফিল্টার রিসেট',
      'browse_by_trade': 'ট্রেড অনুযায়ী ব্রাউজ করুন',
      'search_service_hint': 'সার্ভিস বা কাজের নাম খুঁজুন...',
      'request_service': 'সার্ভিস রিকোয়েস্ট',
      'verified': 'যাচাইকৃত',
      'verified_balance': 'ভেরিফায়েড ব্যালেন্স',
      'zero_balance': 'শূন্য ব্যালেন্স',
      'worker_verification_bio': 'ওয়ার্কার ভেরিফিকেশন ও বায়ো',
      'worker_verification_desc':
          'এনআইডি আপলোড, ঘণ্টা প্রতি রেট ও কাজের এলাকা নির্ধারণ',
      'open_jobs_feed': 'সব কাজ দেখুন',
      'no_pending_requests': 'কোনো পেন্ডিং কাজের রিকোয়েস্ট নেই',
      'radar_alert_desc':
          'রাডার সক্রিয় • ক্লায়েন্ট ডাকলে তাৎক্ষণিক অ্যালার্ট পাবেন',
      'rating': 'রেটিং',
      'jobs': 'টি কাজ',
      'days_su': 'রবি',
      'days_mo': 'সোম',
      'days_tu': 'মঙ্গল',
      'days_we': 'বুধ',
      'days_th': 'বৃহঃ',
      'days_fr': 'শুক্র',
      'days_sa': 'শনি',
    },
  };

  /// Translate key into currently active language
  static String tr(String key) {
    final lang = localeNotifier.value;
    return _localizedValues[lang]?[key] ?? _localizedValues['en']?[key] ?? key;
  }

  /// Localizes any of SKAVIA's 7 official roles
  static String getRoleName(String roleText) {
    final lower = roleText.toLowerCase().trim();
    if (lower.contains('super')) return tr('super_admin');
    if (lower.contains('company') ||
        (lower.contains('admin') && !lower.contains('branch'))) {
      return tr('company_admin');
    }
    if (lower.contains('branch')) return tr('branch_manager');
    if (lower.contains('worker') ||
        lower.contains('technician') ||
        lower.contains('specialist')) {
      return tr('worker');
    }
    if (lower.contains('business') || lower.contains('corporate')) {
      return tr('business_client');
    }
    if (lower.contains('org')) return tr('organization');
    if (lower.contains('customer') ||
        lower.contains('individual') ||
        lower.contains('client')) {
      return tr('individual_customer');
    }
    return roleText;
  }

  static const Map<String, String> _categoryNamesBn = {
    'carpentry': 'কাঠের কাজ ও আসবাব',
    'office-setup': 'অফিস সাজানো ও রক্ষণাবেক্ষণ',
    'farm-irrigation': 'সেচ ও কৃষি যন্ত্রপাতি',
    'moving-loading': 'মালামাল স্থানান্তর ও লোডিং',
    'phone-computer-repair': 'ফোন ও কম্পিউটার মেরামত',
    'masonry-tiles': 'রাজমিস্ত্রি, টাইলস ও ওয়াটারপ্রুফিং',
    'event-setup': 'অনুষ্ঠানের সাজসজ্জা, সাউন্ড ও আলো',
  };

  /// Helper to localize trade category names
  static String getCategoryName(String slug, String defaultName) {
    if (!isBengali) return defaultName;
    final normalized = slug.toLowerCase();
    final exact = _categoryNamesBn[normalized];
    if (exact != null) return exact;
    if (normalized.contains('elec')) return 'ইলেকট্রিক্যাল ও পাওয়ার';
    if (normalized.contains('plumb')) return 'প্লাম্বিং ও স্যানিটারি';
    if (normalized.contains('ac') ||
        normalized.contains('hvac') ||
        normalized.contains('cool')) {
      return 'এসি ও এইচভিএসি কুলিং';
    }
    if (normalized.contains('carpenter') || normalized.contains('civil')) {
      return 'সিভিল ও কার্পেন্ট্রি';
    }
    if (normalized.contains('appliance') || normalized.contains('home')) {
      return 'হোম অ্যাপ্লায়েন্স সার্ভিসিং';
    }
    if (normalized.contains('it') ||
        normalized.contains('soft') ||
        normalized.contains('sec')) {
      return 'আইটি ও সিসিটিভি সিকিউরিটি';
    }
    if (normalized.contains('auto') || normalized.contains('car')) {
      return 'অটোমোবাইল মেকানিক্স';
    }
    if (normalized.contains('indus') || normalized.contains('mach')) {
      return 'ইন্ডাস্ট্রিয়াল মেশিনারি';
    }
    if (normalized.contains('paint') || normalized.contains('renov')) {
      return 'রং ও ইন্টেরিয়র রেনোভেশন';
    }
    return defaultName;
  }
}
