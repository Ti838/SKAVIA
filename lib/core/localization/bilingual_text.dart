import 'package:flutter/widgets.dart';

import '../extensions/context_extensions.dart';
import '../services/app_language_service.dart';

/// Picks the text for the language the person has chosen. Use this where there
/// is no [BuildContext]; inside a widget prefer [BilingualContext.pick], which
/// also rebuilds the widget when the language changes.
String pickText(String en, String bn) => AppLanguageService.isBengali ? bn : en;

/// Shows a stored English value (a status, a filter key, a known message) in
/// the chosen language. Only what is displayed changes: the value itself is
/// still what gets compared and saved. Unknown text is returned unchanged.
String localizedText(String raw) =>
    AppLanguageService.isBengali ? bengaliFor(raw) ?? raw : raw;

/// [localizedText] for a message that may be missing.
String? localizedOrNull(Object? raw) =>
    raw == null ? null : localizedText(raw.toString());

/// The Bengali wording for a known English value, or null if there is none.
String? bengaliFor(String raw) => _terms[_key(raw)];

String _key(String raw) =>
    raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), '');

extension BilingualContext on BuildContext {
  String pick(String en, String bn) => isBengali ? bn : en;

  String localized(String raw) => isBengali ? bengaliFor(raw) ?? raw : raw;

  /// A stored status as people read it: "AwaitingPayment" is shown as
  /// "Awaiting payment".
  String statusLabel(String raw) => isBengali
      ? localized(raw)
      : raw == 'EscrowHeld'
      ? 'Payment held'
      : raw.replaceAllMapped(
          RegExp('([a-z])([A-Z])'),
          (m) => '${m[1]} ${m[2]!.toLowerCase()}',
        );
}

final Map<String, String> _terms = {
  for (final entry in _source.entries) _key(entry.key): entry.value,
};

