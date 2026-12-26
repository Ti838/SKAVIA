'use client';

import { useMemo, useState, type KeyboardEvent, type ReactNode } from 'react';
import { ArrowDown, ArrowUp, ArrowUpDown, ChevronLeft, ChevronRight, Download } from 'lucide-react';
import { cellText, downloadCsv, sortRows, toCsv } from '@/lib/table-tools';

const PAGE_SIZES = [25, 50, 100];

export interface TableColumn<T> {
  key: string;
  header: string;
  align?: 'left' | 'right';
  render: (row: T) => ReactNode;
  /** Text used for sorting and the CSV file, when the cell alone is not enough. */
  text?: (row: T) => string;
  /** Set to false for columns that only hold buttons. */
  sortable?: boolean;
}

function readCell<T>(column: TableColumn<T>, row: T): string {
  return column.text ? column.text(row) : cellText(column.render(row));
}

export function DataTable<T>({
  columns,
  rows,
  rowKey,
  onRowClick,
  emptyTitle = 'No matching records',
  emptyDescription = 'Try clearing active search or branch filters.',
  exportName,
  searchLabel,
}: {
  columns: TableColumn<T>[];
  rows: T[];
  rowKey: (row: T) => string;
  onRowClick?: (row: T) => void;
  emptyTitle?: string;
  emptyDescription?: string;
  /** Shows a "Download CSV" button and names the file. */
  exportName?: string;
  /** Shows a search box over the table, named by this text. */
  searchLabel?: string;
}) {
  const [query, setQuery] = useState('');
  const [sort, setSort] = useState<{ key: string; direction: 'asc' | 'desc' } | null>(null);
  const [pageSize, setPageSize] = useState(25);
  const [page, setPage] = useState(0);

  const matchingRows = useMemo(() => {
    const words = query.trim().toLowerCase().split(/\s+/).filter(Boolean);
    if (words.length === 0) return rows;
    return rows.filter((row) => {
      const text = columns
        .filter((col) => col.sortable !== false)
        .map((col) => readCell(col, row))
        .join(' ')
        .toLowerCase();
      return words.every((word) => text.includes(word));
    });
    // Columns are rebuilt on every render, so the rows and query are enough.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [rows, query]);

  const sortedRows = useMemo(() => {
    const column = sort && columns.find((col) => col.key === sort.key);
    if (!sort || !column) return matchingRows;
    return sortRows(matchingRows, (row) => readCell(column, row), sort.direction);
    // Columns are rebuilt on every render, so the key is enough here.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [matchingRows, sort]);

  const pageCount = Math.max(1, Math.ceil(matchingRows.length / pageSize));
  // A filter can leave fewer pages than before.
  const currentPage = Math.min(page, pageCount - 1);
  const firstIndex = currentPage * pageSize;
  const pageRows = sortedRows.slice(firstIndex, firstIndex + pageSize);

  const toggleSort = (key: string) => {
    setPage(0);
    setSort((current) => {
      if (current?.key !== key) return { key, direction: 'asc' };
      return current.direction === 'asc' ? { key, direction: 'desc' } : null;
    });
  };

  const handleExport = () => {
    const exported = columns.filter((col) => col.sortable !== false);
    downloadCsv(
      exportName ?? 'records',
      toCsv(
        exported.map((col) => col.header),
        sortedRows.map((row) => exported.map((col) => readCell(col, row)))
      )
    );
  };

  const handleRowKeyDown = (e: KeyboardEvent<HTMLElement>, row: T) => {
    if (!onRowClick) return;
    if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault();
      onRowClick(row);
    }
  };

  if (rows.length === 0) {
    return (
      <div
        className="rounded-xl border p-8 sm:p-10 text-center"
        style={{
          backgroundColor: 'var(--bg-surface)',
          borderColor: 'var(--border-subtle)',
        }}
      >
        <p className="text-sm font-semibold" style={{ color: 'var(--text-primary)' }}>
          {emptyTitle}
        </p>
        <p className="mt-1 text-xs" style={{ color: 'var(--text-muted)' }}>
          {emptyDescription}
        </p>
      </div>
    );
  }

  return (
    <div
      className="rounded-xl border overflow-hidden"
      style={{
        backgroundColor: 'var(--bg-surface)',
        borderColor: 'var(--border-subtle)',
      }}
    >
      {searchLabel && (
        <div className="border-b p-3" style={{ borderColor: 'var(--border-subtle)' }}>
          <input
            type="search"
            value={query}
            onChange={(e) => {
              setQuery(e.target.value);
              setPage(0);
            }}
            placeholder={searchLabel}
            aria-label={searchLabel}
            className="w-full max-w-sm rounded-lg border px-3 py-2 text-sm"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          />
        </div>
      )}
      {matchingRows.length === 0 && (
        <p className="p-8 text-center text-sm" style={{ color: 'var(--text-secondary)' }}>
          Nothing matches &quot;{query.trim()}&quot;.
        </p>
      )}

      {/* Mobile Card View (< 640px) */}
      <div className="sm:hidden divide-y" style={{ borderColor: 'var(--border-subtle)' }}>
        {pageRows.map((row) => (
          <div
            key={rowKey(row)}
            role={onRowClick ? 'button' : undefined}
            tabIndex={onRowClick ? 0 : undefined}
            onClick={onRowClick ? () => onRowClick(row) : undefined}
            onKeyDown={onRowClick ? (e) => handleRowKeyDown(e, row) : undefined}
            className={`p-4 space-y-2.5 transition ${
              onRowClick
                ? 'cursor-pointer active:bg-blue-50/50 dark:active:bg-slate-800/50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-blue-500'
                : ''
            }`}
          >
            {columns.map((col, idx) => (
              <div key={col.key} className="flex items-start justify-between gap-3 text-xs">
                <span className="font-semibold text-slate-500 shrink-0">{col.header}:</span>
                <div
                  className={`min-w-0 ${col.align === 'right' ? 'text-right' : 'text-left'} ${
                    idx === 0 ? 'font-medium' : ''
                  }`}
                  style={{ color: 'var(--text-primary)' }}
                >
                  {col.render(row)}
                </div>
              </div>
            ))}
          </div>
        ))}
      </div>

      {/* Desktop / Tablet Table View (>= 640px) */}
      <div className="hidden sm:block overflow-x-auto">
        <table className="w-full text-left border-collapse text-sm">
          <thead className="sticky top-0 z-10">
            <tr
              className="border-b text-xs uppercase tracking-wider"
              style={{
                backgroundColor: 'var(--bg-surface-subtle)',
                borderColor: 'var(--border-subtle)',
                color: 'var(--text-muted)',
              }}
            >
              {columns.map((col) => (
                <th
                  key={col.key}
                  aria-sort={
                    sort?.key !== col.key ? undefined : sort.direction === 'asc' ? 'ascending' : 'descending'
                  }
                  className={`px-4 py-3 font-semibold whitespace-nowrap ${
                    col.align === 'right' ? 'text-right' : 'text-left'
                  }`}
                >
                  {col.sortable === false ? (
                    col.header
                  ) : (
                    <button
                      type="button"
                      onClick={() => toggleSort(col.key)}
                      className="inline-flex items-center gap-1 rounded uppercase tracking-wider font-semibold focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-blue-500"
                    >
                      {col.header}
                      {sort?.key !== col.key ? (
                        <ArrowUpDown className="h-3 w-3 opacity-50" aria-hidden />
                      ) : sort.direction === 'asc' ? (
                        <ArrowUp className="h-3 w-3" aria-hidden />
                      ) : (
                        <ArrowDown className="h-3 w-3" aria-hidden />
                      )}
                    </button>
                  )}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {pageRows.map((row) => (
              <tr
                key={rowKey(row)}
                tabIndex={onRowClick ? 0 : undefined}
                onClick={onRowClick ? () => onRowClick(row) : undefined}
                onKeyDown={onRowClick ? (e) => handleRowKeyDown(e, row) : undefined}
                className={`border-b last:border-b-0 transition ${
                  onRowClick
                    ? 'cursor-pointer hover:bg-blue-50/40 dark:hover:bg-slate-800/40 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-blue-500'
                    : ''
                }`}
                style={{ borderColor: 'var(--border-subtle)' }}
              >
                {columns.map((col) => (
                  <td
                    key={col.key}
                    className={`px-4 py-3 align-middle ${
                      col.align === 'right' ? 'text-right tabular-nums' : 'text-left'
                    }`}
                    style={{ color: 'var(--text-primary)' }}
                  >
                    {col.render(row)}
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {(rows.length > PAGE_SIZES[0]! || exportName) && (
        <div
          className="flex flex-wrap items-center justify-between gap-3 border-t px-4 py-3 text-xs"
          style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-secondary)' }}
        >
          <p aria-live="polite">
            {matchingRows.length === 0 ? 0 : firstIndex + 1} to {Math.min(firstIndex + pageSize, matchingRows.length)} of {matchingRows.length}
          </p>
          <div className="flex flex-wrap items-center gap-2">
            {exportName && (
              <button
                type="button"
                onClick={handleExport}
                className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 font-semibold"
                style={{ borderColor: 'var(--border-subtle)' }}
              >
                <Download className="h-3.5 w-3.5" aria-hidden /> Download CSV
              </button>
            )}
            {rows.length > PAGE_SIZES[0]! && (
              <>
                <select
                  aria-label="Rows per page"
                  value={pageSize}
                  onChange={(e) => {
                    setPageSize(Number(e.target.value));
                    setPage(0);
                  }}
                  className="rounded-lg border px-2 py-1.5"
                  style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
                >
                  {PAGE_SIZES.map((size) => (
                    <option key={size} value={size}>
                      {size} per page
                    </option>
                  ))}
                </select>
                <button
                  type="button"
                  aria-label="Previous page"
                  disabled={currentPage === 0}
                  onClick={() => setPage(currentPage - 1)}
                  className="rounded-lg border p-1.5 disabled:opacity-40"
                  style={{ borderColor: 'var(--border-subtle)' }}
                >
                  <ChevronLeft className="h-4 w-4" aria-hidden />
                </button>
                <span>
                  Page {currentPage + 1} of {pageCount}
                </span>
                <button
                  type="button"
                  aria-label="Next page"
                  disabled={currentPage >= pageCount - 1}
                  onClick={() => setPage(currentPage + 1)}
                  className="rounded-lg border p-1.5 disabled:opacity-40"
                  style={{ borderColor: 'var(--border-subtle)' }}
                >
                  <ChevronRight className="h-4 w-4" aria-hidden />
                </button>
              </>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
