'use client';

import { useEffect, useRef, useState } from 'react';
import Link from 'next/link';
import { ArrowRight, ArrowUpRight, Check, Lock, Pause, Play, Plus, ShieldCheck, Wallet } from 'lucide-react';
import { SakugaLink } from '@/components/sakuga';
import { SKAVIA_SUPPORT_PHONE_DISPLAY, SKAVIA_SUPPORT_PHONE_TEL } from '@/lib/public-contact';
import { CinematicStoryModal } from './CinematicStoryModal';
import {
  DoneScreen,
  HomeScreen,
  Phone_ as Phone,
  QuoteScreen,
  RequestScreen,
  TrackScreen,
  WorkerScreen,
} from './brand/AppPreview';
import { BRANCH_FILL, BranchArt } from './brand/BranchArt';
import { ProjectBoard } from './brand/ProjectBoard';
import type { DbBranchRow } from '../data/services-catalog-data';
import { getBranchSlugForCode } from '../data/branch-landing-data';
import { getFaqItems } from '../data/public-site-data';

const WRAP = 'mx-auto max-w-7xl px-5 sm:px-8';
const H2 =
  'font-heading text-[2rem] font-extrabold leading-[1.08] tracking-tight text-balance sm:text-[2.6rem] lg:text-5xl';

/** The eight branches each have their own page, so they can always be listed. */
const BRANCHES: Record<string, { name: string; work: string }> = {
  HOME: { name: 'Home', work: 'Plumbing, cleaning, carpentry' },
  TECH: { name: 'Technical', work: 'AC, electrical, CCTV' },
  CONS: { name: 'Construction', work: 'Renovation, masonry, steel' },
  LOGI: { name: 'Logistics', work: 'Moving and equipment transport' },
  DIGI: { name: 'Digital', work: 'Networks, POS, office IT' },
  BIZ: { name: 'Business', work: 'Shop and office maintenance' },
  AGRI: { name: 'Agriculture', work: 'Pumps, irrigation, machinery' },
  EVNT: { name: 'Events', work: 'Stage, sound, lighting' },
};

