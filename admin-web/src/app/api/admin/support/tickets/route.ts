import { NextResponse } from 'next/server';
import { resolveAuthorizedBranchFilter } from '@/server/auth/rbac';
import { withAdminRoute } from '@/server/http/guard';

export async function GET(req: Request) {
  return withAdminRoute(req, { permission: 'complaint.view' }, async ({ session, repo }) => {
    const url = new URL(req.url);
    const branchFilter = resolveAuthorizedBranchFilter(
      session,
      url.searchParams.get('branchId')
    );

    const tickets = await repo.listSupportTickets({
      branchFilter,
      status: url.searchParams.get('status') || undefined,
      priority: url.searchParams.get('priority') || undefined,
      requesterRole: url.searchParams.get('requesterRole') || undefined,
      search: url.searchParams.get('search') || undefined,
      archivedOnly: url.searchParams.get('archived') === 'true',
    });

    return NextResponse.json({ tickets });
  });
}
