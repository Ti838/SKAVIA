import {
  Briefcase,
  Cpu,
  HardHat,
  Home,
  Sparkles,
  Sprout,
  Truck,
  Zap,
} from 'lucide-react';

export interface SpecializationBranch {
  code: string;
  name: string;
  tagline: string;
  scope: string;
  examples: string[];
  accent: string;
  icon: typeof Zap;
}

export function getSpecializationBranches(isBengali = false): SpecializationBranch[] {
  return [
    {
      code: 'HOME',
      name: isBengali ? 'স্ক্যাভিয়া হোম' : 'SKAVIA Home',
      tagline: isBengali ? 'আবাসিক সমাধান ও নির্ভরযোগ্য মেরামত' : 'Residential Solutions & Maintenance',
      scope: isBengali
        ? 'প্লাম্বিং, ওয়াটারপ্রুফিং, ইন্টেরিয়র ফিনিশিং, কাঠমিস্ত্রি ও হোম অ্যাপ্লায়েন্স মেরামতের জন্য যাচাইকৃত টেকনিশিয়ান।'
        : 'Service categories and availability are managed through the SKAVIA catalog.',
      examples: isBengali
        ? ['স্যানিটারি ডায়াগনস্টিকস', 'হোম ওয়্যারিং ও ইনভার্টার', 'কার্পেন্ট্রি ও ফিনিশিং']
        : ['Sanitary Diagnostics', 'Home Wiring & Inverter', 'Carpentry & Finishing'],
      accent: '#15E7CA',
      icon: Home,
    },
    {
      code: 'AGRI',
      name: isBengali ? 'স্ক্যাভিয়া এগ্রিকালচার' : 'SKAVIA Agriculture',
      tagline: isBengali ? 'কৃষি অবকাঠামো ও কৃষি-প্রযুক্তি পরিচালনা' : 'Farm Infrastructure & Agri-Tech Ops',
      scope: isBengali
        ? 'সেচ ব্যবস্থা স্থাপন, কৃষি যন্ত্রপাতি সার্ভিসিং, কোল্ড-চেইন সহায়তা ও মাঠ পর্যায়ের অপারেশন।'
        : 'Irrigation setups, agricultural machinery servicing, cold-chain support & seasonal field execution.',
      examples: isBengali
        ? ['পাম্প ও সেচ ব্যবস্থা', 'কৃষি যন্ত্রপাতি মেরামত', 'সংরক্ষণাগার ও ইউটিলিটি']
        : ['Pump & Irrigation Systems', 'Agri-Machinery Repair', 'Storage & Utility Ops'],
      accent: '#22C55E',
      icon: Sprout,
    },
    {
      code: 'TECH',
      name: isBengali ? 'স্ক্যাভিয়া টেকনিক্যাল' : 'SKAVIA Technical',
      tagline: isBengali ? 'ইলেকট্রিক্যাল, এইচভিএসি ও সিকিউরিটি সিস্টেম' : 'Electrical, HVAC & Security Systems',
      scope: isBengali
        ? 'শিল্প ও আবাসিক এইচভিএসি/এসি সার্ভিসিং, পাওয়ার বোর্ড, সিসিটিভি গ্রিড ও স্ট্রাকচার্ড ক্যাবলিং।'
        : 'Industrial & residential HVAC servicing, industrial power boards, CCTV grids & structured cabling.',
      examples: isBengali
        ? ['চিলার ও ভিআরএফ এইচভিএসি', 'সিসিটিভি ও অ্যাক্সেস সিকিউরিটি', 'ইলেক্ট্রোমেকানিক্যাল ডায়াগনস্টিকস']
        : ['Chiller & VRF HVAC', 'CCTV & Access Security', 'Electromechanical Diagnostics'],
      accent: '#3898EC',
      icon: Zap,
    },
    {
      code: 'LOGI',
      name: isBengali ? 'স্ক্যাভিয়া লজিস্টিকস' : 'SKAVIA Logistics',
      tagline: isBengali ? 'টেকনিক্যাল ডিসপ্যাচ ও ফিল্ড সরঞ্জাম সরবরাহ' : 'Technical Dispatch & Field Supply',
      scope: isBengali
        ? 'যন্ত্রপাতি স্থানান্তর, ওয়্যারহাউস সেটআপ লজিস্টিকস, সাইট মেটেরিয়াল পরিবহন ও অপারেশনাল সমন্বয়।'
        : 'Equipment shifting, warehouse setup logistics, field material movement & operational coordination.',
      examples: isBengali
        ? ['সাইট সরঞ্জাম স্থানান্তর', 'ওয়্যারহাউস কমিশনিং', 'ফিল্ড মেটেরিয়াল সরবরাহ']
        : ['Site Equipment Shifting', 'Warehouse Commissioning', 'Field Material Runner Ops'],
      accent: '#F59E0B',
      icon: Truck,
    },
    {
      code: 'DIGI',
      name: isBengali ? 'স্ক্যাভিয়া ডিজিটাল' : 'SKAVIA Digital',
      tagline: isBengali ? 'আইটি সিস্টেম, পিওএস ও স্মার্ট নেটওয়ার্ক' : 'IT Systems, POS & Smart Deployment',
      scope: isBengali
        ? 'অফিস নেটওয়ার্ক সেটআপ, পিওএস হার্ডওয়্যার রোলআউট, সার্ভার র্যাক ক্যাবলিং ও ওয়ার্কস্টেশন প্রস্তুতি।'
        : 'Office network deployments, POS hardware rollouts, server rack cabling & workstation readiness.',
      examples: isBengali
        ? ['পিওএস ও টার্মিনাল সেটআপ', 'ল্যান ও ওয়াই-ফাই মেশ', 'স্মার্ট অটোমেশন হার্ডওয়্যার']
        : ['POS & Terminal Rollout', 'LAN / Wi-Fi Mesh', 'Smart Automation Hardware'],
      accent: '#8B5CF6',
      icon: Cpu,
    },
    {
      code: 'BIZ',
      name: isBengali ? 'স্ক্যাভিয়া বিজনেস' : 'SKAVIA Business',
      tagline: isBengali ? 'এসএমই কর্মক্ষেত্র ও বাণিজ্যিক রক্ষণাবেক্ষণ' : 'SME Workspaces & Commercial Upkeep',
      scope: isBengali
        ? 'নিয়মিত ফ্যাসিলিটি সার্ভিসিং, রিটেইল শপ মেইনটেন্যান্স ও সমন্বিত বাণিজ্যিক প্রকল্প পরিচালনা।'
        : 'Recurring facility servicing, retail store maintenance & coordinated commercial project operations.',
      examples: isBengali
        ? ['রিটেইল ফিট-আউট সাপোর্ট', 'প্রতিরোধমূলক মেইনটেন্যান্স এসএলএ', 'মাল্টি-সাইট বাণিজ্যিক অপারেশন']
        : ['Service inquiries', 'Scope review', 'Availability confirmation'],
      accent: '#EC4899',
      icon: Briefcase,
    },
    {
      code: 'CONS',
      name: isBengali ? 'স্ক্যাভিয়া কনস্ট্রাকশন' : 'SKAVIA Construction',
      tagline: isBengali ? 'সিভিল সংস্কার, রাজমিস্ত্রি ও মেটাল ফ্যাব্রিকেশন' : 'Civil Renovation, Masonry & Fabrication',
      scope: isBengali
        ? 'টিম লিডারের প্রত্যক্ষ তত্ত্বাবধানে স্ট্রাকচারাল মেরামত, স্টিল ওয়ার্ক ও ফিনিশিংয়ের সাইট টিম।'
        : 'Managed site teams led by an assigned Team Leader for structural repair, steel work & finishes.',
      examples: isBengali
        ? ['টার্নকি ইন্টেরিয়র ফিট-আউট', 'স্টিল ও মেটাল ফ্যাব্রিকেশন', 'সিভিল ও স্ট্রাকচারাল মেরামত']
        : ['Turnkey Interior Fit-Out', 'Steel & Metal Fabrication', 'Civil & Structural Repair'],
      accent: '#F97316',
      icon: HardHat,
    },
    {
      code: 'EVNT',
      name: isBengali ? 'স্ক্যাভিয়া ইভেন্টস' : 'SKAVIA Events',
      tagline: isBengali ? 'স্টেজ রিগিং, অডিও-ভিজ্যুয়াল ও টেকনিক্যাল অপারেশন' : 'Stage Rigging, AV & Technical Ops',
      scope: isBengali
        ? 'সাউন্ড ইঞ্জিনিয়ারিং, এলইডি ও লাইটিং গ্রিড, পাওয়ার ব্যাকআপ ও ভেন্যু প্রস্তুতির জন্য সমন্বিত দল।'
        : 'Coordinated crews for sound engineering, LED/lighting grids, power backup & venue readiness.',
      examples: isBengali
        ? ['স্টেজ ও ট্রাস রিগিং', 'লাইভ এভি ও লাইটিং কন্ট্রোল', 'ডেডিকেটেড অন-সাইট ক্রু']
        : ['Stage & Truss Rigging', 'Live AV & Lighting Ops', 'Dedicated On-Site Crew'],
      accent: '#06B6D4',
      icon: Sparkles,
    },
  ];
}

export const SPECIALIZATION_BRANCHES = getSpecializationBranches(false);
