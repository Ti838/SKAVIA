import { NextResponse } from 'next/server';
import { IdentifierLookupSchema } from '@/lib/contracts';
import { resolvePortalSurfaceFromRequest } from '@/server/auth/surface';
import { getAdminRepository } from '@/server/db/store-factory';
import { jsonErrorResponse } from '@/server/http/guard';

import { extractClientIp } from '@/server/audit/logger';

const resolveIpBucket = new Map<string, { count: number; resetAt: number }>();

function checkResolveRateLimit(ip: string): boolean {
  const now = Date.now();
  const entry = resolveIpBucket.get(ip);
  if (!entry || now >= entry.resetAt) {
    resolveIpBucket.set(ip, { count: 1, resetAt: now + 60_000 });
    return true;
  }
  if (entry.count >= 12) return false;
  entry.count += 1;
  return true;
}

/**
 * Resolves the primary Super Admin login username to its Firebase auth email
 * ONLY on the Super Admin portal surface without leaking arbitrary accounts.
 */
export async function POST(req: Request) {
  const correlationId = req.headers.get('x-correlation-id') || crypto.randomUUID();
  const ip = extractClientIp(req);
  if (!checkResolveRateLimit(ip)) {
    return NextResponse.json(
      {
        error: {
          code: 'RATE_LIMITED',
          message: 'Too many identifier lookup attempts. Wait a minute and retry.',
          correlationId,
        },
      },
      { status: 429 }
    );
  }
  try {
    const input = IdentifierLookupSchema.parse(await req.json());
    const identifier = input.identifier.trim();

    if (identifier.includes('@')) {
      return NextResponse.json({ email: identifier.toLowerCase(), isUsername: false });
    }

    const surface = resolvePortalSurfaceFromRequest(req, input.surface ?? null);
    if (surface !== 'superadmin' && surface !== 'local') {
      return NextResponse.json(
        {
          error: {
            code: 'USERNAME_NOT_SUPPORTED_ON_SURFACE',
            message: 'Username sign-in is reserved exclusively for the Super Admin portal.',
            correlationId,
          },
        },
        { status: 403 }
      );
    }

    const repo = getAdminRepository();
    const match = await repo.lookupPrimarySuperAdminByUsername(identifier);
    if (!match) {
      return NextResponse.json(
        {
          error: {
            code: 'INVALID_CREDENTIALS',
            message: 'Invalid Super Admin username or credentials.',
            correlationId,
          },
        },
        { status: 401 }
      );
    }

    return NextResponse.json({ email: match.email, isUsername: true });
  } catch (error) {
    return jsonErrorResponse(error, correlationId);
  }
}

