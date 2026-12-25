'use client';

import { useState } from 'react';
import Image from 'next/image';
import Link from 'next/link';
import { ArrowRight, Plus, Play } from 'lucide-react';
import { SakugaLink } from '@/components/sakuga';
import { SKAVIA_SUPPORT_PHONE_DISPLAY, SKAVIA_SUPPORT_PHONE_TEL } from '@/lib/public-contact';
import { CinematicStoryModal } from './CinematicStoryModal';
import type { DbBranchRow } from '../data/services-catalog-data';
import { getBranchSlugForCode } from '../data/branch-landing-data';
import { getFaqItems } from '../data/public-site-data';

const WRAP = 'mx-auto max-w-7xl px-5 sm:px-8';
const H2 =
  'font-heading text-3xl font-bold leading-[1.1] tracking-tight text-balance sm:text-4xl lg:text-5xl';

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

function AppScreen({ src, alt, priority = false }: { src: string; alt: string; priority?: boolean }) {
  return (
    <div className="rounded-[2.6rem] bg-[#0B1220] p-2.5 shadow-[0_30px_60px_-20px_rgba(2,10,40,0.55)]">
      <Image
        src={src}
        alt={alt}
        width={1170}
        height={2532}
        priority={priority}
        sizes="(min-width: 1024px) 340px, 280px"
        className="h-auto w-full rounded-[2rem]"
      />
    </div>
  );
}

export function HomeHero() {
  const [storyOpen, setStoryOpen] = useState(false);

  return (
    <section className="overflow-hidden bg-[#003399] text-white">
      <div className={`${WRAP} grid gap-12 lg:grid-cols-[1.25fr_1fr] lg:gap-8`}>
        <div className="pt-16 sm:pt-20 lg:pb-28 lg:pt-28">
          <h1 className="font-heading text-[2.6rem] font-bold leading-[1.05] tracking-tight text-balance sm:text-6xl lg:text-7xl">
            Skilled help for your home and business.
          </h1>
          <p className="mt-6 max-w-lg text-lg leading-relaxed text-blue-100">
            Tell us the job and agree the price. Your payment is released only after you have checked the work.
          </p>
          <div className="mt-9 flex flex-col gap-3 sm:flex-row">
            <SakugaLink
              href="/download"
              className="inline-flex min-h-14 items-center justify-center rounded-lg bg-white px-8 text-base font-semibold text-[#003399] hover:bg-blue-50"
            >
              Get the app
            </SakugaLink>
            <button
              type="button"
              onClick={() => setStoryOpen(true)}
              className="inline-flex min-h-14 items-center justify-center gap-2.5 rounded-lg border border-white/40 px-8 text-base font-semibold text-white hover:bg-white/10"
            >
              <Play className="h-4 w-4 fill-current" aria-hidden="true" />
              Watch how it works
            </button>
          </div>
        </div>

        <div className="relative mx-auto w-[280px] self-end lg:mr-6 lg:w-[340px]">
          <div className="-mb-56 lg:-mb-40 lg:pt-16">
            <AppScreen
              src="/images/app-booking-status.png"
              alt="Example booking in the SKAVIA app, showing the completion code and job progress"
              priority
            />
          </div>
        </div>
      </div>
      <CinematicStoryModal isOpen={storyOpen} onClose={() => setStoryOpen(false)} apkUrl="/download" />
    </section>
  );
}

