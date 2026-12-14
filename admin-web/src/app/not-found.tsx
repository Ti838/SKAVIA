import Link from 'next/link';
import { ArrowLeft, Download, Search } from 'lucide-react';

export default function NotFoundPage() {
  return (
    <div
      className="min-h-screen flex items-center justify-center p-6"
      style={{ backgroundColor: 'var(--bg-canvas)', color: 'var(--text-primary)' }}
    >
      <div
        className="w-full max-w-md rounded-2xl border p-8 text-center space-y-5 shadow-xl"
        style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
      >
        <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-2xl bg-blue-500/15 text-blue-600 dark:text-sky-400">
          <Search className="h-6 w-6" />
        </div>
        <div className="space-y-2">
          <p className="text-xs font-mono font-bold uppercase tracking-widest text-blue-600 dark:text-sky-400">
            404 · Page Not Found
          </p>
          <h1 className="text-2xl font-extrabold tracking-tight">Route Not Available</h1>
          <p className="text-sm leading-relaxed" style={{ color: 'var(--text-secondary)' }}>
            The requested SKAVIA page does not exist or may have moved.
          </p>
        </div>
        <div className="flex flex-wrap items-center justify-center gap-3 pt-2">
          <Link
            href="/"
            className="inline-flex items-center gap-2 rounded-xl px-5 py-2.5 text-sm font-semibold transition hover:brightness-110"
            style={{ backgroundColor: 'var(--brand-primary)', color: 'var(--on-brand-primary)' }}
          >
            <ArrowLeft className="h-4 w-4" />
            <span>SKAVIA Home</span>
          </Link>
          <Link
            href="/download"
            className="inline-flex items-center gap-2 rounded-xl border px-5 py-2.5 text-sm font-semibold transition hover:bg-slate-100 dark:hover:bg-slate-800"
            style={{ borderColor: 'var(--border-subtle)' }}
          >
            <Download className="h-4 w-4" />
            <span>Download App</span>
          </Link>
        </div>
      </div>
    </div>
  );
}
