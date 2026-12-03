import { NextResponse } from 'next/server';
import { createClient } from '@supabase/supabase-js';
import { verifyFirebaseIdToken } from '@/server/auth/firebase-jwt';
import { getServerEnvConfig, ServerConfigError } from '@/server/config/env';

function getAdminClient() {
  const { supabaseUrl, supabaseServiceRoleKey } = getServerEnvConfig();
  return createClient(supabaseUrl, supabaseServiceRoleKey, {
    auth: { persistSession: false },
  });
}

function extractBearerToken(req: Request): string | null {
  const authHeader = req.headers.get('authorization') || '';
  if (!authHeader.startsWith('Bearer ')) return null;
  const token = authHeader.slice(7).trim();
  return token.length > 0 ? token : null;
}

/**
 * GET /api/public/user/nid-verification?userId=...
 * Returns the authenticated caller's own NID verification status.
 */
export async function GET(req: Request) {
  const token = extractBearerToken(req);
  if (!token) {
    return NextResponse.json(
      { error: 'Unauthorized: Bearer token required.' },
      { status: 401 }
    );
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const url = new URL(req.url);
    const requestedUserId = url.searchParams.get('userId')?.trim();

    if (requestedUserId && requestedUserId !== verified.uid) {
      return NextResponse.json(
        { error: 'Forbidden: cannot read another user verification status.' },
        { status: 403 }
      );
    }

    const userId = verified.uid;
    const supabase = getAdminClient();

    const { data: user, error: userErr } = await supabase
      .from('users')
      .select('user_id, full_name, verification_status, privacy_settings')
      .eq('user_id', userId)
      .maybeSingle();

    if (userErr) {
      return NextResponse.json({ error: userErr.message }, { status: 500 });
    }

    const verificationStatus = user?.verification_status || 'unverified';
    const privacy = (user?.privacy_settings as Record<string, unknown>) || {};

    let reviewNotes: string | null = null;
    let submittedAt = privacy.nid_submitted_at as string | null;
    let nidNumber = privacy.nid_number as string | null;

    const { data: wp } = await supabase
      .from('worker_profiles')
      .select('worker_profile_id')
      .eq('user_id', userId)
      .maybeSingle();

    if (wp?.worker_profile_id) {
      const { data: verifRow } = await supabase
        .from('verifications')
        .select('status, review_notes, created_at, document_number')
        .eq('worker_profile_id', wp.worker_profile_id)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();

      if (verifRow) {
        reviewNotes = verifRow.review_notes;
        if (!submittedAt) submittedAt = verifRow.created_at;
        if (!nidNumber) nidNumber = verifRow.document_number;
      }
    }

    return NextResponse.json({
      success: true,
      status: verificationStatus,
      nidNumber: nidNumber || null,
      submittedAt: submittedAt || null,
      reviewNotes: reviewNotes || null,
      fullName: user?.full_name || null,
    });
  } catch (err: unknown) {
    if (err instanceof ServerConfigError) {
      return NextResponse.json({ error: err.message }, { status: err.statusCode });
    }
    const msg = err instanceof Error ? err.message : 'Unauthorized';
    return NextResponse.json({ error: msg }, { status: 401 });
  }
}

/**
 * POST /api/public/user/nid-verification
 * Submits the authenticated caller's NID document for compliance inspection.
 */
export async function POST(req: Request) {
  const token = extractBearerToken(req);
  if (!token) {
    return NextResponse.json(
      { error: 'Unauthorized: Bearer token required.' },
      { status: 401 }
    );
  }

  try {
    const verified = await verifyFirebaseIdToken(token);
    const body = await req.json();
    const {
      userId: requestedUserId,
      nidNumber,
      fullName,
      dateOfBirth,
      frontImageUrl,
      backImageUrl,
      documentType = 'National ID (NID)',
    } = body;

    if (requestedUserId && requestedUserId !== verified.uid) {
      return NextResponse.json(
        { error: 'Forbidden: cannot submit verification for another user.' },
        { status: 403 }
      );
    }

    const userId = verified.uid;
    if (!nidNumber) {
      return NextResponse.json(
        { error: 'nidNumber is required' },
        { status: 400 }
      );
    }

    // Validate NID length (Bangladesh Smart NID: 10 digits, Old NID: 13 or 17 digits)
    const cleanNid = String(nidNumber).replace(/\D/g, '');
    if (cleanNid.length !== 10 && cleanNid.length !== 13 && cleanNid.length !== 17) {
      return NextResponse.json(
        { error: 'Bangladesh National ID must be 10 digits (Smart NID) or 13/17 digits (Classic NID).' },
        { status: 400 }
      );
    }

    const supabase = getAdminClient();
    const nowIso = new Date().toISOString();

    const { data: existingUser } = await supabase
      .from('users')
      .select('privacy_settings')
      .eq('user_id', userId)
      .maybeSingle();

    const existingPrivacy = (existingUser?.privacy_settings as Record<string, unknown>) || {};
    const updatedPrivacy = {
      ...existingPrivacy,
      nid_number: cleanNid,
      nid_dob: dateOfBirth || null,
      nid_full_name: fullName || null,
      nid_front_url: frontImageUrl || null,
      nid_back_url: backImageUrl || null,
      nid_submitted_at: nowIso,
    };

    await supabase
      .from('users')
      .update({
        verification_status: 'pending',
        privacy_settings: updatedPrivacy,
        updated_at: nowIso,
      })
      .eq('user_id', userId);

    let workerProfileId: string | null = null;
    const { data: existingWp } = await supabase
      .from('worker_profiles')
      .select('worker_profile_id')
      .eq('user_id', userId)
      .maybeSingle();

    if (existingWp?.worker_profile_id) {
      workerProfileId = existingWp.worker_profile_id;
      await supabase
        .from('worker_profiles')
        .update({ verification_status: 'Pending' })
        .eq('worker_profile_id', workerProfileId);
    } else {
      const { data: branch } = await supabase
        .from('branches')
        .select('branch_id')
        .limit(1)
        .maybeSingle();

      const { data: newWp } = await supabase
        .from('worker_profiles')
        .insert({
          user_id: userId,
          branch_id: branch?.branch_id || null,
          title: 'Citizen Member',
          verification_status: 'Pending',
          location: 'Dhaka, Bangladesh',
          working_area: 'All Dhaka City',
        })
        .select('worker_profile_id')
        .single();

      if (newWp?.worker_profile_id) {
        workerProfileId = newWp.worker_profile_id;
      }
    }

    if (workerProfileId) {
      await supabase.from('verifications').insert({
        worker_profile_id: workerProfileId,
        document_type: documentType,
        document_number: cleanNid,
        document_file_url: frontImageUrl || '',
        status: 'Pending',
        review_notes: `NID submission | Name: ${fullName || 'Citizen'} | DOB: ${dateOfBirth || 'N/A'}`,
      });
    }

    return NextResponse.json({
      success: true,
      status: 'pending',
      message: 'NID submitted successfully. Our compliance team will review your verification.',
    });
  } catch (err: unknown) {
    if (err instanceof ServerConfigError) {
      return NextResponse.json({ error: err.message }, { status: err.statusCode });
    }
    const msg = err instanceof Error ? err.message : 'Internal Server Error';
    const status = msg.toLowerCase().includes('token') || msg.toLowerCase().includes('jwt') ? 401 : 500;
    return NextResponse.json({ error: msg }, { status });
  }
}
