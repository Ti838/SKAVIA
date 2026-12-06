import crypto from 'crypto';
import { NextResponse } from 'next/server';
import { getServerEnvConfig } from '@/server/config/env';
import { createClient } from '@supabase/supabase-js';
import {
  derivePhoneBridgeCredentials,
  isValidEmail,
  normalizeEmail,
  verifyOtpChallenge,
} from '@/server/services/sms-otp';

export const dynamic = 'force-dynamic';

export async function POST(req: Request) {
  try {
    const body = await req.json().catch(() => ({}));
    const rawEmail = String(body.email || '').trim();
    const smsCode = String(body.smsCode || body.otp || '').trim();
    const verificationId = String(body.verificationId || '').trim();
    const fullName = String(body.fullName || '').trim();

    if (!rawEmail || !isValidEmail(rawEmail)) {
      return NextResponse.json(
        { success: false, error: 'A valid email address is required.' },
        { status: 400 }
      );
    }

    if (!/^\d{6}$/.test(smsCode)) {
      return NextResponse.json(
        { success: false, error: 'A valid 6-digit verification code is required.' },
        { status: 400 }
      );
    }

    const normalizedEmail = normalizeEmail(rawEmail);
    const cfg = getServerEnvConfig();
    const supabase = createClient(cfg.supabaseUrl, cfg.supabaseServiceRoleKey, {
      auth: { persistSession: false },
    });

    const verified = await verifyOtpChallenge({
      supabase,
      scope: 'email_otp',
      otpKey: `otp_pending:email:${normalizedEmail}`,
      smsCode,
      verificationId: verificationId || undefined,
      secret: cfg.adminSessionSecret,
    });

    if (!verified.ok) {
      return NextResponse.json(
        { success: false, error: verified.error },
        { status: verified.status }
      );
    }

    const { data: existingUser } = await supabase
      .from('users')
      .select('user_id, full_name, email, phone, active_mode, verification_status')
      .eq('email', normalizedEmail)
      .maybeSingle();

    const displayName =
      fullName || existingUser?.full_name || 'SKAVIA Member';
    const activeMode = existingUser?.active_mode || 'customer';

    if (existingUser) {
      const currentStatus = String(existingUser.verification_status ?? '').toLowerCase();
      const shouldPreserveKycStatus =
        currentStatus === 'verified' || currentStatus === 'pending' || currentStatus === 'submitted';
      await supabase
        .from('users')
        .update({
          ...(shouldPreserveKycStatus ? {} : { verification_status: 'email_verified' }),
          ...(fullName && fullName !== existingUser.full_name
            ? { full_name: fullName }
            : {}),
          updated_at: new Date().toISOString(),
        })
        .eq('user_id', existingUser.user_id);
    }

    const { bridgeEmail, bridgePassword } = derivePhoneBridgeCredentials(
      normalizedEmail,
      cfg.adminSessionSecret
    );

    // Mint a real Firebase Custom Token via Supabase Edge Function so Email OTP
    // seamlessly signs into both new and existing Firebase email/Google accounts.
    let customToken: string | null = null;
    let resolvedUid: string | null = existingUser?.user_id || null;

    const exchangeSecret = crypto.randomBytes(32).toString('hex');
    const exchangeHash = `sha256:${crypto.createHash('sha256').update(exchangeSecret).digest('hex')}`;
    const exchangeExpires = new Date(Date.now() + 2 * 60 * 1000).toISOString();

    const { error: exInsertErr } = await supabase.from('user_sessions').insert({
      user_id: `otp_exchange:${normalizedEmail}`,
      device_id: exchangeHash,
      device_name: 'email_otp_exchange',
      app_scope: 'email_otp_exchange',
      expires_at: exchangeExpires,
      is_revoked: false,
    });

    if (!exInsertErr) {
      const fnKey =
        process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY?.trim() ||
        cfg.supabaseServiceRoleKey;
      const fnRes = await fetch(
        `${cfg.supabaseUrl}/functions/v1/sync-firebase-auth`,
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            apikey: fnKey,
            Authorization: `Bearer ${fnKey}`,
          },
          body: JSON.stringify({
            mode: 'exchange_email_otp',
            exchangeToken: exchangeSecret,
            email: normalizedEmail,
            fullName: displayName,
          }),
        }
      ).catch(() => null);

      if (fnRes?.ok) {
        const fnJson = (await fnRes.json().catch(() => ({}))) as {
          ok?: boolean;
          uid?: string;
          customToken?: string;
        };
        if (fnJson.ok && typeof fnJson.customToken === 'string') {
          customToken = fnJson.customToken;
          if (fnJson.uid) {
            resolvedUid = fnJson.uid;
          }
        }
      }
    }

    return NextResponse.json({
      success: true,
      customToken,
      user: {
        uid: resolvedUid,
        email: normalizedEmail,
        phoneNumber: existingUser?.phone || null,
        displayName,
        activeMode,
        existingEmail: null,
        bridgeEmail,
        bridgePassword,
      },
      message: 'Email verified successfully.',
    });
  } catch (err: unknown) {
    console.error('[public/auth/email/verify-otp]', err);
    return NextResponse.json(
      { success: false, error: 'Email verification failed. Please retry.' },
      { status: 500 }
    );
  }
}
