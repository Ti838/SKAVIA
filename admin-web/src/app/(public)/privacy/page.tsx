'use client';

import { LegalDocumentScreen } from '@/features/public-website/LegalDocumentScreen';

export default function PrivacyPolicyPage() {
  return (
    <LegalDocumentScreen
      documentCode="SKV-LEGAL-PRIVACY"
      lastUpdated="December 2026"
      title="SKAVIA Privacy Policy"
      titleBn="স্ক্যাভিয়া গোপনীয়তা নীতি"
      subtitle="Data Protection, Retention & Verification Standards"
      subtitleBn="তথ্য সুরক্ষা, সংরক্ষণ ও যাচাইকরণ নীতিমালা"
      sections={[
        {
          heading: '1. Account & Verification Data',
          headingBn: '১. অ্যাকাউন্ট ও ভেরিফিকেশন তথ্য',
          body: 'SKAVIA collects essential identity details (such as name, email, phone number, service location, and specialist KYC/NID verification documents) solely to coordinate verified service delivery, safety accountability, and lawful escrow settlements within the SKAVIA ecosystem.',
          bodyBn: 'স্ক্যাভিয়া শুধুমাত্র যাচাইকৃত সেবা ডেলিভারি, নিরাপত্তা জবাবদিহিতা ও আইনসম্মত এস্ক্রো সেটেলমেন্ট নিশ্চিত করার উদ্দেশ্যে প্রয়োজনীয় তথ্য (যেমন নাম, ইমেইল, ফোন নম্বর, সেবার অবস্থান এবং কর্মীদের কেওয়াইসি/এনআইডি নথিপত্র) সংগ্রহ করে থাকে।',
        },
        {
          heading: '2. Biometric & Passkey Privacy',
          headingBn: '২. বায়োমেট্রিক ও পাসকি গোপনীয়তা',
          body: 'Administrative hardware or OS biometric authentication relies strictly on standard WebAuthn/FIDO2 public-key cryptography. SKAVIA never captures, transmits, or stores raw fingerprint images, facial scans, or biometric templates on its servers.',
          bodyBn: 'প্রশাসনিক হার্ডওয়্যার বা ওএস বায়োমেট্রিক অথেন্টিকেশন সম্পূর্ণরূপে স্ট্যান্ডার্ড WebAuthn/FIDO2 পাবলিক-কি ক্রিপ্টোগ্রাফির মাধ্যমে পরিচালিত হয়। স্ক্যাভিয়া সার্ভারে কোনো অবস্থাতেই ফিঙ্গারপ্রিন্ট বা ফেসিয়াল স্ক্যান সংরক্ষণ বা প্রেরণ করা হয় না।',
        },
        {
          heading: '3. Data Retention, Security & Account Deletion',
          headingBn: '৩. ডেটা সংরক্ষণ, নিরাপত্তা ও অ্যাকাউন্ট মুছে ফেলা',
          body: 'All network traffic is TLS-encrypted and database rows enforce role-scoped PostgreSQL Row-Level Security (RLS). You control directory visibility and notification consent in Privacy & Security Settings, and you may request account deactivation or permanent deletion at any time.',
          bodyBn: 'সকল ডেটা ট্রান্সফার TLS এনক্রিপ্টেড এবং ডাটাবেজ Row-Level Security (RLS) দ্বারা সুরক্ষিত। আপনি প্রাইভেসি ও নিরাপত্তা সেটিংস থেকে প্রোফাইল দৃশ্যমানতা নিয়ন্ত্রণ করতে পারেন এবং যেকোনো সময় অ্যাকাউন্ট বন্ধ বা স্থায়ীভাবে মুছে ফেলার অনুরোধ করতে পারেন।',
        },
        {
          heading: '4. Support & Data Protection Inquiries',
          headingBn: '৪. সহায়তা ও তথ্য সুরক্ষা জিজ্ঞাসা',
          body: 'For privacy inquiries, data export requests, or account deletion, contact timonbiswas33@gmail.com.',
          bodyBn: 'যেকোনো গোপনীয়তা সংক্রান্ত জিজ্ঞাসা, ডেটা এক্সপোর্ট বা অ্যাকাউন্ট মুছে ফেলার অনুরোধের জন্য timonbiswas33@gmail.com এ যোগাযোগ করুন।',
        },
      ]}
    />
  );
}
