'use client';

import type { ComponentType, ReactNode } from 'react';
import {
  ArrowUpRight,
  Bell,
  BookmarkCheck,
  CalendarClock,
  Camera,
  Check,
  ChevronRight,
  Droplets,
  Hammer,
  Home,
  LayoutGrid,
  Lock,
  MapPin,
  MessageCircle,
  Newspaper,
  Phone,
  Search,
  Send,
  Snowflake,
  Sparkles,
  Star,
  Truck,
  User,
  Wallet,
  Zap,
} from 'lucide-react';

/** Fills that follow the logo's ribbon from royal to mint. */
export const RIBBON = [
  'linear-gradient(140deg,#0245D9,#0134AB)',
  'linear-gradient(140deg,#0176DA,#0150C8)',
  'linear-gradient(140deg,#05A7C9,#0179C6)',
  'linear-gradient(140deg,#0BB5AB,#057F9C)',
] as const;

type Icon = ComponentType<{ className?: string; strokeWidth?: number }>;

/** Phone body. Everything inside is drawn at a fixed 300 px width. */
export function Phone_({ children, className = '' }: { children: ReactNode; className?: string }) {
  return (
    <div
      className={`relative w-[316px] rounded-[46px] bg-[#050B1E] p-2 shadow-[0_2px_0_1px_rgba(255,255,255,0.16)_inset,0_50px_80px_-24px_rgba(1,14,60,0.6)] ${className}`}
    >
      <div className="relative h-[628px] w-[300px] overflow-hidden rounded-[38px] bg-[#F3F7FD] text-[#071433]">
        {children}
      </div>
    </div>
  );
}

function StatusBar({ light = false }: { light?: boolean }) {
  return (
    <div
      className={`flex h-9 items-center justify-between px-6 text-[11px] font-semibold ${light ? 'text-white' : 'text-[#071433]'}`}
    >
      <span>9:41</span>
      <span className="flex items-center gap-1" aria-hidden="true">
        <span className="flex items-end gap-[2px]">
          {[4, 6, 8, 10].map((h) => (
            <i key={h} className="w-[3px] rounded-sm bg-current" style={{ height: h }} />
          ))}
        </span>
        <span className="ml-1 h-[10px] w-5 rounded-[3px] border border-current p-[1px]">
          <i className="block h-full w-3/4 rounded-[1px] bg-current" />
        </span>
      </span>
    </div>
  );
}

function Avatar({ initials, i = 1, size = 40 }: { initials: string; i?: number; size?: number }) {
  return (
    <span
      className="grid shrink-0 place-items-center rounded-full font-heading text-[13px] font-bold text-white"
      style={{ width: size, height: size, background: RIBBON[i % 4] }}
    >
      {initials}
    </span>
  );
}

const QUICK: Array<[string, Icon]> = [
  ['Electrical', Zap],
  ['AC service', Snowflake],
  ['Plumbing', Droplets],
  ['Carpentry', Hammer],
  ['Cleaning', Sparkles],
  ['CCTV', Camera],
  ['Moving', Truck],
  ['See all', LayoutGrid],
];

function TabBar({ active = 0 }: { active?: number }) {
  const tabs: Array<[string, Icon]> = [
    ['Home', Home],
    ['Services', LayoutGrid],
    ['Messages', MessageCircle],
    ['Feed', Newspaper],
    ['Profile', User],
  ];
  return (
    <div className="absolute inset-x-0 bottom-0 flex h-[62px] items-start justify-around bg-white pt-2 shadow-[0_-8px_24px_rgba(7,20,51,0.07)]">
      {tabs.map(([label, I], i) => (
        <span
          key={label}
          className={`flex w-14 flex-col items-center gap-1 text-[9.5px] font-semibold ${i === active ? 'text-[#0145C9]' : 'text-[#6C7A99]'}`}
        >
          <I className="h-5 w-5" strokeWidth={i === active ? 2.6 : 2} />
          {label}
        </span>
      ))}
    </div>
  );
}

