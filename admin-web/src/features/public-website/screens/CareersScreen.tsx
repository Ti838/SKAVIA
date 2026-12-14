'use client';

import { useCallback, useEffect, useState } from 'react';
import Link from 'next/link';
import { Briefcase, MapPin, Send } from 'lucide-react';
import { EmptyPanel, ErrorPanel } from '@/components/ui/StatePanels';
import { PublicPageShell } from '@/features/public-website/components/PublicPageShell';

interface PublicJobPosting {
  posting_id: string;
  title: string;
  employment_type: string;
  location: string;
  description: string;
  requirements: string | null;
  departments?: { name?: string } | Array<{ name?: string }> | null;
}

export function CareersScreen() {
  const [postings, setPostings] = useState<PublicJobPosting[]>([]);
  const [loading, setLoading] = useState(true);
  const [selectedPostingId, setSelectedPostingId] = useState<string>('');
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [phone, setPhone] = useState('');
  const [resumeUrl, setResumeUrl] = useState('');
  const [coverNote, setCoverNote] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [message, setMessage] = useState<string | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const loadJobs = useCallback(async () => {
    setLoading(true);
    setLoadError(null);
    try {
      const res = await fetch('/api/public/careers', { cache: 'no-store' });
      const body = (await res.json().catch(() => ({}))) as { postings?: PublicJobPosting[]; error?: string };
      if (!res.ok) {
        throw new Error(body.error || 'Could not load current job openings.');
      }
      const list = body.postings ?? [];
      setPostings(list);
      setSelectedPostingId((prev) => prev || list[0]?.posting_id || '');
    } catch (err) {
      setLoadError(err instanceof Error ? err.message : 'Unable to load job postings right now.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void loadJobs();
  }, [loadJobs]);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedPostingId) return;
    setSubmitting(true);
    setError(null);
    setMessage(null);
    try {
      const res = await fetch('/api/public/careers', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          postingId: selectedPostingId,
          applicantName: name,
          applicantEmail: email,
          applicantPhone: phone || undefined,
          resumeUrl: resumeUrl || undefined,
          coverNote,
        }),
      });
      const body = (await res.json().catch(() => ({}))) as { error?: string };
      if (!res.ok) throw new Error(body.error || 'Could not submit application');
      setName('');
      setEmail('');
      setPhone('');
      setResumeUrl('');
      setCoverNote('');
      setMessage('Application received cleanly. Our HR team will review and reach out by email.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to submit application.');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <PublicPageShell>
      {() => (
    <div className="max-w-5xl mx-auto px-4 sm:px-6 py-12 space-y-8">
      <div className="space-y-2">
        <span className="inline-flex items-center gap-1.5 text-xs font-mono uppercase tracking-widest text-blue-600 dark:text-blue-400">
          <Briefcase className="h-4 w-4" />
          SKAVIA Internal Careers
        </span>
        <h1 className="text-3xl font-bold tracking-tight" style={{ color: 'var(--text-primary)' }}>
          Join SKAVIA Operations &amp; Corporate Teams
        </h1>
        <p className="text-sm max-w-2xl" style={{ color: 'var(--text-secondary)' }}>
          Internal corporate positions published live from SKAVIA HR. Looking to work as an independent skilled trade specialist?{' '}
          <Link href="/specialists" className="underline font-semibold text-blue-600 dark:text-blue-400">
            Explore Marketplace Specialists
          </Link>
          .
        </p>
      </div>

      {loading ? (
        <div className="text-sm opacity-70">Loading published positions...</div>
      ) : loadError ? (
        <ErrorPanel message={loadError} onRetry={() => void loadJobs()} />
      ) : postings.length === 0 ? (
        <EmptyPanel
          title="No Open Corporate Positions Right Now"
          description="SKAVIA HR publishes new corporate, operations, and engineering openings here when actively hiring."
        />
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <div className="space-y-3">
            {postings.map((p) => {
              const dept = Array.isArray(p.departments) ? p.departments[0] : p.departments;
              const selected = selectedPostingId === p.posting_id;
              return (
                <button
                  key={p.posting_id}
                  type="button"
                  onClick={() => setSelectedPostingId(p.posting_id)}
                  className={`w-full text-left rounded-2xl border p-4 transition ${
                    selected ? 'border-blue-500 bg-blue-500/5' : ''
                  }`}
                  style={{
                    backgroundColor: selected ? undefined : 'var(--bg-surface)',
                    borderColor: selected ? undefined : 'var(--border-subtle)',
                  }}
                >
                  <div className="flex items-start justify-between gap-2">
                    <h2 className="font-bold text-sm" style={{ color: 'var(--text-primary)' }}>
                      {p.title}
                    </h2>
                    <span className="text-[11px] font-mono-code px-2 py-0.5 rounded bg-blue-500/10 text-blue-600 dark:text-blue-400">
                      {p.employment_type}
                    </span>
                  </div>
                  <p className="text-xs mt-1 flex items-center gap-1" style={{ color: 'var(--text-muted)' }}>
                    <MapPin className="h-3.5 w-3.5" />
                    {p.location} {dept?.name ? `· ${dept.name}` : ''}
                  </p>
                  <p className="text-xs mt-2 line-clamp-3" style={{ color: 'var(--text-secondary)' }}>
                    {p.description}
                  </p>
                </button>
              );
            })}
          </div>

          <form
            onSubmit={handleSubmit}
            className="rounded-2xl border p-5 space-y-3 h-fit"
            style={{ backgroundColor: 'var(--bg-surface)', borderColor: 'var(--border-subtle)' }}
          >
            <h3 className="font-bold text-base" style={{ color: 'var(--text-primary)' }}>
              Submit Application
            </h3>
            {message && (
              <div className="rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-3 py-2 text-xs text-emerald-700 dark:text-emerald-300">
                {message}
              </div>
            )}
            {error && (
              <div className="rounded-xl border border-red-500/30 bg-red-500/10 px-3 py-2 text-xs text-red-600 dark:text-red-300">
                {error}
              </div>
            )}
            <input
              required
              minLength={2}
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="Full Name"
              className="w-full rounded-xl border px-3 py-2 text-xs bg-transparent"
              style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
            />
            <input
              required
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="Email Address"
              className="w-full rounded-xl border px-3 py-2 text-xs bg-transparent"
              style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
            />
            <input
              value={phone}
              onChange={(e) => setPhone(e.target.value)}
              placeholder="Phone Number (Optional)"
              className="w-full rounded-xl border px-3 py-2 text-xs bg-transparent"
              style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
            />
            <input
              type="url"
              value={resumeUrl}
              onChange={(e) => setResumeUrl(e.target.value)}
              placeholder="Resume / CV Link (HTTPS URL, Optional)"
              className="w-full rounded-xl border px-3 py-2 text-xs bg-transparent"
              style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
            />
            <textarea
              required
              minLength={10}
              rows={4}
              value={coverNote}
              onChange={(e) => setCoverNote(e.target.value)}
              placeholder="Relevant experience & why you want to join this SKAVIA team..."
              className="w-full rounded-xl border px-3 py-2 text-xs bg-transparent"
              style={{ borderColor: 'var(--border-subtle)', color: 'var(--text-primary)' }}
            />
            <button
              type="submit"
              disabled={submitting}
              className="inline-flex items-center gap-1.5 rounded-xl bg-blue-600 hover:bg-blue-500 text-white px-4 py-2 text-xs font-semibold disabled:opacity-50"
            >
              <Send className="h-3.5 w-3.5" />
              {submitting ? 'Submitting...' : 'Submit Application'}
            </button>
          </form>
        </div>
      )}
    </div>
      )}
    </PublicPageShell>
  );
}