export function HomeHero() {
  const [storyOpen, setStoryOpen] = useState(false);

  return (
    <section className="relative isolate overflow-hidden bg-[#0134AB] text-white">
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        src="/images/brand-ribbon.webp"
        alt=""
        className="pointer-events-none absolute -right-[42%] top-[31rem] -z-10 w-[150%] max-w-none sm:-right-[12%] sm:top-[14rem] sm:w-[92%] lg:-right-[5%] lg:-top-[7rem] lg:w-[62%] xl:right-0 xl:w-[56rem]"
      />
      <div className={`${WRAP} grid lg:min-h-[calc(100svh-4rem)] lg:max-h-[45rem] lg:grid-cols-[1.08fr_1fr] lg:items-center lg:gap-8`}>
        <div className="pb-8 pt-10 sm:pt-14 lg:self-center lg:py-8 xl:py-12">
          <h1 className="max-w-[13ch] font-heading text-[2.45rem] font-extrabold leading-[1.03] tracking-[-0.03em] sm:text-5xl lg:text-[clamp(2.85rem,4.7vw,4.35rem)]">
            Skilled help for your home and business.
          </h1>
          <p className="mt-4 max-w-[32rem] text-base leading-relaxed text-blue-50 sm:mt-5 sm:text-lg lg:text-[1.125rem]">
            Tell us the job and agree the price. Your payment is released only after you have checked the work.
          </p>
          <div className="mt-6 flex flex-col gap-3 sm:mt-7 sm:flex-row">
            <SakugaLink
              href="/download"
              className="inline-flex min-h-12 items-center justify-center rounded-2xl bg-[#15E7CA] px-7 text-base font-bold text-[#04133F] shadow-[0_14px_30px_-12px_rgba(4,19,63,0.7)] transition-colors hover:bg-white sm:min-h-[3.25rem] sm:px-8"
            >
              Get the app
            </SakugaLink>
            <button
              type="button"
              onClick={() => setStoryOpen(true)}
              className="inline-flex min-h-12 items-center justify-center gap-3 rounded-2xl bg-[#04133F]/55 px-6 text-base font-bold text-white transition-colors hover:bg-[#04133F] sm:min-h-[3.25rem] sm:px-7"
            >
              <Play className="h-4 w-4 fill-current" aria-hidden="true" />
              Watch how it works
            </button>
          </div>
          <ul className="mt-5 flex flex-wrap gap-x-6 gap-y-2 text-sm font-medium text-blue-50 sm:mt-6 sm:text-[15px]">
            {['Price agreed before work', 'Pay with bKash, Nagad or card', '8 service branches'].map((t) => (
              <li key={t} className="flex items-center gap-2">
                <Check className="h-4 w-4 text-[#15E7CA]" strokeWidth={3.5} aria-hidden="true" />
                {t}
              </li>
            ))}
          </ul>
        </div>

        <div className="relative mx-auto h-[30rem] w-[316px] sm:h-[33rem] lg:mr-10 lg:mt-4 lg:h-[min(calc(100svh-5.75rem),37rem)] lg:self-end">
          <div
            role="img"
            aria-label="Example of the SKAVIA app home screen, with service shortcuts and a booking on the way"
            className="lg:absolute lg:bottom-0 lg:left-0 lg:origin-bottom lg:scale-[0.78] xl:scale-[0.86] 2xl:scale-[0.9]"
          >
            <Phone>
              <HomeScreen />
            </Phone>
          </div>
          <div className="absolute -left-10 bottom-10 hidden w-56 rounded-2xl bg-white p-3.5 text-[#071433] shadow-[0_24px_50px_-16px_rgba(1,14,60,0.6)] sm:-left-48 sm:block lg:bottom-8 lg:-left-36 lg:w-56 xl:-left-44 xl:w-60 xl:p-4">
            <p className="text-xs font-semibold text-[#52607F]">Price offer from Rahim</p>
            <p className="mt-0.5 font-heading text-2xl font-extrabold xl:text-3xl">৳1,500</p>
            <p className="mt-1.5 flex items-center gap-1.5 text-xs font-semibold text-[#006B62]">
              <Lock className="h-3.5 w-3.5" aria-hidden="true" /> Held until you confirm
            </p>
          </div>
        </div>
      </div>
      <CinematicStoryModal isOpen={storyOpen} onClose={() => setStoryOpen(false)} apkUrl="/download" />
    </section>
  );
}

export function HomeBranches({ liveBranches = [] }: { liveBranches?: DbBranchRow[] }) {
  const order = Object.keys(BRANCHES);
  const codes = liveBranches.length
    ? liveBranches.map((b) => b.code).sort((a, b) => (order.indexOf(a) + 99) % 99 - (order.indexOf(b) + 99) % 99)
    : order;

  return (
    <section id="branches" className="scroll-mt-20 bg-[var(--bg-surface)] py-16 sm:py-24">
      <div className={WRAP}>
        <h2 className={`${H2} text-[var(--text-primary)]`}>What do you need done?</h2>
        <div className="mt-9 grid grid-cols-2 gap-3 sm:mt-12 sm:gap-4 lg:grid-cols-5">
          {codes.map((code, i) => {
            const live = liveBranches.find((b) => b.code === code);
            const name = BRANCHES[code]?.name ?? live?.name ?? code;
            const fill = BRANCH_FILL[code] ?? BRANCH_FILL.HOME!;
            // The first and last tiles are wide on a computer, so the two rows interlock.
            return (
              <article key={code} className={codes.length === 8 && (i === 0 || i === 7) ? 'col-span-2' : ''}>
                <Link
                  href={`/branches/${getBranchSlugForCode(code)}`}
                  className="group relative flex h-full min-h-[15.5rem] flex-col justify-between overflow-hidden rounded-3xl p-4 transition-transform duration-300 hover:-translate-y-1 sm:min-h-[18rem] sm:p-6"
                  style={{ background: fill.bg, color: fill.ink }}
                >
                  <BranchArt
                    code={code}
                    className={`mx-auto w-full transition-transform duration-500 group-hover:scale-105 ${codes.length === 8 && (i === 0 || i === 7) ? 'h-36 sm:h-48' : 'h-28 sm:h-36'}`}
                  />
                  <span className="mt-4 flex items-end justify-between gap-3">
                    <span className="min-w-0">
                      <span className="block font-heading text-xl font-extrabold tracking-tight sm:text-2xl">{name}</span>
                      <span className="mt-1 block text-sm font-medium leading-snug sm:text-base">
                        {BRANCHES[code]?.work ?? live?.description}
                      </span>
                    </span>
                    <ArrowUpRight
                      className="hidden h-7 w-7 shrink-0 transition-transform duration-300 group-hover:-translate-y-1 group-hover:translate-x-1 sm:block"
                      strokeWidth={2.6}
                      aria-hidden="true"
                    />
                  </span>
                </Link>
              </article>
            );
          })}
        </div>
      </div>
    </section>
  );
}