export function HomeScreen() {
  return (
    <>
      <div className="relative h-[214px] overflow-hidden rounded-b-[28px] bg-[#0134AB] text-white">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/images/brand-ribbon.webp" alt="" className="absolute -right-14 -top-20 w-[250px] opacity-90" />
        <div className="absolute inset-0 bg-[linear-gradient(90deg,#0134AB_38%,rgba(1,52,171,0)_85%)]" />
        <div className="relative">
          <StatusBar light />
          <div className="flex items-center gap-2.5 px-4 pt-1">
            <Avatar initials="NA" i={3} size={38} />
            <div className="min-w-0 flex-1">
              <p className="font-heading text-[14px] font-bold leading-tight">Hello, Nadia</p>
              <p className="flex items-center gap-1 text-[10.5px] text-blue-100">
                <MapPin className="h-3 w-3" /> Dhanmondi, Dhaka
              </p>
            </div>
            <span className="relative grid h-9 w-9 place-items-center rounded-full bg-white/20">
              <Bell className="h-[18px] w-[18px]" />
              <i className="absolute right-2 top-2 h-2 w-2 rounded-full bg-[#15E7CA]" />
            </span>
          </div>
          <p className="px-4 pt-4 font-heading text-[19px] font-bold leading-[1.15]">What needs fixing?</p>
        </div>
      </div>
      <div className="relative -mt-12 mx-4 flex h-12 items-center gap-2.5 rounded-2xl bg-white px-4 text-[12.5px] text-[#6C7A99] shadow-[0_10px_24px_-8px_rgba(1,30,110,0.28)]">
        <Search className="h-[18px] w-[18px] text-[#0145C9]" /> Search a service or problem
      </div>
      <div className="mx-4 mt-3 grid grid-cols-4 gap-y-3 rounded-2xl bg-white px-2 py-3.5">
        {QUICK.map(([label, I], i) => (
          <span key={label} className="flex flex-col items-center gap-1.5 text-[10px] font-semibold">
            <span className="grid h-11 w-11 place-items-center rounded-full text-white" style={{ background: RIBBON[i % 4] }}>
              <I className="h-5 w-5" strokeWidth={2.2} />
            </span>
            {label}
          </span>
        ))}
      </div>
      <div className="mx-4 mt-3 rounded-2xl bg-white p-3.5">
        <div className="flex items-center gap-2.5">
          <Avatar initials="RU" size={36} />
          <div className="min-w-0 flex-1">
            <p className="text-[12.5px] font-bold">AC servicing</p>
            <p className="text-[10.5px] text-[#52607F]">Rahim Uddin, today 3:00 PM</p>
          </div>
          <span className="rounded-full bg-[#DDFBF6] px-2 py-1 text-[9.5px] font-bold text-[#006B62]">On the way</span>
        </div>
        <RibbonProgress step={1} className="mt-3" />
      </div>
      <div className="mx-4 mt-3 flex items-center gap-3 overflow-hidden rounded-2xl bg-[#15E7CA] p-3.5 text-[#042A3A]">
        <Lock className="h-7 w-7 shrink-0" />
        <p className="text-[11.5px] font-semibold leading-snug">Your payment is held until you have checked the work.</p>
      </div>
      <TabBar />
    </>
  );
}

/** Three people-dots on one ribbon, ending in the logo's arrow. */
export function RibbonProgress({ step, className = '' }: { step: number; className?: string }) {
  const pct = [12, 44, 76, 100][step] ?? 0;
  return (
    <div className={`relative h-4 ${className}`} aria-hidden="true">
      <i className="absolute inset-x-0 top-1.5 h-1 rounded-full bg-[#DFE7F4]" />
      <i
        className="absolute left-0 top-1.5 h-1 rounded-full bg-[linear-gradient(90deg,#0134AB,#05A7C9,#15E7CA)] transition-[width] duration-700"
        style={{ width: `${pct}%` }}
      />
      {[0, 1, 2].map((i) => (
        <i
          key={i}
          className="absolute top-0 h-4 w-4 rounded-full border-[3px] border-white transition-colors duration-500"
          style={{ left: `${i * 38 + 2}%`, background: i <= step ? ['#0134AB', '#0292D4', '#10CFC2'][i] : '#C5D0E4' }}
        />
      ))}
      <ArrowUpRight
        className={`absolute -right-1 -top-1 h-6 w-6 transition-colors duration-500 ${step > 2 ? 'text-[#0BBFB0]' : 'text-[#C5D0E4]'}`}
        strokeWidth={3}
      />
    </div>
  );
}

function ScreenTitle({ children }: { children: ReactNode }) {
  return (
    <>
      <StatusBar />
      <p className="px-5 pb-3 pt-1 font-heading text-[17px] font-bold">{children}</p>
    </>
  );
}

