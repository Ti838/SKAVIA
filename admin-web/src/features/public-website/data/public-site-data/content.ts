import {
  BadgeCheck,
  CalendarClock,
  KeyRound,
  Users,
} from 'lucide-react';

export function getBusinessHighlights(isBengali = false): string[] {
  return isBengali
    ? [
        'একক প্রাতিষ্ঠানিক দায়িত্বে একাধিক শাখার সমন্বয়ে মাল্টি-ট্রেড টিম গঠন',
        'দায়িত্বপ্রাপ্ত টিম লিডারের প্রত্যক্ষ তত্ত্বাবধান, সময়সূচি ও মান নিয়ন্ত্রণ',
        'ধাপভিত্তিক মাইলস্টোন অগ্রগতি, প্রাতিষ্ঠানিক ইনভয়েস ও লিখিত সাইন-অফ',
      ]
    : [
        'Tell us about your project',
        'Get a team that fits the work',
        'Agree milestones and payments in advance',
      ];
}

export const BUSINESS_HIGHLIGHTS = getBusinessHighlights(false);

export function getWorkerOnboardingSteps(isBengali = false): Array<{
  step: string;
  detail: string;
}> {
  return [
    {
      step: isBengali ? 'ধাপ ১ · অ্যাপ ইনস্টল ও সাইন আপ' : '1. Get the app',
      detail: isBengali
        ? 'স্ক্যাভিয়া অ্যাপটি ডাউনলোড করুন এবং গুগল, ফোন ওটিপি অথবা ইমেইল দিয়ে সাইন আপ করুন।'
        : 'Install SKAVIA and create your account.',
    },
    {
      step: isBengali ? 'ধাপ ২ · ওয়ার্কার মোডে যান ও তথ্য জমা দিন' : '2. Add your details',
      detail: isBengali
        ? 'প্রয়োজনীয় পরিচয়, দক্ষতা ও লোকেশন তথ্য প্রশাসনিক পর্যালোচনার জন্য জমা দিন।'
        : 'Choose worker mode, then add your skills, area and ID for review.',
    },
    {
      step: isBengali ? 'ধাপ ৩ · কাজ গ্রহণ করুন ও টিম লিডার হোন' : '3. Take jobs',
      detail: isBengali
        ? 'অনুমোদনের পর কাজ ও টিম ফিচারের জন্য অ্যাপে দেওয়া অনুমতি অনুসরণ করুন।'
        : 'After your profile is reviewed, you can accept jobs near you.',
    },
    {
      step: isBengali ? 'ধাপ ৪ · ৮৫% ডিফল্ট শেয়ার ও সেটেলমেন্ট' : '4. Keep 85%',
      detail: isBengali
        ? 'বর্তমান ডিফল্ট ৮৫% কর্মী / ১৫% প্ল্যাটফর্ম / ০% ব্রোকার। নতুন বুকিংয়ে কোম্পানির অনুমোদিত কমিশন রুলে হার বদলাতে পারে; আপনার শেয়ার বুকিংয়ে সংরক্ষিত হার থেকে হিসাব হয়। পেআউট ফাইন্যান্স রিভিউয়ের পর প্রক্রিয়া হয়।'
        : 'You normally keep 85% of each job. The rate is saved with the booking, and our finance team reviews payouts.',
    },
  ];
}

export const WORKER_ONBOARDING_STEPS = getWorkerOnboardingSteps(false);

export function getFaqItems(isBengali = false): Array<{
  q: string;
  a: string;
}> {
  return [
    {
      q: isBengali
        ? 'স্ক্যাভিয়া কি একটি উন্মুক্ত ফ্রিল্যান্স মার্কেটপ্লেস নাকি সরাসরি পরিচালিত সেবা প্ল্যাটফর্ম?'
        : 'What is SKAVIA?',
      a: isBengali
        ? 'স্ক্যাভিয়া দক্ষ কাজের জন্য বুকিং অ্যাপ। আপনি কাজের অনুরোধ পাঠান, বিশেষজ্ঞের সাথে দাম ঠিক করেন এবং শেষ পর্যন্ত কাজের অগ্রগতি দেখেন।'
        : 'SKAVIA is an app for booking skilled work. You send a request, agree the price with a specialist and follow the job until it is finished.',
    },
    {
      q: isBengali
        ? 'গ্রাহক ও কর্মীরা কীভাবে স্ক্যাভিয়ায় নিবন্ধন বা সেবা গ্রহণ শুরু করবেন?'
        : 'How do I start?',
      a: isBengali
        ? 'সকল গ্রাহক সেবা অর্ডার, প্রজেক্ট সমন্বয় এবং কর্মীদের নিবন্ধন সম্পূর্ণভাবে অফিসিয়াল স্ক্যাভিয়া মোবাইল অ্যাপের মাধ্যমে সম্পন্ন হয় (একটি অ্যাপেই ক্লায়েন্ট মোড এবং কেওয়াইসি যাচাইকৃত ওয়ার্কার মোড অন্তর্ভুক্ত)। ওয়েবসাইটে কোনো উন্মুক্ত পাবলিক অ্যাকাউন্ট খোলার প্রয়োজন নেই।'
        : 'Install the SKAVIA app and create an account. Customers and specialists use the same app.',
    },
    {
      q: isBengali
        ? 'স্ক্যাভিয়ার ৮টি বিশেষায়িত অপারেশনাল শাখা কী কী?'
        : 'What kinds of work do you cover?',
      a: isBengali
        ? 'স্ক্যাভিয়ার ৮টি অভ্যন্তরীণ শাখা হলো: হোম, এগ্রিকালচার, টেকনিক্যাল, লজিস্টিকস, ডিজিটাল, বিজনেস, কনস্ট্রাকশন এবং ইভেন্টস। এগুলো পৃথক কোনো বাইরের কোম্পানি নয়, বরং স্ক্যাভিয়ার কেন্দ্রীয় তত্ত্বাবধানে পরিচালিত অপারেশনাল ইউনিট।'
        : 'We have eight branches: Home, Agriculture, Technical, Logistics, Digital, Business, Construction and Events.',
    },
    {
      q: isBengali
        ? 'দক্ষ পেশাজীবী ও কারিগররা কীভাবে স্ক্যাভিয়ায় কর্মী হিসেবে যুক্ত হবেন?'
        : 'How do I join as a specialist?',
      a: isBengali
        ? 'অ্যাপে Worker Mode থাকলে সেখানে চাওয়া পরিচয় ও দক্ষতার তথ্য জমা দিন। SKAVIA-র review ও account status অনুযায়ী assignment পাওয়া যেতে পারে। সরকারি biometric বা NID database verification-এর দাবি করা হচ্ছে না।'
        : 'Create an account in the app, choose worker mode and add your ID and skills. You can take jobs after our team reviews your profile. This review is not a government identity check.',
    },
  ];
}