const STEPS = [
  { title: 'Send your request', text: 'Describe the job, then add a photo, your address and a time that suits you.', Screen: RequestScreen, alt: 'request form' },
  { title: 'Agree the price in chat', text: 'Talk to the specialist and accept an offer. Nothing is charged before that.', Screen: QuoteScreen, alt: 'price offer in chat' },
  { title: 'Follow the work', text: 'See when it starts. Your money is held safely while the job is done.', Screen: TrackScreen, alt: 'booking progress' },
  { title: 'Check it, then confirm', text: 'Share your completion code when you are happy. That releases the payment.', Screen: DoneScreen, alt: 'completion code' },
];

export function HomeSteps() {
  const [step, setStep] = useState(0);
  const [playing, setPlaying] = useState(true);
  const [inView, setInView] = useState(false);
  const ref = useRef<HTMLElement>(null);

  useEffect(() => {
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) setPlaying(false);
    const node = ref.current;
    if (!node) return;
    const watcher = new IntersectionObserver(([entry]) => setInView(Boolean(entry?.isIntersecting)), { threshold: 0.35 });
    watcher.observe(node);
    return () => watcher.disconnect();
  }, []);

  useEffect(() => {
    if (!playing || !inView) return;
    const timer = setTimeout(() => setStep((s) => (s + 1) % STEPS.length), 5000);
    return () => clearTimeout(timer);
  }, [playing, inView, step]);

  const { Screen, alt } = STEPS[step]!;

  return (
    <section id="how-it-works" ref={ref} className="scroll-mt-20 overflow-hidden bg-[#E4F0FC] text-[#071433]">
      <div className={`${WRAP} grid items-center gap-10 py-16 sm:py-24 lg:grid-cols-[1.1fr_1fr] lg:gap-20`}>
        <div>
          <h2 className={H2}>From request to finished job</h2>
          <ol className="relative mt-9 sm:mt-11">
            <li aria-hidden="true" className="absolute bottom-10 left-[1.3rem] top-6 w-1.5 rounded-full bg-[linear-gradient(#0134AB,#0292D4_50%,#15E7CA)]" />
            {STEPS.map((s, i) => {
              const on = i === step;
              return (
                <li key={s.title} className="relative">
                  <button
                    type="button"
                    aria-pressed={on}
                    onClick={() => {
                      setStep(i);
                      setPlaying(false);
                    }}
                    className={`flex w-full items-start gap-5 rounded-3xl py-4 pr-5 text-left transition-colors ${on ? 'bg-white' : 'hover:bg-white/50'}`}
                  >
                    <span
                      className="relative z-10 ml-0 grid h-12 w-12 shrink-0 place-items-center rounded-full border-4 border-[#E4F0FC] text-white"
                      style={{ background: ['#0134AB', '#0163D0', '#0389C2', '#0A9E9B'][i] }}
                    >
                      {i === 3 ? <ArrowUpRight className="h-5 w-5" strokeWidth={3} aria-hidden="true" /> : <span className="h-2.5 w-2.5 rounded-full bg-white" />}
                    </span>
                    <span>
                      <span className="block font-heading text-xl font-extrabold tracking-tight sm:text-2xl">{s.title}</span>
                      <span className="mt-1 block max-w-md text-base leading-relaxed text-[#3A4867] sm:text-lg">{s.text}</span>
                    </span>
                  </button>
                </li>
              );
            })}
          </ol>
          <button
            type="button"
            onClick={() => setPlaying((p) => !p)}
            className="mt-4 inline-flex min-h-11 items-center gap-2 rounded-full px-4 text-sm font-bold text-[#0134AB] hover:bg-white"
          >
            {playing ? <Pause className="h-4 w-4 fill-current" aria-hidden="true" /> : <Play className="h-4 w-4 fill-current" aria-hidden="true" />}
            {playing ? 'Pause the preview' : 'Play the preview'}
          </button>
        </div>
        <div className="relative mx-auto">
          <span aria-hidden="true" className="absolute left-1/2 top-1/2 h-[34rem] w-[34rem] -translate-x-1/2 -translate-y-1/2 rounded-full bg-[linear-gradient(150deg,#0176DA,#05A7C9_55%,#15E7CA)]" />
          <div role="img" aria-label={`Example of the SKAVIA app: ${alt}`} className="relative">
            <Phone>
              <div key={step} className="h-full motion-safe:animate-[skavia-screen_420ms_ease-out]">
                <Screen />
              </div>
            </Phone>
          </div>
        </div>
      </div>
    </section>
  );
}