const Map<String, String> _source = {
  // Booking, payment and payout statuses
  'Requested': 'অনুরোধ করা হয়েছে',
  'Awaiting Payment': 'পেমেন্টের অপেক্ষায়',
  'Accepted': 'গ্রহণ করা হয়েছে',
  'Rejected': 'ফিরিয়ে দেওয়া হয়েছে',
  'In Progress': 'চলছে',
  'Completed': 'সম্পন্ন',
  'Cancelled': 'বাতিল',
  'Canceled': 'বাতিল',
  'Pending': 'অপেক্ষমাণ',
  'Pending Approval': 'অনুমোদনের অপেক্ষায়',
  'Approved': 'অনুমোদিত',
  'Processing': 'প্রক্রিয়া চলছে',
  'Processed': 'সম্পন্ন',
  'Paid': 'পরিশোধিত',
  'Paid & Escrowed': 'পরিশোধিত, এসক্রোতে আছে',
  'Cash Pending': 'নগদ পরিশোধ বাকি',
  'Payment Summary': 'পেমেন্টের সারাংশ',
  'Escrow Held': 'এসক্রোতে আছে',
  'Refunded': 'রিফান্ড হয়েছে',
  'Failed': 'ব্যর্থ',
  'Available': 'তোলা যাবে',
  'Withdrawn': 'তোলা হয়েছে',
  'Released': 'ছাড় হয়েছে',
  'Applied to verified earnings': 'যাচাইকৃত আয় থেকে সমন্বয় হয়েছে',
  'Client Approved': 'গ্রাহক অনুমোদন দিয়েছেন',

  // Requirement, project, task and ticket statuses
  'Open': 'খোলা',
  'Closed': 'বন্ধ',
  'Resolved': 'সমাধান হয়েছে',
  'Reopened': 'আবার খোলা হয়েছে',
  'Under Review': 'পর্যালোচনা চলছে',
  'Matched': 'মিল পাওয়া গেছে',
  'Assigned': 'দায়িত্ব দেওয়া হয়েছে',
  'Submitted': 'জমা হয়েছে',
  'Verified': 'যাচাইকৃত',
  'Unverified': 'যাচাই হয়নি',
  'Active': 'সক্রিয়',
  'Planning': 'পরিকল্পনা চলছে',
  'Active Project': 'চলমান প্রজেক্ট',
  'To Do': 'করতে হবে',
  'In Review': 'যাচাইয়ে আছে',
  'Done': 'শেষ',
  'Issued': 'দেওয়া হয়েছে',
  'Today': 'আজ',
  'TBD': 'ঠিক হয়নি',

  // Documents
  'Receipt': 'রসিদ',
  'Payment Receipt': 'পেমেন্টের রসিদ',
  'Invoice': 'ইনভয়েস',
  'Credit Note': 'ক্রেডিট নোট',
  'Quotation': 'কোটেশন',
  'Payout Voucher': 'পেআউট ভাউচার',

  // Urgency and priority
  'Low': 'কম',
  'Medium': 'মাঝারি',
  'High': 'বেশি',
  'Urgent': 'জরুরি',
  'Emergency': 'অতি জরুরি',
  'Standard': 'সাধারণ',

  // Filters and choices
  'All': 'সব',
  'Unread': 'না পড়া',
  'Bookings': 'বুকিং',
  'Updates': 'আপডেট',
  'Gifts & Profile': 'উপহার ও প্রোফাইল',
  'Booking': 'বুকিং',
  'Payments': 'পেমেন্ট',
  'Teams': 'টিম',
  'Safety': 'নিরাপত্তা',
  'All Skills': 'সব দক্ষতা',
  'All Locations': 'সব এলাকা',
  'Any': 'যেকোনো',
  'Immediate': 'এখনই',
  'Part-time': 'খণ্ডকালীন',
  'Full-time': 'পূর্ণকালীন',
  'Skills': 'দক্ষতা',
  'Male': 'পুরুষ',
  'Female': 'নারী',
  'Other': 'অন্যান্য',
  'Prefer not to say': 'বলতে চাই না',
  'Home': 'বাসা',
  'Work': 'কাজের জায়গা',
  'Office': 'অফিস',
  'Individual': 'ব্যক্তিগত',
  'Business Client': 'ব্যবসায়িক গ্রাহক',
  'Organization': 'প্রতিষ্ঠান',
  'Bank': 'ব্যাংক',
  'Unassigned (Project Pool)': 'কাউকে দেওয়া হয়নি',
  'All Dhaka City': 'পুরো ঢাকা শহর',
  'Gulshan, Banani & Baridhara': 'গুলশান, বনানী ও বারিধারা',
  'Dhanmondi & Lalmatia': 'ধানমন্ডি ও লালমাটিয়া',
  'Uttara & Airport Zone': 'উত্তরা ও বিমানবন্দর এলাকা',
  'Mirpur & Pallabi': 'মিরপুর ও পল্লবী',
  'Motijheel & Old Dhaka': 'মতিঝিল ও পুরান ঢাকা',

  // Payment methods
  'Pay from your bKash account': 'আপনার বিকাশ অ্যাকাউন্ট থেকে দিন',
  'Pay from your Nagad account': 'আপনার নগদ অ্যাকাউন্ট থেকে দিন',
  'Credit / Debit Card': 'ক্রেডিট / ডেবিট কার্ড',
  'Other bank options': 'অন্য ব্যাংকের মাধ্যম',
  'Internet banking and more': 'ইন্টারনেট ব্যাংকিং ও অন্যান্য',
  'Cash on Completion': 'কাজ শেষে নগদ পরিশোধ',
  'Pay after you check the work': 'কাজ দেখে নেওয়ার পর টাকা দিন',
  'Secure SSLCommerz Checkout': 'নিরাপদ SSLCommerz পেমেন্ট',

  // Reasons for cancelling a booking
  'Schedule changed': 'সময় বদলে গেছে',
  'Found another specialist': 'অন্য বিশেষজ্ঞ পেয়েছি',
  'Duplicate booking': 'একই বুকিং দুবার হয়েছে',
  'Scope or price mismatch': 'কাজ বা দাম মেলেনি',

  // Complaint categories
  'Work Quality': 'কাজের মান',
  'Delay': 'দেরি',
  'Behavior': 'আচরণ',
  'Billing': 'বিল',
  'Payment & Receipt': 'পেমেন্ট ও রসিদ',
  'Technical Issue': 'কারিগরি সমস্যা',
  'Account Problem': 'অ্যাকাউন্টের সমস্যা',
  'Verification Problem': 'যাচাইয়ের সমস্যা',
  'Project Assignment Issue': 'প্রজেক্টের দায়িত্ব নিয়ে সমস্যা',
  'Payment & Payout Question': 'পেমেন্ট ও পাওনা নিয়ে প্রশ্ন',
  'Customer Dispute': 'গ্রাহকের সঙ্গে বিরোধ',
  'Technical Problem': 'কারিগরি সমস্যা',
  'General': 'সাধারণ',

  // Review highlights
  'Punctual & On-Time': 'সময়মতো এসেছেন',
  'High Quality Work': 'ভালো মানের কাজ',
  'Courteous & Professional': 'ভদ্র ও পেশাদার',
  'Fair & Transparent Pricing': 'ন্যায্য ও পরিষ্কার দাম',
  'Clean Work Site': 'কাজের জায়গা পরিষ্কার রেখেছেন',
  'Highly Recommended': 'অন্যদেরও নিতে বলব',

  // Working days and shifts
  'Saturday': 'শনিবার',
  'Sunday': 'রবিবার',
  'Monday': 'সোমবার',
  'Tuesday': 'মঙ্গলবার',
  'Wednesday': 'বুধবার',
  'Thursday': 'বৃহস্পতিবার',
  'Friday': 'শুক্রবার',
  'Morning (08:00 AM – 12:00 PM)': 'সকাল (৮টা – ১২টা)',
  'Afternoon (12:00 PM – 05:00 PM)': 'দুপুর (১২টা – ৫টা)',
  'Evening (05:00 PM – 09:00 PM)': 'সন্ধ্যা (৫টা – ৯টা)',
  'Late Night (09:00 PM – 12:00 AM)': 'রাত (৯টা – ১২টা)',

  // Service categories
  'Trade & Service': 'কারিগরি সেবা',
  'Electrical Solutions': 'বৈদ্যুতিক সেবা',
  'HVAC & Cooling Systems': 'এসি ও কুলিং',
  'Plumbing & Waterline': 'প্লাম্বিং ও পানির লাইন',
  'IT & Security Infrastructure': 'আইটি ও নিরাপত্তা',
  'Interior Renovation & Paint': 'ইন্টেরিয়র ও রং',
  'Carpentry & Woodcraft': 'কাঠের কাজ',
  'Civil & Carpentry': 'সিভিল ও কাঠের কাজ',
  'Automotive Mechanics': 'গাড়ি মেরামত',
  'Industrial Machinery': 'শিল্প যন্ত্রপাতি',
  'Appliance & Home Care': 'ঘরের যন্ত্রপাতি ও যত্ন',

  // Default names and dialog buttons
  'Specialist': 'বিশেষজ্ঞ',
  'Verified Specialist': 'যাচাইকৃত বিশেষজ্ঞ',
  'SKAVIA Verified Specialist': 'SKAVIA-র যাচাইকৃত বিশেষজ্ঞ',
  'Trade Specialist': 'বিশেষজ্ঞ',
  'Rate on Request': 'দাম জেনে নিন',
  'Client': 'গ্রাহক',
  'Customer': 'গ্রাহক',
  'Member': 'সদস্য',
  'Verified Member': 'যাচাইকৃত সদস্য',
  'Recent': 'সাম্প্রতিক',
  'Just now': 'এইমাত্র',
  'Time unavailable': 'সময় জানা নেই',
  'Not specified': 'বলা হয়নি',
  'Status unavailable': 'অবস্থা জানা নেই',
  'Location not provided': 'ঠিকানা দেওয়া হয়নি',
  'Projects': 'প্রজেক্ট',
  'Turnkey Project Execution': 'প্রজেক্টের কাজ',
  'Turnkey Project Team': 'প্রজেক্ট টিম',
  'Request a Service': 'সার্ভিস অনুরোধ করুন',
  'Confirm': 'নিশ্চিত করুন',
  'Cancel': 'বাতিল',
  'Error': 'সমস্যা',
  'Notice': 'নোটিশ',
  'Dismiss': 'বন্ধ করুন',
  'Something Went Wrong': 'কিছু একটা সমস্যা হয়েছে',
  'Try Again': 'আবার চেষ্টা করুন',
  'This field is required': 'এই ঘরটি পূরণ করুন',

  // Profile completion
  'Full Name': 'পুরো নাম',
  'Email Address': 'ইমেইল ঠিকানা',
  'Verified Phone': 'যাচাইকৃত ফোন নম্বর',
  'Profile Photo': 'প্রোফাইলের ছবি',
  'Saved Address': 'সংরক্ষিত ঠিকানা',
  'Date of Birth': 'জন্মতারিখ',
  'Emergency Contact': 'জরুরি যোগাযোগ',
  'Required for technician identification and invoices':
      'টেকনিশিয়ানের পরিচয় ও ইনভয়েসের জন্য লাগবে',
  'Needed for receipts and booking confirmations':
      'রসিদ ও বুকিং নিশ্চিত করার জন্য লাগবে',
  'Needed for SMS OTP and on-site technician coordination':
      'এসএমএস কোড ও টেকনিশিয়ানের সঙ্গে যোগাযোগের জন্য লাগবে',
  'Helps specialists recognize you upon arrival':
      'পৌঁছানোর পর বিশেষজ্ঞ আপনাকে চিনতে পারবেন',
  'Save your address once and skip typing it for every booking':
      'প্রতিবার ঠিকানা না লিখেই এক চাপে বুক করতে পারবেন',
  'Receive celebratory birthday notifications and membership milestones':
      'জন্মদিনের শুভেচ্ছা ও বিশেষ নোটিফিকেশন পাবেন',
  'Essential for trust, security, and on-site support':
      'নিরাপত্তা ও কাজের জায়গায় সহায়তার জন্য দরকার',

  // Messages raised by our own checks
  'Authentication required.':
      'আগে সাইন ইন করুন।',
  'Booking request not found.':
      'বুকিংটি পাওয়া যায়নি।',
  'The time can only be changed before the work starts.':
      'কাজ শুরুর আগেই শুধু সময় বদলানো যায়।',
  'Choose a time within the next 90 days.':
      'আগামী ৯০ দিনের মধ্যে একটি সময় বেছে নিন।',
  'The booking is already at this time.':
      'বুকিংটি আগে থেকেই এই সময়ে আছে।',
  'Answer the time already proposed first.':
      'আগে চাওয়া সময়টির উত্তর দিন।',
  'This proposal was already answered.':
      'এই প্রস্তাবের উত্তর আগেই দেওয়া হয়েছে।',
  'Only the other person can answer this proposal.':
      'এই প্রস্তাবের উত্তর শুধু অন্যজন দিতে পারবেন।',
  'The proposed time has passed.':
      'চাওয়া সময়টি পার হয়ে গেছে।',
  'Check your connection and try again.':
      'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
  'The server did not complete role onboarding.':
      'সার্ভারে অ্যাকাউন্টের ধরন সেট করা যায়নি।',
  'Authentication session expired. Please sign in again.':
      'সাইন ইনের সময় শেষ হয়ে গেছে। আবার সাইন ইন করুন।',
  'Server settlement required. Your payment is not confirmed yet, so check its status again shortly.':
      'আপনার পেমেন্ট এখনও নিশ্চিত হয়নি। একটু পরে আবার অবস্থা দেখুন।',
  'Authentication required to initiate payment session.':
      'পেমেন্ট শুরু করতে সাইন ইন করুন।',
  'We could not start the payment. Please try again.':
      'পেমেন্ট শুরু করা যায়নি। আবার চেষ্টা করুন।',
  'Payment gateway took too long to respond. Please check your connection and try again.':
      'পেমেন্ট পেজ সাড়া দিতে বেশি সময় নিচ্ছে। সংযোগ দেখে আবার চেষ্টা করুন।',
  'Backend connection required to submit a price quote.':
      'দামের প্রস্তাব পাঠাতে ইন্টারনেট সংযোগ লাগবে।',
  'Could not submit price proposal.': 'দামের প্রস্তাব পাঠানো যায়নি।',
  'Backend connection required to respond to quote.':
      'প্রস্তাবের উত্তর দিতে ইন্টারনেট সংযোগ লাগবে।',
  'Could not process quote response.': 'প্রস্তাবের উত্তর দেওয়া যায়নি।',
  'Messaging service is currently unavailable. Please reconnect and try again.':
      'এখন বার্তা পাঠানো যাচ্ছে না। ইন্টারনেট দেখে আবার চেষ্টা করুন।',
  'Failed to create conversation.': 'কথোপকথন তৈরি করা যায়নি।',
  'Requirements require an active backend connection.':
      'অনুরোধ পোস্ট করতে ইন্টারনেট সংযোগ লাগবে।',
  'Requirement attachment upload failed.': 'অনুরোধের ফাইল আপলোড করা যায়নি।',
  'Active backend connection required to edit.':
      'সম্পাদনা করতে ইন্টারনেট সংযোগ লাগবে।',
  'This requirement is no longer open or cannot be edited.':
      'এই অনুরোধটি আর খোলা নেই, তাই সম্পাদনা করা যাবে না।',
  'Active backend connection required to cancel.':
      'বাতিল করতে ইন্টারনেট সংযোগ লাগবে।',
  'This requirement is no longer open or cannot be cancelled.':
      'এই অনুরোধটি আর খোলা নেই, তাই বাতিল করা যাবে না।',
  'Offline: active connection required to update booking.':
      'আপনি অফলাইনে আছেন। বুকিং আপডেট করতে ইন্টারনেট সংযোগ লাগবে।',
  'Unexpected server response.': 'সার্ভার থেকে সঠিক উত্তর আসেনি।',
  'Offline: active connection required to submit refund.':
      'আপনি অফলাইনে আছেন। রিফান্ডের অনুরোধ করতে ইন্টারনেট সংযোগ লাগবে।',
  'Unexpected refund response.': 'রিফান্ডের সঠিক উত্তর আসেনি।',
  'Active backend connection required to create project.':
      'প্রজেক্ট তৈরি করতে ইন্টারনেট সংযোগ লাগবে।',
  'Could not create project.': 'প্রজেক্ট তৈরি করা যায়নি।',
  'Proposals require an active backend connection.':
      'প্রস্তাব পাঠাতে ইন্টারনেট সংযোগ লাগবে।',
  'Offline: active connection required to hire from bids.':
      'আপনি অফলাইনে আছেন। নিয়োগ দিতে ইন্টারনেট সংযোগ লাগবে।',
  'Sign in and reconnect to update post likes.':
      'লাইক দিতে সাইন ইন করে ইন্টারনেটে যুক্ত হোন।',
  'The live feed service is not configured.': 'কাজের ফিড এখন চালু নেই।',
  'Sign in to load the live service feed.': 'কাজের ফিড দেখতে সাইন ইন করুন।',
  'Your secure sign-in is still syncing. Please retry in a moment.':
      'আপনার সাইন ইন এখনও সম্পন্ন হচ্ছে। একটু পরে আবার চেষ্টা করুন।',
  'Legal policy service is unavailable.': 'নীতিমালা এখন দেখা যাচ্ছে না।',
  'Current Terms and Privacy Policy are not available yet.':
      'বর্তমান শর্তাবলি ও গোপনীয়তা নীতি এখনও পাওয়া যাচ্ছে না।',
  'Policy consent failed.': 'সম্মতি সংরক্ষণ করা যায়নি।',
  'Could not load your policy consent history.':
      'আপনার সম্মতির ইতিহাস লোড করা যায়নি।',
  'Please sign in before submitting a complaint.':
      'অভিযোগ করতে আগে সাইন ইন করুন।',
  'Active database connection unavailable. Please try again later.':
      'এখন সংযোগ পাওয়া যাচ্ছে না। পরে আবার চেষ্টা করুন।',
  'Active database connection unavailable.': 'এখন সংযোগ পাওয়া যাচ্ছে না।',
  'Please sign in before opening a support ticket.':
      'সাপোর্ট টিকেট খুলতে আগে সাইন ইন করুন।',
  'Authentication and network required.': 'সাইন ইন ও ইন্টারনেট সংযোগ লাগবে।',
  'Task status requires a live project connection.':
      'টাস্কের অবস্থা বদলাতে ইন্টারনেট সংযোগ লাগবে।',
  'Task assignment requires a live project connection.':
      'টাস্ক দিতে ইন্টারনেট সংযোগ লাগবে।',
  'Active database connection required to submit deliverable.':
      'কাজ জমা দিতে ইন্টারনেট সংযোগ লাগবে।',
  'Active database connection required to review task.':
      'টাস্ক যাচাই করতে ইন্টারনেট সংযোগ লাগবে।',
  'Active connection required to create project milestone.':
      'মাইলস্টোন তৈরি করতে ইন্টারনেট সংযোগ লাগবে।',
  'Active connection required to submit milestone.':
      'মাইলস্টোন জমা দিতে ইন্টারনেট সংযোগ লাগবে।',
  'Offline: active connection required to release milestone.':
      'আপনি অফলাইনে আছেন। টাকা ছাড়তে ইন্টারনেট সংযোগ লাগবে।',
  'Unexpected milestone response.': 'মাইলস্টোনের সঠিক উত্তর আসেনি।',
  'Active connection required to upload certificates.':
      'সার্টিফিকেট আপলোড করতে ইন্টারনেট সংযোগ লাগবে।',
  'Attach a photo or PDF of the certificate.':
      'সার্টিফিকেটের ছবি বা PDF যোগ করুন।',
  'Worker profile could not be initialized.': 'কর্মী প্রোফাইল চালু করা যায়নি।',
  'Certificate upload failed.': 'সার্টিফিকেট আপলোড করা যায়নি।',
  'Active connection required to publish work samples.':
      'কাজের নমুনা প্রকাশ করতে ইন্টারনেট সংযোগ লাগবে।',
  'Worker profile not found.': 'কর্মী প্রোফাইল পাওয়া যায়নি।',
  'Portfolio image upload failed.': 'কাজের ছবি আপলোড করা যায়নি।',
  'Worker status service is unavailable.':
      'কর্মীর অবস্থা এখন আপডেট করা যাচ্ছে না।',
  'Invalid booking transition response.': 'বুকিং আপডেটের সঠিক উত্তর আসেনি।',
  'Booking transition failed.': 'বুকিংয়ের অবস্থা বদলানো যায়নি।',
  'Invalid wallet response': 'ওয়ালেটের সঠিক তথ্য আসেনি',
  'Invalid payout response': 'টাকা তোলার সঠিক উত্তর আসেনি',
  'Please sign in to chat with live SKAVIA AI.':
      'SKAVIA AI-এর সঙ্গে চ্যাট করতে সাইন ইন করুন।',
  'Empty response from live AI backend.': 'এআই কোনো উত্তর দেয়নি।',
  'SKAVIA AI rate limit reached. Please retry in a few seconds.':
      'SKAVIA AI এখন ব্যস্ত। কয়েক সেকেন্ড পরে আবার চেষ্টা করুন।',
  'Network error reaching SKAVIA AI backend.':
      'নেটওয়ার্ক সমস্যার কারণে SKAVIA AI-তে পৌঁছানো যায়নি।',
  'Unable to reach live SKAVIA AI service.':
      'এখন SKAVIA AI-তে পৌঁছানো যাচ্ছে না।',
  'Live cloud AI providers are currently unavailable.':
      'এআই সার্ভিস এখন পাওয়া যাচ্ছে না।',
  'Please sign in to run live AI requirement diagnosis.':
      'এআই দিয়ে সমস্যা যাচাই করতে সাইন ইন করুন।',
  'Live AI requirement diagnosis is unavailable right now.':
      'এআই দিয়ে সমস্যা যাচাই এখন করা যাচ্ছে না।',
  'Sign in required before uploading files.':
      'ফাইল আপলোড করতে আগে সাইন ইন করুন।',
  'Storage service unavailable.': 'ফাইল রাখার সার্ভিস এখন পাওয়া যাচ্ছে না।',
  'Upload failed. Check network or storage permissions.':
      'আপলোড করা যায়নি। ইন্টারনেট সংযোগ ও অনুমতি দেখে নিন।',
  'The account deletion request could not be recorded.':
      'অ্যাকাউন্ট মুছে ফেলার অনুরোধ জমা দেওয়া যায়নি।',
  'Failed to encode cropped image.': 'কাটা ছবিটি সংরক্ষণ করা যায়নি।',

  // Sign-in and verification
  'Authentication service is not initialized yet.':
      'সাইন ইন এখনও চালু হয়নি। একটু পরে আবার চেষ্টা করুন।',
  'Authentication could not complete after retries.':
      'কয়েকবার চেষ্টা করেও সাইন ইন করা যায়নি।',
  'Failed to dispatch verification code.': 'যাচাইকরণ কোড পাঠানো যায়নি।',
  'Failed to send verification email.': 'যাচাইকরণ ইমেইল পাঠানো যায়নি।',
  'Unable to reach verification server. Please check your internet connection and try again.':
      'যাচাই সার্ভারে পৌঁছানো যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
  'Unable to reach verification server. Please check your internet connection.':
      'যাচাই সার্ভারে পৌঁছানো যায়নি। ইন্টারনেট সংযোগ দেখে নিন।',
  'Please enter a valid 6-digit numeric verification code.':
      '৬-সংখ্যার সঠিক যাচাইকরণ কোড লিখুন।',
  'Invalid or expired verification code. Please check the 6-digit OTP or tap Resend.':
      'কোডটি সঠিক নয় বা মেয়াদ শেষ। ৬-সংখ্যার কোডটি দেখে নিন অথবা আবার পাঠান।',
  'Verification token missing from server response. Please request a new OTP.':
      'যাচাই সম্পূর্ণ হয়নি। নতুন কোড নিন।',

  // App updates
  'Release metadata failed safety validation.':
      'আপডেটের তথ্য নিরাপত্তা যাচাইয়ে টেকেনি।',
  'Received malformed update metadata from server.':
      'সার্ভার থেকে আপডেটের সঠিক তথ্য আসেনি।',
  'Could not check for updates. Please try again later.':
      'আপডেট দেখা যায়নি। পরে আবার চেষ্টা করুন।',
  'Unexpected response payload from update endpoint.':
      'আপডেট সার্ভার থেকে সঠিক উত্তর আসেনি।',
  'Unable to reach update service.': 'আপডেট সার্ভারে পৌঁছানো যায়নি।',
  'The update could not be downloaded. Please try again later.':
      'আপডেট ডাউনলোড করা যায়নি। পরে আবার চেষ্টা করুন।',
};
