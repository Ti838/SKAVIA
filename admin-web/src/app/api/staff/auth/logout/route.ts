import { NextResponse } from 'next/server';
import { STAFF_SESSION_COOKIE } from '@/server/auth/staff-session';

export async function POST() {
  const res = NextResponse.json({ loggedOut: true });
  res.cookies.set(STAFF_SESSION_COOKIE, '', {
    httpOnly: true,
    sameSite: 'lax',
    secure: process.env.NODE_ENV === 'production',
    path: '/',
    maxAge: 0,
  });
  return res;
}