/** Where the money goes, drawn as the logo's ribbon. */
export function HomePayment() {
  const stops = [
    { title: 'You pay', note: 'By bKash, Nagad or card' },
    { title: 'SKAVIA holds it', note: 'Until the work is done' },
    { title: 'You check the work', note: 'Then share your completion code' },
  ];
  return (
    <section className="overflow-hidden bg-[#15E7CA] py-16 text-[#04133F] sm:py-24">
      <div className={WRAP}>
        <h2 className={`${H2} max-w-3xl`}>Your money waits until the work is right</h2>
        <div className="relative mt-12 hidden h-[21rem] lg:block">
          <svg viewBox="0 0 1200 336" className="absolute inset-0 h-full w-full overflow-visible" aria-hidden="true">
            <defs>
              <linearGradient id="pay-ribbon" gradientUnits="userSpaceOnUse" x1="0" x2="1200">
                <stop offset="0" stopColor="#0134AB" />
                <stop offset=".6" stopColor="#0176DA" />
                <stop offset="1" stopColor="#05A7C9" />
              </linearGradient>
            </defs>
            <path d="M-900 92H300c90 0 100 120 190 120h230c100 0 110-128 220-128h210" fill="none" stroke="url(#pay-ribbon)" strokeWidth="64" />
            <path d="M-900 76H306c90 0 100 120 190 120h222c100 0 110-128 220-128h212" fill="none" stroke="#fff" strokeOpacity=".16" strokeWidth="32" />
            <path d="M1136 10l84 74-84 74z" fill="#05A7C9" />
            <path d="M1136 10l84 74h-84z" fill="#fff" fillOpacity=".16" />
            {[
              [120, 92],
              [560, 212],
              [940, 84],
            ].map(([x, y]) => (
              <g key={x}>
                <circle cx={x} cy={y} r="50" fill="#15E7CA" />
                <circle cx={x} cy={y} r="38" fill="#04133F" />
              </g>
            ))}
            <Wallet x={104} y={76} width={32} height={32} color="#15E7CA" strokeWidth={2.2} />
            <Lock x={544} y={196} width={32} height={32} color="#15E7CA" strokeWidth={2.2} />
            <Check x={923} y={67} width={34} height={34} color="#15E7CA" strokeWidth={3} />
          </svg>
          {[
            ['5%', '10rem', stops[0]!],
            ['41.5%', '0.5rem', stops[1]!],
            ['70%', '10.5rem', stops[2]!],
          ].map(([left, top, s]) => {
            const stop = s as (typeof stops)[number];
            return (
              <div key={stop.title} className="absolute w-64" style={{ left: left as string, top: top as string }}>
                <p className="font-heading text-2xl font-extrabold">{stop.title}</p>
                <p className="mt-1 text-lg">{stop.note}</p>
              </div>
            );
          })}
        </div>
        <ol className="mt-9 space-y-3 lg:hidden">
          {stops.map((s, i) => (
            <li key={s.title} className="flex items-center gap-4 rounded-2xl p-4 text-white" style={{ background: ['#0134AB', '#0150C8', '#00639E'][i] }}>
              <span className="h-5 w-5 shrink-0 rounded-full border-4 border-white bg-transparent" aria-hidden="true" />
              <span>
                <span className="block font-heading text-lg font-extrabold">{s.title}</span>
                <span className="block text-base text-blue-50">{s.note}</span>
              </span>
            </li>
          ))}
        </ol>
        <dl className="mt-8 grid sm:grid-cols-3 lg:mt-4">
          {[
            ['You pay', '৳1,500', 'Nothing is added on top'],
            ['Specialist gets', '৳1,275', '85%, once you confirm'],
            ['SKAVIA fee', '৳225', '15%, already inside the price'],
          ].map(([a, b, c]) => (
            <div key={a} className="border-t-2 border-[#04133F] py-5 sm:pr-6">
              <dt className="text-base font-semibold">{a}</dt>
              <dd className="mt-1 font-heading text-4xl font-extrabold tracking-tight sm:text-5xl">{b}</dd>
              <dd className="mt-1 text-base">{c}</dd>
            </div>
          ))}
        </dl>
        <p className="mt-5 text-sm">Example of a ৳1,500 job at the standard rate.</p>
      </div>
    </section>
  );
}

