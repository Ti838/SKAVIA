/// Deterministic trade classification used when remote AI is unavailable.
/// This fallback suggests a category and skills; it never invents prices.
abstract class SkaviaAiFallbackEngine {
  static final RegExp _acPattern = RegExp(
    r'\b(ac|a/c|hvac|cool|cooling|cooler|chiller|freon|refrigerant|compressor|thermostat|gas\s*refill|air\s*con(?:ditioner|ditioning)?)\b',
  );
  static final RegExp _plumbingPattern = RegExp(
    r'\b(water|pipe|pipes|piping|leak|leakage|leaking|plumb|plumber|plumbing|sink|toilet|commode|bathroom|basin|drain|faucet|tap|sanitary|pump)\b',
  );
  static final RegExp _carpentryPattern = RegExp(
    r'\b(wood|woodcraft|carpenter|carpentry|door|doors|lock|hinge|furniture|cabinet|polish|varnish|shelf|table)\b',
  );
  static final RegExp _electricalPattern = RegExp(
    r'\b(electric|electrical|electrician|wiring|rewire|switch|switchboard|socket|breaker|mcb|fuse|circuit|voltage|short\s*circuit|light|fan)\b',
  );

  static Map<String, dynamic> diagnoseRequirement(String text) {
    final lower = text.toLowerCase();
    var catId = 'cat_electrical';
    var catName = 'Electrical Solutions';
    var title = 'Electrical Service Request';
    var skills = <String>['Electrical inspection'];

    if (lower.contains('agri') ||
        lower.contains('farm') ||
        lower.contains('irrigation') ||
        lower.contains('সেচ') ||
        lower.contains('কৃষি')) {
      catId = 'cat_agriculture';
      catName = 'Agriculture & Irrigation Ops';
      title = 'Irrigation Support Request';
      skills = ['Irrigation systems', 'Farm equipment maintenance'];
    } else if (_acPattern.hasMatch(lower) ||
        lower.contains('এসি') ||
        lower.contains('ঠান্ডা')) {
      catId = 'cat_ac_hvac';
      catName = 'HVAC & Cooling Systems';
      title = 'HVAC Service Request';
      skills = ['HVAC diagnostics', 'Cooling system service'];
    } else if (_plumbingPattern.hasMatch(lower) ||
        lower.contains('পানি') ||
        lower.contains('প্লাম্বার')) {
      catId = 'cat_plumbing';
      catName = 'Sanitary & Waterline';
      title = 'Plumbing Service Request';
      skills = ['Plumbing inspection', 'Waterline repair'];
    } else if (_carpentryPattern.hasMatch(lower) ||
        lower.contains('কাঠ') ||
        lower.contains('ফার্নিচার')) {
      catId = 'cat_civil_carpentry';
      catName = 'Civil & Carpentry Woodcraft';
      title = 'Carpentry Service Request';
      skills = ['Carpentry', 'Furniture repair'];
    } else if (lower.contains('cctv') ||
        lower.contains('pos') ||
        lower.contains('wifi') ||
        lower.contains('network') ||
        lower.contains('camera') ||
        lower.contains('ক্যামেরা')) {
      catId = 'cat_it_creative';
      catName = 'IT & Security Infrastructure';
      title = 'IT Service Request';
      skills = ['Network installation', 'Camera system configuration'];
    } else if (lower.contains('shift') ||
        lower.contains('logistics') ||
        lower.contains('transport') ||
        lower.contains('মালামাল')) {
      catId = 'cat_logistics';
      catName = 'Logistics & Equipment Shifting';
      title = 'Logistics Service Request';
      skills = ['Equipment handling', 'Logistics coordination'];
    } else if (lower.contains('event') ||
        lower.contains('stage') ||
        lower.contains('sound') ||
        lower.contains('lighting') ||
        lower.contains('স্টেজ')) {
      catId = 'cat_events';
      catName = 'Events & Technical AV Ops';
      title = 'Event Technical Request';
      skills = ['Event lighting', 'Audio-visual setup'];
    } else if (_electricalPattern.hasMatch(lower) ||
        lower.contains('বিদ্যুৎ') ||
        lower.contains('কারেন্ট')) {
      skills = ['Electrical inspection', 'Circuit diagnostics'];
    }

    final isUrgent =
        lower.contains('urgent') ||
        lower.contains('emergency') ||
        lower.contains('asap') ||
        lower.contains('জরুরি');

    return {
      'category_id': catId,
      'category_name': catName,
      'suggested_title': title,
      'budget_estimate': null,
      'urgency': isUrgent ? 'Emergency' : 'Standard',
      'skills': skills,
      'technical_summary': 'Suggested trade scope: ${skills.join(', ')}',
      'provider': 'deterministic_srs_engine',
      'is_ai_assisted': false,
    };
  }

  /// Offline answers do not claim current SKAVIA prices or live capabilities.
  static String generateChatResponse(String prompt) {
    final isBengali = RegExp(r'[\u0980-\u09FF]').hasMatch(prompt);
    if (isBengali) {
      return 'SKAVIA AI এখন সংযুক্ত নেই। Services-এ যাচাইকৃতভাবে প্রকাশিত মূল্য থাকলে সেটি দেখুন; নইলে কাজের বিবরণ ও আপনার বাজেট দিয়ে quote চাইতে পারেন। এই offline উত্তরে কোনো দাম বা booking নিশ্চিত করা হচ্ছে না।';
    }
    return 'SKAVIA AI is temporarily unavailable. Check Services for a published price, or submit the work details and your budget to request a quote. This offline response does not estimate a price or confirm a booking.';
  }
}
