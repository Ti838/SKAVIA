'use client';

import { Suspense, useEffect, useState, type FormEvent } from 'react';
import Link from 'next/link';
import { useSearchParams } from 'next/navigation';
import { CheckCircle2, ShieldCheck } from 'lucide-react';
import {
  createInvitedAdminFirebaseAccount,
  isFirebaseWebConfigured,
  sendConfirmationIfUnverified,
  signInAdminWithEmail,
  signInAdminWithGoogle,
} from '@/lib/firebase-client';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';

interface StaffInviteMeta {
  invitation_id: string;
  full_name: string;
  email: string;
  maskedEmail: string;
  designation: string;
  staff_role: string;
  employment_type: string;
  department_name: string;
  expires_at: string;
}

export default function StaffActivatePage() {
  return (
    <Suspense
      fallback={
        <div className="min-h-screen flex items-center justify-center bg-slate-950 text-slate-400 text-sm">
          Verifying SKAVIA Staff Invitation...
        </div>
      }
    >
      <StaffActivateContent />
    </Suspense>
  );
}

function StaffActivateContent() {
  const params = useSearchParams();
  const token = (params.get('token') || '').trim();

  const [invite, setInvite] = useState<StaffInviteMeta | null>(null);
  const [fullName, setFullName] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [activatedCode, setActivatedCode] = useState<string | null>(null);

  useEffect(() => {
    async function verify() {
      if (!token) {
        setError('Invitation token is missing from this URL.');
        setLoading(false);
        return;
      }
      try {
        const res = await fetch(`/api/public/staff-invitations/verify?token=${encodeURIComponent(token)}`);
        const body = (await res.json().catch(() => ({}))) as {
          invitation?: StaffInviteMeta;
          error?: string;
        };
        if (!res.ok || !body.invitation) {
          throw new Error(body.error || 'Staff invitation link could not be verified.');
        }
        setInvite(body.invitation);
        setFullName(body.invitation.full_name);
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Unable to verify staff invitation.');
      } finally {
        setLoading(false);
      }
    }
    void verify();
  }, [token]);

  async function finalizeActivation(idToken: string) {
    const res = await fetch('/api/public/staff-invitations/activate', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        token,
        idToken,
        fullName: fullName.trim() || undefined,
      }),
    });
    const body = (await res.json().catch(() => ({}))) as {
      activated?: boolean;
      employeeCode?: string;
      error?: string;
    };
    if (!res.ok || !body.activated) {
      throw new Error(body.error || 'Could not activate staff profile.');
    }
    setActivatedCode(body.employeeCode || 'SKV-STF');
  }

  async function handlePasswordActivate(e: FormEvent) {
    e.preventDefault();
    if (!invite) return;
    setBusy(true);
    setError(null);
    try {
      let idToken: string | undefined;
      try {
        idToken = await createInvitedAdminFirebaseAccount({
          email: invite.email,
          password,
          fullName: fullName.trim() || invite.full_name,
        });
      } catch {
        const signRes = await signInAdminWithEmail(invite.email, password);
        idToken = signRes.idToken;
      }
      if (!idToken) throw new Error('Unable to obtain verified credential.');
      if (await sendConfirmationIfUnverified()) {
        setError(
          `We sent a mail to ${invite.maskedEmail}. Open the link in it, then come back and use the same password. With Google you can skip this step.`
        );
        return;
      }
      await finalizeActivation(idToken);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Activation failed.');
    } finally {
      setBusy(false);
    }
  }

  async function handleGoogleActivate() {
    if (!invite) return;
    setBusy(true);
    setError(null);
    try {
      const res = await signInAdminWithGoogle(invite.email);
      if (!res.idToken) throw new Error('Unable to complete Google verification.');
      await finalizeActivation(res.idToken);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Google activation failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="min-h-screen flex items-center justify-center p-6 bg-[#04133F] text-slate-100">
      <div className="w-full max-w-md rounded-2xl border border-white/10 bg-[#071538] p-7 space-y-5">
        <div className="flex items-center gap-3">
          <div className="h-10 w-10 rounded-xl bg-slate-950 border border-slate-800 flex items-center justify-center">
            <SkaviaBrandMark variant="emblem" size={26} />
          </div>
          <div>
            <h1 className="text-lg font-bold">SKAVIA Staff Onboarding</h1>
            <p className="text-xs text-slate-400">Single-use HR invitation verification</p>
          </div>
        </div>

        {loading && <p className="text-xs text-slate-400">Checking invitation link...</p>}

        {error && (
          <div className="rounded-xl border border-red-500/40 bg-red-500/10 p-3 text-xs text-red-200">
            {error}
          </div>
        )}

        {activatedCode ? (
          <div className="space-y-4">
            <div className="rounded-xl border border-emerald-500/40 bg-emerald-500/10 p-4 text-xs text-emerald-200 flex items-start gap-2.5">
              <CheckCircle2 className="h-5 w-5 text-emerald-400 shrink-0" />
              <div>
                <p className="font-bold">Staff Account Activated!</p>
                <p className="mt-1">
                  Employee Code: <strong className="font-mono-code">{activatedCode}</strong>
                </p>
              </div>
            </div>
            <Link
              href="/staff-login"
              className="block text-center rounded-xl bg-blue-600 hover:bg-blue-500 py-2.5 text-sm font-semibold text-white"
            >
              Sign In to Staff Portal
            </Link>
          </div>
        ) : (
          invite && (
            <>
              <div className="rounded-xl border border-slate-800 bg-slate-950 p-3.5 text-xs space-y-1">
                <p><strong>Email:</strong> {invite.maskedEmail}</p>
                <p><strong>Department:</strong> {invite.department_name}</p>
                <p><strong>Designation:</strong> {invite.designation}</p>
                <p><strong>Assigned Role:</strong> {invite.staff_role}</p>
              </div>

              <button
                type="button"
                disabled={busy || !isFirebaseWebConfigured()}
                onClick={() => void handleGoogleActivate()}
                className="w-full rounded-xl bg-white py-2.5 text-sm font-semibold text-[#071433] disabled:opacity-50"
              >
                Continue with Google ({invite.maskedEmail})
              </button>
              <p className="text-center text-xs text-slate-400">or use a password</p>

              <form onSubmit={handlePasswordActivate} className="space-y-3">
                <input
                  required
                  value={fullName}
                  onChange={(e) => setFullName(e.target.value)}
                  placeholder="Full Name"
                  className="w-full rounded-xl border border-slate-700 bg-slate-950 px-3 py-2 text-sm text-white"
                />
                <input
                  required
                  minLength={8}
                  type="password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="Create Password (min 8 chars)"
                  className="w-full rounded-xl border border-slate-700 bg-slate-950 px-3 py-2 text-sm text-white"
                />
                <button
                  type="submit"
                  disabled={busy || !isFirebaseWebConfigured()}
                  className="w-full rounded-xl bg-blue-600 hover:bg-blue-500 disabled:opacity-50 py-2.5 text-sm font-semibold text-white"
                >
                  {busy ? 'Activating...' : 'Complete Onboarding & Activate'}
                </button>
              </form>

            </>
          )
        )}

        <div className="pt-2 border-t border-slate-800 flex items-center gap-1.5 text-[11px] text-slate-400">
          <ShieldCheck className="h-3.5 w-3.5 text-emerald-400" />
          Email-bound single-use corporate onboarding
        </div>
      </div>
    </div>
  );
}