export function RequestScreen() {
  return (
    <>
      <ScreenTitle>Request a service</ScreenTitle>
      <div className="space-y-3 px-4">
        <div className="flex gap-2">
          {['AC service', 'Electrical', 'Plumbing'].map((t, i) => (
            <span
              key={t}
              className={`rounded-full px-3 py-2 text-[11px] font-bold ${i === 0 ? 'bg-[#0145C9] text-white' : 'bg-white text-[#52607F]'}`}
            >
              {t}
            </span>
          ))}
        </div>
        <div className="rounded-2xl bg-white p-4">
          <p className="text-[10.5px] font-semibold text-[#6C7A99]">What is wrong?</p>
          <p className="mt-1.5 text-[13px] leading-snug">The bedroom AC runs but does not cool. It also drips water inside.</p>
          <div className="mt-3 flex gap-2">
            <span className="relative h-16 w-20 overflow-hidden rounded-xl bg-[#CFE3F6]">
              <i className="absolute inset-x-2 top-3 h-6 rounded-md bg-white shadow-sm" />
              <i className="absolute inset-x-4 top-[30px] h-[3px] rounded bg-[#9DB7D6]" />
              <i className="absolute bottom-3 left-8 h-2 w-2 rounded-full bg-[#0292D4]" />
            </span>
            <span className="grid h-16 w-16 place-items-center rounded-xl bg-[#EDF3FC] text-[#0145C9]">
              <Camera className="h-5 w-5" />
            </span>
          </div>
        </div>
        <div className="rounded-2xl bg-white">
          {(
            [
              [MapPin, 'House 12, Road 5', 'Dhanmondi, Dhaka'],
              [CalendarClock, 'Today, 3:00 PM', 'Within 2 hours'],
              [Wallet, 'About ৳1,200 to ৳1,800', 'Agree the final price in chat'],
            ] as Array<[Icon, string, string]>
          ).map(([I, a, b], i) => (
            <div key={a} className={`flex items-center gap-3 p-3.5 ${i ? 'border-t border-[#E6EDF7]' : ''}`}>
              <span className="grid h-9 w-9 place-items-center rounded-full text-white" style={{ background: RIBBON[i] }}>
                <I className="h-[17px] w-[17px]" />
              </span>
              <span className="flex-1">
                <span className="block text-[12.5px] font-bold">{a}</span>
                <span className="block text-[10.5px] text-[#52607F]">{b}</span>
              </span>
              <ChevronRight className="h-4 w-4 text-[#9AA8C2]" />
            </div>
          ))}
        </div>
      </div>
      <div className="absolute inset-x-4 bottom-6 grid h-[50px] place-items-center rounded-2xl bg-[#0145C9] text-[14px] font-bold text-white">
        Send request
      </div>
    </>
  );
}

export function QuoteScreen() {
  return (
    <>
      <StatusBar />
      <div className="flex items-center gap-3 px-4 pb-3 pt-1">
        <Avatar initials="RU" size={42} />
        <div className="flex-1">
          <p className="font-heading text-[14.5px] font-bold leading-tight">Rahim Uddin</p>
          <p className="flex items-center gap-1 text-[10.5px] text-[#52607F]">
            <Star className="h-3 w-3 fill-[#F2A100] text-[#F2A100]" /> 4.8, AC technician
          </p>
        </div>
        <span className="grid h-9 w-9 place-items-center rounded-full bg-white text-[#0145C9]">
          <Phone className="h-[17px] w-[17px]" />
        </span>
      </div>
      <div className="flex h-[500px] flex-col gap-2.5 bg-white px-4 pt-4 text-[12.5px] leading-snug">
        <p className="max-w-[78%] self-end rounded-2xl rounded-br-md bg-[#0145C9] px-3.5 py-2.5 text-white">
          It drips when it runs at night. Can you come today?
        </p>
        <p className="max-w-[78%] rounded-2xl rounded-bl-md bg-[#EDF3FC] px-3.5 py-2.5">
          Yes, 3 PM. The drain is likely blocked. I will clean it and check the gas.
        </p>
        <div className="w-[88%] overflow-hidden rounded-2xl border border-[#D6E2F3]">
          <div className="bg-[linear-gradient(100deg,#0134AB,#0179C6_60%,#05A7C9)] px-4 py-3 text-white">
            <p className="text-[10.5px] font-semibold text-blue-100">Price offer</p>
            <p className="font-heading text-[26px] font-bold leading-tight">৳1,500</p>
          </div>
          <div className="space-y-1.5 px-4 py-3 text-[11.5px]">
            {[
              ['Cleaning and drain', '৳900'],
              ['Gas top-up', '৳600'],
            ].map(([a, b]) => (
              <p key={a} className="flex justify-between">
                <span className="text-[#52607F]">{a}</span>
                <b>{b}</b>
              </p>
            ))}
            <div className="flex gap-2 pt-1.5">
              <span className="flex-1 rounded-xl bg-[#0145C9] py-2.5 text-center font-bold text-white">Accept</span>
              <span className="flex-1 rounded-xl bg-[#EDF3FC] py-2.5 text-center font-bold text-[#0145C9]">Counter</span>
            </div>
          </div>
        </div>
      </div>
      <div className="absolute inset-x-0 bottom-0 flex items-center gap-2 bg-white px-4 pb-5 pt-2">
        <span className="flex h-11 flex-1 items-center rounded-full bg-[#EDF3FC] px-4 text-[12px] text-[#6C7A99]">Message</span>
        <span className="grid h-11 w-11 place-items-center rounded-full bg-[#0145C9] text-white">
          <Send className="h-[18px] w-[18px]" />
        </span>
      </div>
    </>
  );
}

