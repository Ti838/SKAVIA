import { NextResponse, type NextRequest } from 'next/server';

const ADMIN_ROUTES_PREFIXES = [
  '/login',
  '/super-admin-login',
  '/company-admin-login',
  '/branch-manager-login',
  '/dashboard',
  '/admins',
  '/bookings',
  '/customers',
  '/disputes',
  '/finance',
  '/legal-policies',
  '/notifications',
  '/releases',
  '/reports',
  '/security',
  '/settings',
  '/teams',
  '/verifications',
  '/workers',
  '/activate',
  '/access-denied',
  '/super-admin',
  '/company-admin',
  '/branch-manager',
  '/system-admin',
  '/hr',
  '/staff',
  '/support',
  '/messages',
];

// Admin routes that match exactly or with admin sub-paths, without colliding with public branch pages
function isAdminPath(pathname: string): boolean {
  if (ADMIN_ROUTES_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(`${prefix}/`))) {
    return true;
  }
  // Admin /branches list and /services catalog management
  if (pathname === '/branches' || pathname === '/services') {
    return true;
  }
  return false;
}

function extractHost(req: NextRequest): string {
  const raw = req.headers.get('x-forwarded-host') || req.headers.get('host') || '';
  return (raw.split(',')[0] ?? '').trim().toLowerCase().replace(/:\d+$/, '');
}

export function middleware(req: NextRequest) {
  const { pathname } = req.nextUrl;

  if (
    pathname.startsWith('/_next') ||
    pathname.startsWith('/images') ||
    pathname === '/favicon.png' ||
    pathname === '/favicon.ico' ||
    pathname === '/apple-touch-icon.png' ||
    pathname === '/icon.png' ||
    pathname === '/robots.txt' ||
    pathname === '/sitemap.xml'
  ) {
    return NextResponse.next();
  }

  if (
    pathname === '/portal-login' ||
    pathname === '/customer' ||
    pathname === '/customer-portal' ||
    pathname === '/worker' ||
    pathname === '/worker-console' ||
    pathname === '/business-portal' ||
    pathname === '/team-leader'
  ) {
    return NextResponse.redirect(new URL('/download', req.url));
  }

  const host = extractHost(req);
  const publicHost = (
    process.env.NEXT_PUBLIC_PUBLIC_HOST ||
    process.env.ADMIN_PORTAL_PUBLIC_HOST ||
    ''
  ).toLowerCase();
  const superadminHost = (
    process.env.NEXT_PUBLIC_SUPERADMIN_HOST ||
    process.env.ADMIN_PORTAL_SUPERADMIN_HOST ||
    ''
  ).toLowerCase();
  const adminHost = (
    process.env.NEXT_PUBLIC_ADMIN_HOST ||
    process.env.ADMIN_PORTAL_INTERNAL_HOST ||
    ''
  ).toLowerCase();

  const isPublicHost =
    (Boolean(publicHost) && host === publicHost) || host.startsWith('www.');
  const isSuperAdminHost =
    (Boolean(superadminHost) && host === superadminHost) ||
    host.startsWith('superadmin.');
  const isAdminHost =
    (Boolean(adminHost) && host === adminHost) || host.startsWith('admin.');

  // Strict Public Website Domain: forbid all internal admin routes & APIs
  if (isPublicHost) {
    if (pathname.startsWith('/api/admin')) {
      return NextResponse.json(
        {
          error: {
            code: 'SURFACE_FORBIDDEN',
            message: 'Administrative APIs are disabled on the public website domain.',
          },
        },
        { status: 403 }
      );
    }

    if (isAdminPath(pathname)) {
      return new NextResponse('Not Found', { status: 404 });
    }

    return NextResponse.next();
  }

  // Dedicated Super Admin Hostname
  if (isSuperAdminHost) {
    if (pathname === '/') {
      const hasCookie = Boolean(req.cookies.get('skavia_admin_session')?.value);
      const target = hasCookie ? '/dashboard' : '/super-admin-login';
      return NextResponse.redirect(new URL(target, req.url));
    }
    const res = NextResponse.next();
    res.headers.set('x-skavia-surface', 'superadmin');
    return res;
  }

  // Dedicated Internal Admin Hostname (Company Admin / Branch Manager + Activation)
  if (isAdminHost) {
    if (pathname === '/') {
      const hasCookie = Boolean(req.cookies.get('skavia_admin_session')?.value);
      const target = hasCookie ? '/dashboard' : '/company-admin-login';
      return NextResponse.redirect(new URL(target, req.url));
    }
    if (
      pathname.startsWith('/security') ||
      pathname.startsWith('/releases') ||
      pathname.startsWith('/super-admin') ||
      pathname.startsWith('/system-admin') ||
      pathname.startsWith('/api/admin/security') ||
      pathname.startsWith('/api/admin/releases')
    ) {
      if (pathname.startsWith('/api/admin')) {
        return NextResponse.json(
          {
            error: {
              code: 'SUPERADMIN_SURFACE_REQUIRED',
              message: 'This administrative endpoint is restricted to the Super Admin portal.',
            },
          },
          { status: 403 }
        );
      }
      return NextResponse.redirect(new URL('/access-denied?reason=superadmin-only', req.url));
    }
    const res = NextResponse.next();
    res.headers.set('x-skavia-surface', 'admin');
    return res;
  }

  return NextResponse.next();
}

export const config = {
  matcher: ['/((?!_next/static|_next/image|favicon.ico).*)'],
};