export function HomeBranches({ liveBranches = [] }: { liveBranches?: DbBranchRow[] }) {
  const codes = liveBranches.length
    ? liveBranches.map((b) => b.code)
    : Object.keys(BRANCHES);

  return (
    <section id="branches" className="scroll-mt-20 bg-[var(--bg-surface)] py-20 sm:py-28">
      <div className={WRAP}>
        <h2 className={`${H2} text-[var(--text-primary)]`}>What do you need done?</h2>
        <div className="mt-10 grid border-t-2 border-[var(--text-primary)] sm:mt-14 md:grid-cols-2 md:gap-x-12">
          {codes.map((code) => {
            const live = liveBranches.find((b) => b.code === code);
            const name = BRANCHES[code]?.name ?? live?.name ?? code;
            return (
              <article key={code} className="border-b border-[var(--border-strong)]">
                <Link
                  href={`/branches/${getBranchSlugForCode(code)}`}
                  className="group flex items-center justify-between gap-6 py-6 sm:py-7"
                >
                  <span>
                    <span className="block font-heading text-2xl font-bold tracking-tight text-[var(--text-primary)] group-hover:text-[var(--brand-primary)] sm:text-3xl">
                      {name}
                    </span>
                    <span className="mt-1 block text-base text-[var(--text-secondary)]">
                      {BRANCHES[code]?.work ?? live?.description}
                    </span>
                  </span>
                  <ArrowRight
                    className="h-6 w-6 shrink-0 text-[var(--text-muted)] transition-transform group-hover:translate-x-1 group-hover:text-[var(--brand-primary)]"
                    aria-hidden="true"
                  />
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
  { title: 'Send your request', text: 'Describe the job, then add your address and a time that suits you.' },
  { title: 'Agree the price in chat', text: 'Talk to the specialist and accept a quote. Nothing is charged before that.' },
  { title: 'Check the work, then confirm', text: 'Share your completion code when you are happy. That releases the payment.' },
];

export function HomeSteps() {
  return (
    <section id="how-it-works" className="scroll-mt-20 overflow-hidden bg-[var(--bg-surface-subtle)]">
      <div className={`${WRAP} grid items-center gap-14 py-20 sm:py-28 lg:grid-cols-[340px_1fr] lg:gap-24`}>
        <div className="order-2 mx-auto w-[280px] lg:order-1 lg:w-[340px]">
          <AppScreen
            src="/images/app-request-booking.png"
            alt="Example booking request in the SKAVIA app, with date, address and estimated rate"
          />
        </div>
        <div className="order-1 lg:order-2">
          <h2 className={`${H2} text-[var(--text-primary)]`}>From request to finished job</h2>
          <ol className="mt-10 space-y-9 sm:mt-12">
            {STEPS.map((step, i) => (
              <li key={step.title} className="grid grid-cols-[3rem_1fr] gap-x-4 sm:grid-cols-[4.5rem_1fr]">
                <span className="font-heading text-4xl font-bold leading-none text-[var(--brand-primary)] sm:text-6xl">
                  {i + 1}
                </span>
                <div>
                  <h3 className="font-heading text-xl font-bold text-[var(--text-primary)] sm:text-2xl">{step.title}</h3>
                  <p className="mt-2 max-w-md text-base leading-relaxed text-[var(--text-secondary)] sm:text-lg">{step.text}</p>
                </div>
              </li>
            ))}
          </ol>
        </div>
      </div>
    </section>
  );
}

export function HomeAudiences() {
  return (
    <section id="workers" className="grid scroll-mt-20 lg:grid-cols-2">
      <div className="bg-[#0F172A] px-5 py-20 text-white sm:px-8 sm:py-28 lg:pl-[max(2rem,calc((100vw-80rem)/2+2rem))] lg:pr-16">
        <p className="font-heading text-7xl font-bold leading-none tracking-tight sm:text-8xl">85%</p>
        <h2 className="mt-6 font-heading text-2xl font-bold tracking-tight sm:text-3xl">
          of each job normally goes to the specialist
        </h2>
        <p className="mt-4 max-w-md text-lg leading-relaxed text-slate-300">
          Have a skill? Choose your own jobs and see what you earn in the app. SKAVIA’s standard fee is 15%.
        </p>
        <Link
          href="/specialists"
          className="mt-8 inline-flex min-h-12 items-center gap-2 text-base font-semibold text-white underline decoration-white/40 underline-offset-8 hover:decoration-white"
        >
          Work with SKAVIA <ArrowRight className="h-4 w-4" aria-hidden="true" />
        </Link>
      </div>
      <div className="bg-[#15E7CA] px-5 py-20 text-[#06251F] sm:px-8 sm:py-28 lg:pl-16 lg:pr-[max(2rem,calc((100vw-80rem)/2+2rem))]">
        <h2 className={H2}>One team for your whole site</h2>
        <p className="mt-5 max-w-md text-lg leading-relaxed">
          Shops, offices and factories can plan maintenance, fit-outs and larger projects with SKAVIA, with milestones and
          payments agreed in advance.
        </p>
        <Link
          href="/business"
          className="mt-8 inline-flex min-h-14 items-center rounded-lg bg-[#06251F] px-8 text-base font-semibold text-white hover:bg-black"
        >
          Talk to us about a project
        </Link>
      </div>
    </section>
  );
}

export function HomeHelp({ supportHelpline }: { supportHelpline?: string }) {
  const [open, setOpen] = useState<number | null>(0);

  return (
    <section id="faq" className="scroll-mt-20 bg-[var(--bg-surface)] py-20 sm:py-28">
      <div className={`${WRAP} grid gap-14 lg:grid-cols-[1fr_1.5fr] lg:gap-20`}>
        <div id="contact" className="scroll-mt-24">
          <h2 className={`${H2} text-[var(--text-primary)]`}>Need a hand?</h2>
          <a
            href={`tel:${SKAVIA_SUPPORT_PHONE_TEL}`}
            className="mt-6 block font-heading text-3xl font-bold tracking-tight text-[var(--brand-primary)] hover:underline sm:text-4xl"
          >
            {supportHelpline || SKAVIA_SUPPORT_PHONE_DISPLAY}
          </a>
          <p className="mt-3 text-lg text-[var(--text-secondary)]">
            Call us, or{' '}
            <Link href="/contact" className="font-semibold text-[var(--text-primary)] underline underline-offset-4">
              send a message
            </Link>
            .
          </p>
        </div>
        <div className="border-t-2 border-[var(--text-primary)]">
          {getFaqItems(false).map((item, i) => (
            <div key={item.q} className="border-b border-[var(--border-strong)]">
              <button
                type="button"
                aria-expanded={open === i}
                onClick={() => setOpen(open === i ? null : i)}
                className="flex w-full items-center justify-between gap-6 py-6 text-left text-lg font-semibold text-[var(--text-primary)] sm:text-xl"
              >
                {item.q}
                <Plus className={`h-5 w-5 shrink-0 transition-transform ${open === i ? 'rotate-45' : ''}`} aria-hidden="true" />
              </button>
              {open === i && (
                <p className="max-w-2xl pb-7 text-base leading-relaxed text-[var(--text-secondary)] sm:text-lg">{item.a}</p>
              )}
            </div>
          ))}
        </div>
      </div>
    </section>
  );
}