export function TrackScreen() {
  const rows: Array<[string, string, boolean]> = [
    ['Request sent', 'Today, 11:20 AM', true],
    ['Accepted by Rahim', 'Price agreed at ৳1,500', true],
    ['Work in progress', 'Started at 3:05 PM', true],
    ['Finished', 'Check the work first', false],
  ];
  return (
    <>
      <ScreenTitle>Your booking</ScreenTitle>
      <div className="space-y-3 px-4">
        <div className="relative overflow-hidden rounded-3xl bg-[#0134AB] p-4 text-white">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/images/brand-ribbon.webp" alt="" className="absolute -right-10 -top-10 w-40 opacity-80" />
          <div className="relative">
            <p className="text-[11px] font-semibold text-blue-100">Held safely by SKAVIA</p>
            <p className="font-heading text-[32px] font-bold leading-tight">৳1,500</p>
            <p className="mt-1 max-w-[150px] text-[11px] leading-snug text-blue-50">Released only when you share your code.</p>
          </div>
        </div>
        <div className="flex items-center gap-3 rounded-2xl bg-white p-3.5">
          <Avatar initials="RU" size={42} />
          <div className="flex-1">
            <p className="text-[13px] font-bold">Rahim Uddin</p>
            <p className="text-[10.5px] text-[#52607F]">AC technician</p>
          </div>
          {[Phone, MessageCircle].map((I, i) => (
            <span key={i} className="grid h-9 w-9 place-items-center rounded-full bg-[#EDF3FC] text-[#0145C9]">
              <I className="h-4 w-4" />
            </span>
          ))}
        </div>
        <div className="rounded-2xl bg-white p-4">
          {rows.map(([a, b, done], i) => (
            <div key={a} className="relative flex gap-3 pb-4 last:pb-0">
              {i < 3 && (
                <i
                  className="absolute left-[11px] top-6 h-full w-[3px] rounded"
                  style={{
                    background: i < 2 ? ['linear-gradient(#0134AB,#0292D4)', 'linear-gradient(#0292D4,#10CFC2)'][i] : '#DFE7F4',
                  }}
                />
              )}
              <span
                className="relative grid h-[25px] w-[25px] shrink-0 place-items-center rounded-full text-white"
                style={{ background: done ? ['#0134AB', '#0292D4', '#0BBFB0'][i] : '#C5D0E4' }}
              >
                {done ? <Check className="h-3.5 w-3.5" strokeWidth={3.5} /> : <ArrowUpRight className="h-3.5 w-3.5" strokeWidth={3} />}
              </span>
              <span>
                <span className="block text-[12.5px] font-bold">{a}</span>
                <span className="block text-[10.5px] text-[#52607F]">{b}</span>
              </span>
            </div>
          ))}
        </div>
      </div>
      <TabBar active={0} />
    </>
  );
}

