import { Children, isValidElement, type ReactNode } from 'react';

/**
 * Reads the visible text out of a rendered table cell. Components that take
 * their text as a `status` or `label` prop (badges) are read from that prop.
 */
export function cellText(node: ReactNode): string {
  if (node === null || node === undefined || typeof node === 'boolean') return '';
  if (typeof node === 'string' || typeof node === 'number' || typeof node === 'bigint') {
    return String(node);
  }
  if (Array.isArray(node)) return joinParts(node.map(cellText));
  if (isValidElement(node)) {
    const props = node.props as { children?: ReactNode; status?: unknown; label?: unknown };
    if (props.children !== undefined && props.children !== null) {
      const parts = Children.toArray(props.children).map(cellText);
      // Text and values inside one line read as one string: "Fee: " + "15%".
      const inline = typeof node.type === 'string' && ['span', 'p', 'a', 'strong', 'td'].includes(node.type);
      return inline ? parts.join('').replace(/\s+/g, ' ').trim() : joinParts(parts);
    }
    if (typeof props.status === 'string') return props.status;
    if (typeof props.label === 'string') return props.label;
  }
  return '';
}

function joinParts(parts: string[]): string {
  return parts
    .map((part) => part.replace(/\s+/g, ' ').trim())
    .filter(Boolean)
    .join(' ');
}

const EMPTY = new Set(['', '—', '-', 'n/a']);

function asNumber(text: string): number | null {
  const cleaned = text.replace(/BDT|৳|,|%|\s/g, '');
  return /^[-+]?\d+(\.\d+)?$/.test(cleaned) ? Number(cleaned) : null;
}

function asDate(text: string): number | null {
  // Only text that clearly holds a full date, e.g. "19 Oct 2026, 15:05".
  if (!/\b(19|20)\d{2}\b/.test(text) || !/[A-Za-z]{3}|\d{4}-\d{2}/.test(text)) return null;
  const time = Date.parse(text);
  return Number.isNaN(time) ? null : time;
}

/** Orders cells as numbers or dates when both are, otherwise as text. */
export function compareCells(a: string, b: string): number {
  const na = asNumber(a);
  const nb = asNumber(b);
  if (na !== null && nb !== null) return na - nb;
  const da = asDate(a);
  const db = asDate(b);
  if (da !== null && db !== null) return da - db;
  return a.localeCompare(b, undefined, { sensitivity: 'base', numeric: true });
}

/** Sorts a copy of the rows. Empty cells stay last in both directions. */
export function sortRows<T>(
  rows: readonly T[],
  read: (row: T) => string,
  direction: 'asc' | 'desc'
): T[] {
  return rows
    .map((row) => ({ row, text: read(row).trim() }))
    .sort((a, b) => {
      const ea = EMPTY.has(a.text.toLowerCase());
      const eb = EMPTY.has(b.text.toLowerCase());
      if (ea !== eb) return ea ? 1 : -1;
      return direction === 'asc' ? compareCells(a.text, b.text) : compareCells(b.text, a.text);
    })
    .map((entry) => entry.row);
}

function csvCell(text: string): string {
  // A leading = + - @ can run as a formula when the file opens in a
  // spreadsheet, so such text is marked as plain. Real numbers are left alone.
  const safe = /^[=+\-@\t\r]/.test(text) && asNumber(text) === null ? `'${text}` : text;
  return `"${safe.replace(/"/g, '""')}"`;
}

export function toCsv(headers: string[], rows: string[][]): string {
  return [headers, ...rows].map((row) => row.map(csvCell).join(',')).join('\r\n');
}

export function downloadCsv(name: string, csv: string): void {
  // The marker makes Excel read Bengali text correctly.
  const url = URL.createObjectURL(new Blob(['\uFEFF', csv], { type: 'text/csv;charset=utf-8' }));
  const link = document.createElement('a');
  link.href = url;
  link.download = `${name}-${new Date().toISOString().slice(0, 10)}.csv`;
  document.body.appendChild(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
