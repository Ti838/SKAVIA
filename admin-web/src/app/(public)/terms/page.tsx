'use client';

import { LegalDocumentScreen } from '@/features/public-website/LegalDocumentScreen';

export default function TermsAndConditionsPage() {
  return (
    <LegalDocumentScreen
      documentCode="SKV-LEGAL-TERMS"
      lastUpdated="December 2026"
      title="SKAVIA Terms & Conditions"
      titleBn="স্ক্যাভিয়া ব্যবহারের শর্তাবলী"
      subtitle="Service Engagement, Escrow & Accountability Governance"
      subtitleBn="সেবা গ্রহণ, এস্ক্রো ও দায়বদ্ধতা পরিচালনা বিধিমালা"
      sections={[
        {
          heading: '1. Platform Usage & Escrow Guarantee',
          headingBn: '১. প্ল্যাটফর্ম ব্যবহার ও এসক্রো নিশ্চয়তা',
          body: 'All client bookings, project coordination, specialist dispatch, and payments must occur through the official SKAVIA Mobile Application or Web Portal. Off-platform circumvention removes SKAVIA escrow protection, arrival OTP guarantees, and dispute coverage.',
          bodyBn: 'সকল গ্রাহক বুকিং, প্রজেক্ট সমন্বয়, কর্মী বরাদ্দ ও পেমেন্ট অবশ্যই অফিসিয়াল স্ক্যাভিয়া মোবাইল অ্যাপ বা পোর্টালের মাধ্যমে সম্পন্ন হতে হবে। প্ল্যাটফর্মের বাইরে যেকোনো অননুমোদিত লেনদেনে স্ক্যাভিয়া এসক্রো নিরাপত্তা ও বিরোধ নিষ্পত্তির দায়ভার বহন করে না।',
        },
        {
          heading: '2. 4-Digit Physical Arrival Handshake OTP',
          headingBn: '২. ৪-সংখ্যার শারীরিক আগমন হ্যান্ডশেক ওটিপি',
          body: 'Specialist billing timers and official job execution begin exclusively after the client securely provides the 4-digit physical arrival handshake OTP generated inside their mobile app upon verifying the specialist’s in-person arrival.',
          bodyBn: 'কর্মীর কাজের সময় এবং বিলিং শুধুমাত্র তখনই শুরু হয় যখন গ্রাহক তার প্রাঙ্গণে কর্মীর সশরীরে উপস্থিতি নিশ্চিত করে অ্যাপে প্রদর্শিত ৪-সংখ্যার গোপন আগমন ওটিপি কর্মীকে প্রদান করেন।',
        },
        {
          heading: '3. Transparent Fee Schedule & Cancellations',
          headingBn: '৩. স্বচ্ছ ফি তালিকা ও বাতিল নীতিমালা',
          body: 'Customers pay zero booking surcharge beyond the confirmed job total. Upon OTP-verified job completion, 85% of the agreed job amount is credited to the verified specialist and 15% funds SKAVIA operations, escrow protection, and dispute mediation. Bookings cancelled prior to specialist arrival are eligible for full refund review.',
          bodyBn: 'গ্রাহকদের জন্য কোনো অতিরিক্ত বুকিং সারচার্জ নেই। ওটিপি যাচাইকৃত কাজ সম্পন্নের পর নির্ধারিত মূল্যের ৮৫% কর্মীর প্রাপ্য হিসেবে জমা হয় এবং ১৫% স্ক্যাভিয়া প্ল্যাটফর্ম পরিচালনা ও এস্ক্রো সুরক্ষায় ব্যয় হয়। কর্মী পৌঁছানোর আগে বাতিল করলে সম্পূর্ণ রিফান্ড পর্যালোচনার সুযোগ থাকে।',
        },
        {
          heading: '4. User Conduct, NID Integrity & Workplace Safety',
          headingBn: '৪. আচরণবিধি, এনআইডি ও কর্মক্ষেত্রের নিরাপত্তা',
          body: 'All accounts must maintain truthful identity records. Any harassment, fraudulent NID submission, unauthorized identity sharing, or safety violation results in immediate suspension and legal escalation where required.',
          bodyBn: 'প্রতিটি অ্যাকাউন্টে সঠিক পরিচয় তথ্য থাকতে হবে। যেকোনো হয়রানি, ভুয়া এনআইডি নথি জমা, বা নিরাপত্তা নীতি লঙ্ঘনে তাৎক্ষণিক অ্যাকাউন্ট স্থগিত এবং প্রয়োজনে আইনানুগ ব্যবস্থা গ্রহণ করা হবে।',
        },
        {
          heading: '5. Internal Administrative Governance',
          headingBn: '৫. অভ্যন্তরীণ প্রশাসনিক নীতিমালা',
          body: 'Administrative and staff portal access is strictly invitation-only and restricted to authorized SKAVIA personnel within assigned specialization branches and permission boundaries. All sensitive actions are logged in immutable audit trails.',
          bodyBn: 'প্রশাসনিক ও স্টাফ পোর্টাল শুধুমাত্র আমন্ত্রিত এবং অনুমোদিত কর্মকর্তাদের জন্য উন্মুক্ত। প্রতিটি কার্যকলাপ অপরিবর্তনীয় অডিট ট্রেইলে সংরক্ষিত থাকে এবং কঠোর আরব্যাক নীতি দ্বারা নিয়ন্ত্রিত।',
        },
        {
          heading: '6. Governing Law & Support Contact',
          headingBn: '৬. আইনগত এখতিয়ার ও যোগাযোগ',
          body: 'These Terms & Conditions are governed by the laws of the People’s Republic of Bangladesh (Dhaka jurisdiction). For support, disputes, or legal notices, contact timonbiswas33@gmail.com or open an in-app support ticket.',
          bodyBn: 'এই শর্তাবলী গণপ্রজাতন্ত্রী বাংলাদেশের প্রচলিত আইন (ঢাকা এখতিয়ার) দ্বারা পরিচালিত। যেকোনো সহায়তা বা বিরোধ নিষ্পত্তির জন্য timonbiswas33@gmail.com অথবা ইন-অ্যাপ সাপোর্ট টিকেটের মাধ্যমে যোগাযোগ করুন।',
        },
      ]}
    />
  );
}