export function DoneScreen() {
  return (
    <div className="relative h-full overflow-hidden bg-[#0134AB] text-white">
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src="/images/brand-ribbon.webp" alt="" className="absolute -left-10 -top-6 w-[420px] max-w-none" />
      <div className="relative flex h-full flex-col">
        <StatusBar light />
        <div className="mt-auto rounded-t-[30px] bg-white px-5 pb-7 pt-6 text-[#071433]">
          <p className="font-heading text-[21px] font-bold leading-tight">Happy with the work?</p>
          <p className="mt-1.5 text-[12px] leading-snug text-[#52607F]">Give Rahim this code. It releases the payment.</p>
          <div className="mt-4 flex justify-between">
            {['7', '3', '9', '1'].map((n, i) => (
              <span
                key={i}
                className="grid h-[58px] w-[56px] place-items-center rounded-2xl font-heading text-[26px] font-bold text-white"
                style={{ background: RIBBON[i] }}
              >
                {n}
              </span>
            ))}
          </div>
          <div className="mt-5 flex items-center justify-between rounded-2xl bg-[#EDF3FC] px-4 py-3 text-[12px]">
            <span className="text-[#52607F]">Rahim receives</span>
            <b className="font-heading text-[16px]">৳1,275</b>
          </div>
          <div className="mt-3 flex items-center justify-center gap-1 text-[#F2A100]" aria-hidden="true">
            {[1, 2, 3, 4, 5].map((n) => (
              <Star key={n} className="h-7 w-7 fill-current" />
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

export function WorkerScreen() {
  return (
    <>
      <div className="relative h-[236px] overflow-hidden rounded-b-[28px] bg-[#0134AB] text-white">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/images/brand-ribbon.webp" alt="" className="absolute -right-10 -top-6 w-[230px]" />
        <div className="absolute inset-0 bg-[linear-gradient(90deg,#0134AB_40%,rgba(1,52,171,0)_90%)]" />
        <div className="relative">
          <StatusBar light />
          <div className="flex items-center justify-between px-4 pt-1">
            <p className="font-heading text-[14px] font-bold">Rahim Uddin</p>
            <span className="flex items-center gap-1.5 rounded-full bg-[#15E7CA] px-2.5 py-1 text-[10px] font-bold text-[#042A3A]">
              <i className="h-1.5 w-1.5 rounded-full bg-[#042A3A]" /> Available
            </span>
          </div>
          <p className="px-4 pt-6 text-[11px] font-semibold text-blue-100">Ready to withdraw</p>
          <p className="px-4 font-heading text-[36px] font-bold leading-tight">৳12,450</p>
          <div className="flex gap-2 px-4 pt-3 text-[11px] font-bold">
            <span className="rounded-xl bg-white px-4 py-2 text-[#0134AB]">Withdraw</span>
            <span className="rounded-xl bg-white/20 px-4 py-2">History</span>
          </div>
        </div>
      </div>
      <div className="mx-4 mt-3 rounded-2xl bg-white p-4">
        <p className="text-[12.5px] font-bold">This week</p>
        <div className="mt-3 flex h-20 items-end justify-between gap-2" aria-hidden="true">
          {[34, 58, 22, 70, 46, 92, 12].map((h, i) => (
            <span key={i} className="flex flex-1 flex-col items-center gap-1.5">
              <i
                className="w-full rounded-md"
                style={{ height: h * 0.62, background: i === 5 ? 'linear-gradient(#15E7CA,#05A7C9)' : '#C9DBF5' }}
              />
              <span className="text-[9px] font-semibold text-[#6C7A99]">{'SSMTWTF'[i]}</span>
            </span>
          ))}
        </div>
      </div>
      <div className="mx-4 mt-3 rounded-2xl bg-white p-4">
        <div className="flex items-start justify-between">
          <div>
            <p className="text-[13px] font-bold">Kitchen wiring</p>
            <p className="mt-0.5 flex items-center gap-1 text-[10.5px] text-[#52607F]">
              <MapPin className="h-3 w-3" /> Lalmatia, 1.8 km
            </p>
          </div>
          <b className="font-heading text-[15px] text-[#0145C9]">৳2,200</b>
        </div>
        <div className="mt-3 flex gap-2 text-[12px] font-bold">
          <span className="flex-1 rounded-xl bg-[#0145C9] py-2.5 text-center text-white">Accept job</span>
          <span className="flex-1 rounded-xl bg-[#EDF3FC] py-2.5 text-center text-[#0145C9]">Decline</span>
        </div>
      </div>
      <div className="mx-4 mt-3 flex items-center gap-2 text-[11px] font-semibold text-[#52607F]">
        <BookmarkCheck className="h-4 w-4 text-[#0BBFB0]" /> You keep 85% of each job
      </div>
      <TabBar />
    </>
  );
}