export function HomeAudiences() {
  return (
    <>
      <section id="workers" className="relative isolate scroll-mt-20 overflow-hidden bg-[#04133F] text-white">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/images/brand-ribbon.webp" alt="" className="pointer-events-none absolute -left-[30%] top-[33rem] -z-10 w-[130%] max-w-none lg:-left-24 lg:-top-24 lg:w-[46rem]" />
        <div className={`${WRAP} grid items-end gap-10 lg:grid-cols-[1fr_1.15fr] lg:gap-24`}>
          <div className="order-2 mx-auto h-[27rem] lg:order-1 lg:h-[36rem] lg:pt-20" role="img" aria-label="Example of the SKAVIA app for specialists, with earnings and a new job">
            <Phone>
              <WorkerScreen />
            </Phone>
          </div>
          <div className="order-1 pt-16 sm:pt-24 lg:order-2 lg:self-center lg:py-28">
            <p className="font-heading text-[5.5rem] font-extrabold leading-none tracking-[-0.05em] sm:text-[8rem]">85%</p>
            <h2 className={`${H2} mt-3`}>of each job normally goes to the specialist</h2>
            <p className="mt-5 max-w-lg text-lg leading-relaxed text-blue-100">
              Have a skill? Choose your own jobs, set your hours and see what you earn. SKAVIA’s standard fee is 15%.
            </p>
            <Link
              href="/specialists"
              className="mt-8 inline-flex min-h-14 items-center gap-2 rounded-2xl bg-white px-8 text-base font-bold text-[#0134AB] transition-colors hover:bg-[#15E7CA] hover:text-[#04133F]"
            >
              Work with SKAVIA <ArrowRight className="h-5 w-5" aria-hidden="true" />
            </Link>
          </div>
        </div>
      </section>

      <section className="overflow-hidden bg-[var(--bg-surface)] py-16 text-[var(--text-primary)] sm:py-24">
        <div className={`${WRAP} grid items-center gap-10 lg:grid-cols-[1fr_1.45fr] lg:gap-14`}>
          <div>
            <h2 className={H2}>One team for your whole site</h2>
            <p className="mt-5 max-w-md text-lg leading-relaxed text-[var(--text-secondary)]">
              Shops, offices and factories can run maintenance, fit-outs and larger projects in one place. Agree each stage and
              pay when it is checked.
            </p>
            <ul className="mt-6 space-y-3 text-lg">
              {['One team leader on site', 'Every task and who is doing it', 'Payment held for each stage'].map((t) => (
                <li key={t} className="flex items-center gap-3">
                  <span className="grid h-7 w-7 shrink-0 place-items-center rounded-full bg-[#0134AB] text-white">
                    <Check className="h-4 w-4" strokeWidth={3.5} aria-hidden="true" />
                  </span>
                  {t}
                </li>
              ))}
            </ul>
            <Link
              href="/business"
              className="mt-8 inline-flex min-h-14 items-center rounded-2xl bg-[var(--brand-primary)] px-8 text-base font-bold text-[var(--on-brand-primary)] hover:brightness-110"
            >
              Talk to us about a project
            </Link>
          </div>
          <div role="img" aria-label="Example of a project board in SKAVIA, with payment stages and tasks" className="lg:-mr-24">
            <ProjectBoard />
          </div>
        </div>
      </section>
    </>
  );
}

