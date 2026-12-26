import { Check, Folder, LayoutGrid, MessageCircle, Users, Wallet } from 'lucide-react';
import { RIBBON } from './AppPreview';

type Card = { title: string; trade: string; who: string; tone: number; done?: boolean };

const COLUMNS: Array<{ name: string; cards: Card[] }> = [
  {
    name: 'To do',
    cards: [
      { title: 'Hang glass front door', trade: 'Fit-out', who: 'SK', tone: 2 },
      { title: 'Set up 2 POS counters', trade: 'Network', who: 'FH', tone: 3 },
    ],
  },
  {
    name: 'In progress',
    cards: [
      { title: 'Run cables for 12 lights', trade: 'Electrical', who: 'RU', tone: 0 },
      { title: 'Fit 2 ceiling AC units', trade: 'Cooling', who: 'KM', tone: 1 },
    ],
  },
  {
    name: 'Checked',
    cards: [
      { title: 'Remove old partition', trade: 'Civil', who: 'SK', tone: 2, done: true },
      { title: 'Level and tile floor', trade: 'Civil', who: 'SK', tone: 2, done: true },
    ],
  },
];

/** The project board of the SKAVIA app as it looks on a computer. */
export function ProjectBoard() {
  return (
    <div className="overflow-hidden rounded-2xl bg-white text-[#071433] shadow-[0_40px_80px_-30px_rgba(1,14,60,0.55)] ring-1 ring-[#071433]/10">
      <div className="flex">
        <div className="hidden w-16 shrink-0 flex-col items-center gap-6 bg-[#0134AB] py-5 text-white/70 sm:flex" aria-hidden="true">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src="/images/brand-ribbon.webp" alt="" className="w-7" />
          <LayoutGrid className="h-5 w-5" />
          <span className="grid h-10 w-10 place-items-center rounded-xl bg-white/20 text-white">
            <Folder className="h-5 w-5" />
          </span>
          <MessageCircle className="h-5 w-5" />
          <Users className="h-5 w-5" />
          <Wallet className="h-5 w-5" />
        </div>
        <div className="min-w-0 flex-1 bg-[#F3F7FD] p-4 sm:p-6">
          <div className="flex flex-wrap items-end justify-between gap-4">
            <div>
              <p className="font-heading text-xl font-bold sm:text-2xl">Banani shop fit-out</p>
              <p className="mt-0.5 text-sm text-[#52607F]">Stage 2 of 3, due 14 January</p>
            </div>
            <div className="flex -space-x-2" aria-hidden="true">
              {['RU', 'KM', 'SK', 'FH'].map((n, i) => (
                <span
                  key={n}
                  className="grid h-9 w-9 place-items-center rounded-full border-2 border-[#F3F7FD] text-[11px] font-bold text-white"
                  style={{ background: RIBBON[i] }}
                >
                  {n}
                </span>
              ))}
            </div>
          </div>

          <div className="mt-5 grid grid-cols-3 gap-1.5 text-[11px] font-semibold sm:text-sm">
            {[
              ['Clearing', '৳80,000', 'Paid', '#0134AB', '#fff'],
              ['Fit-out', '৳1,60,000', 'Held', '#05A7C9', '#04133F'],
              ['Handover', '৳60,000', 'Next', '#D5E0F0', '#33415F'],
            ].map(([a, b, c, bg, ink]) => (
              <div key={a} className="rounded-lg px-3 py-2.5" style={{ background: bg, color: ink }}>
                <p className="truncate">{a}</p>
                <p className="font-heading text-sm font-bold sm:text-lg">{b}</p>
                <p className="opacity-85">{c}</p>
              </div>
            ))}
          </div>

          <div className="mt-5 grid gap-3 sm:grid-cols-3">
            {COLUMNS.map((col, ci) => (
              <div key={col.name} className={ci === 1 ? '' : 'hidden sm:block'}>
                <p className="mb-2 text-sm font-bold">{col.name}</p>
                <div className="space-y-2.5">
                  {col.cards.map((card) => (
                    <div key={card.title} className="rounded-xl bg-white p-3 shadow-[0_2px_6px_rgba(7,20,51,0.07)]">
                      <span className="block h-1.5 w-10 rounded-full" style={{ background: RIBBON[card.tone] }} aria-hidden="true" />
                      <p className={`mt-2.5 text-[13px] font-semibold leading-snug ${card.done ? 'text-[#52607F]' : ''}`}>{card.title}</p>
                      <div className="mt-3 flex items-center justify-between text-xs text-[#52607F]">
                        <span>{card.trade}</span>
                        {card.done ? (
                          <span className="grid h-6 w-6 place-items-center rounded-full bg-[#0BBFB0] text-white">
                            <Check className="h-3.5 w-3.5" strokeWidth={3.5} />
                          </span>
                        ) : (
                          <span
                            className="grid h-6 w-6 place-items-center rounded-full text-[9px] font-bold text-white"
                            style={{ background: RIBBON[card.tone] }}
                          >
                            {card.who}
                          </span>
                        )}
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
