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

  const card = (
    <div
      className="h-full rounded-2xl border p-5 transition hover:border-[var(--brand-primary)]"
      style={{
        backgroundColor: 'var(--bg-surface)',
        borderColor: 'var(--border-subtle)',
      }}
    >
      <div className="flex items-start justify-between gap-2">
        <div className="min-w-0">
          <p className="text-sm font-medium" style={{ color: 'var(--text-muted)' }}>
            {label}
          </p>
          <p
            className="mt-1 break-words font-heading text-2xl font-extrabold 2xl:text-3xl tabular-nums tracking-tight"
            style={{ color: 'var(--text-primary)' }}
          >
            {value}
          </p>
        </div>
        {icon && (
          <div
            className="grid h-10 w-10 shrink-0 place-items-center rounded-xl bg-[var(--bg-surface-subtle)]"
            style={{ color: iconColor }}
          >
            {icon}
          </div>
        )}
      </div>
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

