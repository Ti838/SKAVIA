'use client';

import { useEffect, useState } from 'react';
import { useSearchParams } from 'next/navigation';
import { useTranslation } from '@/lib/l10n/LanguageContext';
import {
  createInvitedAdminFirebaseAccount,
  isFirebaseWebConfigured,
  signInAdminWithEmail,
  sendConfirmationIfUnverified,
  signInAdminWithGoogle,
} from '@/lib/firebase-client';
import { AdminApiError, apiFetch } from '@/lib/api-client';

interface InvitationPreview {
  invitation_id: string;
  full_name: string;
  email: string;
  role_name: 'Company Admin' | 'Branch Manager';
  assigned_branch_names: string[];
  require_approval: boolean;
  expires_at: string;
  status: string;
}

/** What ActivateInvitationContent knows and does; the screen itself only lays it out. */
export function useInvitationActivation() {
  const searchParams = useSearchParams();

  const token = (searchParams.get('token') || '').trim();

  const firebaseConfigured = isFirebaseWebConfigured();

  const { isBengali } = useTranslation();

  const [preview, setPreview] = useState<InvitationPreview | null>(null);

  const [loadingPreview, setLoadingPreview] = useState(true);

  const [previewError, setPreviewError] = useState<string | null>(null);

  const [authMode, setAuthMode] = useState<'new_password' | 'existing_password' | 'google'>(
    'google'
  );

  const [fullName, setFullName] = useState('');

  const [password, setPassword] = useState('');

  const [confirmPassword, setConfirmPassword] = useState('');

  const [acceptedTerms, setAcceptedTerms] = useState(false);

  const [submitting, setSubmitting] = useState(false);

  const [submitError, setSubmitError] = useState<string | null>(null);

  const [activationResult, setActivationResult] = useState<{
    status: string;
    message: string;
    roleName?: 'Company Admin' | 'Branch Manager';
  } | null>(null);

  useEffect(() => {
    if (!token) {
      setPreviewError(
        isBengali
          ? 'এই লিংকে কোনো অ্যাক্টিভেশন টোকেন পাওয়া যায়নি।'
          : 'No activation token found in this link.'
      );
      setLoadingPreview(false);
      return;
    }

    fetch(`/api/public/invitations/verify?token=${encodeURIComponent(token)}`)
      .then(async (res) => {
        const payload = await res.json();
        if (!res.ok) {
          throw new Error(payload?.error?.message || `Invalid token (${res.status})`);
        }
        return payload.invitation as InvitationPreview;
      })
      .then((inv) => {
        setPreview(inv);
        setFullName(inv.full_name);
      })
      .catch((err) => {
        setPreviewError(
          err instanceof Error
            ? err.message
            : isBengali
              ? 'আমন্ত্রণ লিংকটি যাচাই করা যায়নি।'
              : 'Unable to verify invitation link.'
        );
      })
      .finally(() => setLoadingPreview(false));
  }, [token, isBengali]);

  async function handleActivate(e: React.FormEvent) {
    e.preventDefault();
    if (!preview) return;
    setSubmitError(null);

    if (!acceptedTerms) {
      setSubmitError(
        isBengali
          ? 'আপনাকে অবশ্যই স্ক্যাভিয়া প্রশাসনিক সুরক্ষা নীতি মেনে নিতে হবে।'
          : 'You must accept the SKAVIA Administrative Security Policy.'
      );
      return;
    }

    if (authMode === 'new_password') {
      if (password.length < 10) {
        setSubmitError(
          isBengali
            ? 'পাসওয়ার্ড অবশ্যই কমপক্ষে ১০ অক্ষরের হতে হবে।'
            : 'Password must be at least 10 characters long.'
        );
        return;
      }
      if (password !== confirmPassword) {
        setSubmitError(
          isBengali
            ? 'পাসওয়ার্ড নিশ্চিতকরণ মিলছে না।'
            : 'Password confirmation does not match.'
        );
        return;
      }
    }

    setSubmitting(true);
    try {
      let idToken = '';

      if (authMode === 'new_password') {
        idToken = await createInvitedAdminFirebaseAccount({
          email: preview.email,
          password,
          fullName: fullName.trim() || preview.full_name,
        });
      } else if (authMode === 'existing_password') {
        const loginRes = await signInAdminWithEmail(preview.email, password);
        if (!loginRes.idToken) {
          throw new Error(
            isBengali
              ? 'বিদ্যমান পাসওয়ার্ড যাচাই করা যায়নি।'
              : 'Could not verify your existing Firebase credential.'
          );
        }
        idToken = loginRes.idToken;
      } else {
        const loginRes = await signInAdminWithGoogle(preview.email);
        if (!loginRes.idToken) {
          throw new Error(
            isBengali
              ? 'গুগল সাইন ইন থেকে ক্রেডেনশিয়াল পাওয়া যায়নি।'
              : 'Google sign-in did not return a credential.'
          );
        }
        idToken = loginRes.idToken;
      }

      if (await sendConfirmationIfUnverified()) {
        setAuthMode('existing_password');
        setSubmitError(
          isBengali
            ? `${preview.email} ঠিকানায় একটি মেইল পাঠিয়েছি। মেইলের লিংকে চাপুন, তারপর এখানে ফিরে পাসওয়ার্ড দিয়ে আবার চেষ্টা করুন। গুগল একাউন্ট ব্যবহার করলে এই ধাপ লাগে না।`
            : `We sent a mail to ${preview.email}. Open the link in it, then come back and try again with your password. With a Google account you can skip this step.`
        );
        return;
      }

      const res = await apiFetch<{
        status: string;
        message: string;
        roleName?: 'Company Admin' | 'Branch Manager';
      }>(
        '/api/public/invitations/activate',
        {
          method: 'POST',
          body: JSON.stringify({
            token,
            idToken,
            fullName: fullName.trim() || preview.full_name,
            acceptedTerms,
          }),
        }
      );

      setActivationResult(res);
    } catch (err: unknown) {
      if (err instanceof AdminApiError) {
        setSubmitError(`${err.message} (${err.code})`);
      } else if (err instanceof Error) {
        setSubmitError(err.message);
      } else {
        setSubmitError(
          isBengali ? 'অ্যাক্টিভেশন সম্পন্ন করা যায়নি।' : 'Failed to complete activation.'
        );
      }
    } finally {
      setSubmitting(false);
    }
  }

  return {
    firebaseConfigured,
    isBengali,
    preview,
    loadingPreview,
    previewError,
    authMode,
    setAuthMode,
    fullName,
    setFullName,
    password,
    setPassword,
    confirmPassword,
    setConfirmPassword,
    acceptedTerms,
    setAcceptedTerms,
    submitting,
    submitError,
    activationResult,
    handleActivate,
  };
}
