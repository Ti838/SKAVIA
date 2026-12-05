import { createClient } from '@supabase/supabase-js';
import { NextResponse } from 'next/server';
import { z } from 'zod';
import { extractClientIp } from '@/server/audit/logger';
import { getServerEnvConfig } from '@/server/config/env';

const CAREER_WINDOW_MS = 15 * 60 * 1000;
const careerHits = new Map<string, number[]>();

function isRateLimited(ip: string, now = Date.now()): boolean {
  if (!ip || ip === 'unknown') return false;
  const fresh = (careerHits.get(ip) ?? []).filter((t) => now - t < CAREER_WINDOW_MS);
  if (fresh.length >= 6) {
    careerHits.set(ip, fresh);
    return true;
  }
  fresh.push(now);
  careerHits.set(ip, fresh);
  return false;
}

function getServiceDb() {
  const cfg = getServerEnvConfig();
  return createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

export async function GET() {
  try {
    const db = getServiceDb();
    const { data, error } = await db
      .from('job_postings')
      .select(
        'posting_id, department_id, branch_id, title, employment_type, location, description, requirements, status, created_at, departments(name)'
      )
      .eq('status', 'Published')
      .order('created_at', { ascending: false })
      .limit(50);

    if (error) return NextResponse.json({ error: error.message }, { status: 500 });
    return NextResponse.json({ postings: data ?? [] });
  } catch {
    return NextResponse.json({ postings: [] });
  }
}

const CareerApplicationSchema = z.object({
  postingId: z.string().uuid(),
  applicantName: z.string().trim().min(2).max(150),
  applicantEmail: z.string().trim().email().max(180),
  applicantPhone: z.string().trim().max(40).optional(),
  resumeUrl: z.string().trim().url().max(500).optional().or(z.literal('')),
  coverNote: z.string().trim().min(10).max(3000),
});

export async function POST(req: Request) {
  try {
    const ip = extractClientIp(req);
    if (isRateLimited(ip)) {
      return NextResponse.json(
        { error: 'Too many applications submitted recently. Please try again later.' },
        { status: 429 }
      );
    }

    const input = CareerApplicationSchema.parse(await req.json());
    const db = getServiceDb();

    const { data: posting } = await db
      .from('job_postings')
      .select('posting_id, status')
      .eq('posting_id', input.postingId)
      .maybeSingle();

    if (!posting || posting.status !== 'Published') {
      return NextResponse.json(
        { error: 'This position is no longer accepting applications.' },
        { status: 404 }
      );
    }

    const { data, error } = await db
      .from('job_applications')
      .insert({
        posting_id: input.postingId,
        applicant_name: input.applicantName,
        applicant_email: input.applicantEmail.toLowerCase(),
        applicant_phone: input.applicantPhone || null,
        resume_url: input.resumeUrl || null,
        cover_note: input.coverNote,
        stage: 'Applied',
      })
      .select('application_id, stage, created_at')
      .single();

    if (error || !data) {
      return NextResponse.json({ error: error?.message || 'Submission failed' }, { status: 500 });
    }

    return NextResponse.json({ application: data }, { status: 201 });
  } catch (err) {
    if (err instanceof z.ZodError) {
      return NextResponse.json(
        { error: err.issues[0]?.message || 'Invalid application fields' },
        { status: 400 }
      );
    }
    return NextResponse.json({ error: 'Unable to process application.' }, { status: 500 });
  }
}