export function HomeHelp({ supportHelpline }: { supportHelpline?: string }) {
  const [open, setOpen] = useState<number | null>(0);

  return (
    <>
      <section id="faq" className="scroll-mt-20 bg-[var(--bg-surface-subtle)] py-16 sm:py-24">
        <div className={`${WRAP} grid gap-12 lg:grid-cols-[1fr_1.5fr] lg:gap-16`}>
          <div id="contact" className="scroll-mt-24 self-start rounded-3xl bg-[#0134AB] p-7 text-white sm:p-9">
            <ShieldCheck className="h-10 w-10 text-[#15E7CA]" aria-hidden="true" />
            <h2 className="mt-5 font-heading text-3xl font-extrabold tracking-tight">Need a hand?</h2>
            <a
              href={`tel:${SKAVIA_SUPPORT_PHONE_TEL}`}
              className="mt-3 block font-heading text-3xl font-extrabold tracking-tight text-[#15E7CA] hover:underline sm:text-4xl"
            >
              {supportHelpline || SKAVIA_SUPPORT_PHONE_DISPLAY}
            </a>
            <p className="mt-3 text-lg text-blue-50">Call us, or send a message.</p>
            <Link
              href="/contact"
              className="mt-6 inline-flex min-h-12 items-center rounded-2xl bg-white px-6 text-base font-bold text-[#0134AB] hover:bg-[#15E7CA] hover:text-[#04133F]"
            >
              Send a message
            </Link>
          </div>
          <div className="space-y-3">
            {getFaqItems(false).map((item, i) => (
              <div key={item.q} className="rounded-2xl bg-[var(--bg-surface)]">
                <button
                  type="button"
                  aria-expanded={open === i}
                  onClick={() => setOpen(open === i ? null : i)}
                  className="flex w-full items-center justify-between gap-6 px-5 py-5 text-left text-lg font-bold text-[var(--text-primary)] sm:px-6 sm:text-xl"
                >
                  {item.q}
                  <Plus className={`h-6 w-6 shrink-0 text-[var(--brand-primary)] transition-transform ${open === i ? 'rotate-45' : ''}`} aria-hidden="true" />
                </button>
                {open === i && (
                  <p className="max-w-2xl px-5 pb-6 text-base leading-relaxed text-[var(--text-secondary)] sm:px-6 sm:text-lg">{item.a}</p>
                )}
              </div>
            ))}
          </div>
        </div>
      </section>

      <section className="relative isolate overflow-hidden bg-[#0134AB] text-white">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/images/brand-ribbon.webp" alt="" className="pointer-events-none absolute -right-[45%] -top-40 -z-10 w-[150%] max-w-none sm:-right-10 sm:-top-72 sm:w-[44rem]" />
        <div className={`${WRAP} py-20 sm:py-28`}>
          <h2 className={`${H2} max-w-xl`}>Get your first job done</h2>
          <p className="mt-4 max-w-md text-lg text-blue-50">Download SKAVIA for Android, Windows or Linux, in English or Bangla.</p>
          <Link
            href="/download"
            className="mt-8 inline-flex min-h-14 items-center rounded-2xl bg-[#15E7CA] px-8 text-base font-bold text-[#04133F] hover:bg-white"
          >
            Download SKAVIA
          </Link>
        </div>
      </section>
    </>
  );
}
