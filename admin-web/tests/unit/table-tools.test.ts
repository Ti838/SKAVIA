import * as React from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it } from 'vitest';
import { DataTable } from '@/components/ui/DataTable';
import { StatusBadge } from '@/components/ui/StatusBadge';
import { formatBdt, formatDateTime } from '@/lib/formatters';
import { cellText, compareCells, sortRows, toCsv } from '@/lib/table-tools';

const { createElement: h, Fragment } = React;
// The test runner keeps JSX as React.createElement calls.
(globalThis as { React?: typeof React }).React = React;

describe('cellText', () => {
  it('reads nested text and badges', () => {
    const cell = h('div', null, h('p', null, 'Rahim'), h('p', null, 'abc', '... ', 'Dhaka'));
    expect(cellText(cell)).toBe('Rahim abc... Dhaka');
    expect(cellText(h(StatusBadge, { status: 'Completed' }))).toBe('Completed');
    expect(cellText(h(Fragment, null, 'a', false, null, 3))).toBe('a 3');
    expect(cellText(null)).toBe('');
  });
});

describe('sorting', () => {
  it('orders money by amount and dates by time as they are shown on screen', () => {
    expect(compareCells(formatBdt(900), formatBdt(12000))).toBeLessThan(0);
    const older = formatDateTime('2026-02-28T10:00:00Z');
    const newer = formatDateTime('2026-10-01T10:00:00Z');
    expect(compareCells(older, newer)).toBeLessThan(0);
  });

  it('keeps empty cells last in both directions and leaves the input alone', () => {
    const rows = ['b', '—', 'a'];
    expect(sortRows(rows, (r) => r, 'asc')).toEqual(['a', 'b', '—']);
    expect(sortRows(rows, (r) => r, 'desc')).toEqual(['b', 'a', '—']);
    expect(rows).toEqual(['b', '—', 'a']);
  });
});

describe('toCsv', () => {
  it('quotes values and stops text from running as a formula', () => {
    expect(toCsv(['Name'], [['=1+1'], ['a "b", c'], ['-50'], ['+880 1700']])).toBe(
      ['"Name"', '"\'=1+1"', '"a ""b"", c"', '"-50"', '"+880 1700"'].join('\r\n')
    );
  });
});

describe('DataTable', () => {
  const columns = [{ key: 'n', header: 'Number', render: (r: number) => `row-${r}-end` }];
  const render = (count: number, extra = {}) =>
    renderToStaticMarkup(
      h(DataTable<number>, {
        columns,
        rows: Array.from({ length: count }, (_, i) => i),
        rowKey: (r) => String(r),
        ...extra,
      })
    );

  it('shows one page at a time', () => {
    const html = render(60);
    expect(html).toContain('row-24-end');
    expect(html).not.toContain('row-25-end');
    expect(html).toContain('1 to 25 of 60');
    expect(html).toContain('Page 1 of 3');
  });

  it('offers download and search only when asked', () => {
    expect(render(3)).not.toContain('Download CSV');
    const html = render(3, { exportName: 'x', searchLabel: 'Search rows' });
    expect(html).toContain('Download CSV');
    expect(html).toContain('aria-label="Search rows"');
  });
});
