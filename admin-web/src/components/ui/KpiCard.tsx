'use client';

import type { ReactNode } from 'react';
import Link from 'next/link';

export function KpiCard({
  label,
  value,
  subtitle,
  icon,
  href,
  tone = 'royal',
}: {
  label: string;
  value: string | number;
  subtitle?: string;
  icon?: ReactNode;
  href?: string;
  tone?: 'royal' | 'sky' | 'aqua' | 'peach' | 'danger' | 'neutral';
}) {
  // Colour is kept for things that need attention, so they stand out.
  const iconColor = tone === 'danger' ? 'var(--status-danger)' : 'var(--brand-primary)';

  // Money comes with a non-breaking space. A normal one lets a long amount wrap after "BDT", never inside the number.
  const shown = typeof value === 'string' ? value.replace(/\u00a0/g, ' ') : value;
  const long = String(shown).length > 12;

  const card = (
    <div
      className="h-full rounded-2xl border p-5 transition hover:border-[var(--brand-primary)]"
      style={{
        backgroundColor: 'var(--bg-surface)',
        borderColor: 'var(--border-subtle)',
      }}
    >
      <div className="flex items-start justify-between gap-2">
        <p className="min-w-0 text-sm font-medium" style={{ color: 'var(--text-muted)' }}>
          {label}
        </p>
        {icon && (
          <div
            className="grid h-10 w-10 shrink-0 place-items-center rounded-xl bg-[var(--bg-surface-subtle)]"
            style={{ color: iconColor }}
          >
            {icon}
          </div>
        )}
      </div>
      <p
        className={`mt-1 font-heading font-extrabold tabular-nums tracking-tight ${long ? 'text-xl 2xl:text-2xl' : 'text-2xl 2xl:text-3xl'}`}
        style={{ color: 'var(--text-primary)' }}
      >
        {shown}
      </p>
      {subtitle && (
        <p className="mt-2 text-xs truncate" style={{ color: 'var(--text-secondary)' }}>
          {subtitle}
        </p>
      )}
    </div>
  );

  if (href) {
    return (
      <Link href={href} className="block focus:outline-none focus:ring-2 focus:ring-blue-500 rounded-2xl">
        {card}
      </Link>
    );
  }

  return card;
}

