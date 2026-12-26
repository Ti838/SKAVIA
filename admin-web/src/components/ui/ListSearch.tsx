'use client';

/** True when every word of the query appears somewhere in the given fields. */
export function matchesSearch(query: string, ...fields: Array<string | null | undefined>): boolean {
  const words = query.trim().toLowerCase().split(/\s+/).filter(Boolean);
  if (words.length === 0) return true;
  const text = fields.filter(Boolean).join(' ').toLowerCase();
  return words.every((word) => text.includes(word));
}

export function ListSearch({
  value,
  onChange,
  label,
}: {
  value: string;
  onChange: (value: string) => void;
  label: string;
}) {
  return (
    <input
      type="search"
      value={value}
      onChange={(e) => onChange(e.target.value)}
      placeholder={label}
      aria-label={label}
      className="w-full max-w-sm rounded-lg border px-3 py-2 text-sm"
      style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
    />
  );
}

export function NoSearchMatch({ query }: { query: string }) {
  return (
    <p className="p-6 text-center text-sm" style={{ color: 'var(--text-secondary)' }}>
      Nothing matches &quot;{query.trim()}&quot;.
    </p>
  );
}
