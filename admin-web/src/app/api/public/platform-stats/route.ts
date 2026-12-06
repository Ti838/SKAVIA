import { NextResponse } from 'next/server';
import { getPublicLiveSnapshot } from '@/server/public/public-live-snapshot';

export const dynamic = 'force-dynamic';

export async function GET() {
  const snapshot = await getPublicLiveSnapshot();
  return NextResponse.json(snapshot, {
    headers: {
      'Cache-Control': 's-maxage=60, stale-while-revalidate=300',
    },
  });
}
