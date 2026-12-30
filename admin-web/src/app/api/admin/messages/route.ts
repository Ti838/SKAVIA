import { NextResponse } from 'next/server';
import { assertCompanyDeskRole } from '@/server/auth/company-desk';
import { withAdminRoute } from '@/server/http/guard';

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'complaint.view' }, async ({ session, repo }) => {
    assertCompanyDeskRole(session);
    return NextResponse.json({ conversations: await repo.listDeskConversations() });
  });
}
