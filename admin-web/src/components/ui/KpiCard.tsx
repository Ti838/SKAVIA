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
  const iconColor = tone === 'danger' ? 'var(--status-danger)' : 'var(--text-muted)';

  const card = (
    <div
      className="rounded-xl border p-4 transition hover:shadow-sm"
      style={{
        backgroundColor: 'var(--bg-surface)',
        borderColor: 'var(--border-subtle)',
      }}
    >
      <div className="flex items-start justify-between gap-2">
        <div>
          <p className="text-xs font-medium" style={{ color: 'var(--text-muted)' }}>
            {label}
          </p>
          <p
            className="mt-1.5 text-2xl font-bold tabular-nums tracking-tight"
            style={{ color: 'var(--text-primary)' }}
          >
            {value}
          </p>
        </div>
        {icon && (
          <div
            className="shrink-0"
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
      <Link href={href} className="block focus:outline-none focus:ring-2 focus:ring-blue-500 rounded-xl">
        {card}
      </Link>
    );
  }

  return card;
}

