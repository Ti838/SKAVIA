import { createRemoteJWKSet, jwtVerify } from 'jose';
import { getServerEnvConfig } from '../config/env';

const FIREBASE_JWKS = createRemoteJWKSet(
  new URL(
    'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'
  )
);

export interface VerifiedFirebaseToken {
  uid: string;
  email: string | null;
  emailVerified: boolean;
  mfaVerified: boolean;
  mfaMethod: string | null;
  authTime: number | null;
  /** How they signed in, such as 'password' or 'google.com'. */
  signInProvider: string | null;
}

const MAX_RECENT_AUTH_AGE_MS = 5 * 60 * 1000;
const MAX_AUTH_TIME_CLOCK_SKEW_MS = 60 * 1000;

export function isRecentAuthentication(
  authTime: number | null,
  nowMs = Date.now()
): boolean {
  if (authTime === null) return false;
  const authTimeMs = authTime * 1000;
  const ageMs = nowMs - authTimeMs;
  return (
    Number.isFinite(authTimeMs) &&
    ageMs <= MAX_RECENT_AUTH_AGE_MS &&
    ageMs >= -MAX_AUTH_TIME_CLOCK_SKEW_MS
  );
}

export async function verifyFirebaseIdToken(
  idToken: string
): Promise<VerifiedFirebaseToken> {
  const config = getServerEnvConfig();

  // In automated test environments only, verify HS256 harness tokens signed with adminSessionSecret
  if (config.isTestHarness && idToken.startsWith('test-harness.')) {
    const raw = idToken.slice('test-harness.'.length);
    const secret = new TextEncoder().encode(config.adminSessionSecret);
    const { payload } = await jwtVerify(raw, secret, {
      issuer: 'skavia-test-harness',
      audience: config.firebaseProjectId,
    });
    const uid = typeof payload.sub === 'string' ? payload.sub : '';
    if (!uid) throw new Error('Invalid test token subject');
    const secondFactor =
      typeof payload.mfa_method === 'string' ? payload.mfa_method : null;
    return {
      uid,
      email: typeof payload.email === 'string' ? payload.email : null,
      emailVerified: payload.email_verified !== false,
      mfaVerified: Boolean(secondFactor),
      mfaMethod: secondFactor,
      authTime:
        typeof payload.auth_time === 'number' &&
        Number.isSafeInteger(payload.auth_time)
          ? payload.auth_time
          : null,
      signInProvider:
        typeof payload.sign_in_provider === 'string' ? payload.sign_in_provider : null,
    };
  }

  const { payload } = await jwtVerify(idToken, FIREBASE_JWKS, {
    issuer: `https://securetoken.google.com/${config.firebaseProjectId}`,
    audience: config.firebaseProjectId,
  });

  const uid = typeof payload.sub === 'string' ? payload.sub : '';
  if (!uid) {
    throw new Error('Firebase token missing subject (uid).');
  }

  const fbClaim =
    payload.firebase && typeof payload.firebase === 'object'
      ? (payload.firebase as Record<string, unknown>)
      : undefined;
  const secondFactor =
    fbClaim && typeof fbClaim.sign_in_second_factor === 'string'
      ? fbClaim.sign_in_second_factor
      : null;

  return {
    uid,
    email: typeof payload.email === 'string' ? payload.email : null,
    emailVerified: payload.email_verified === true,
    mfaVerified: Boolean(secondFactor),
    mfaMethod: secondFactor,
    authTime:
      typeof payload.auth_time === 'number' &&
      Number.isSafeInteger(payload.auth_time)
        ? payload.auth_time
        : null,
    signInProvider:
      typeof fbClaim?.sign_in_provider === 'string' ? fbClaim.sign_in_provider : null,
  };
}

