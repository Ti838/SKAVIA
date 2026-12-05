import type { MetadataRoute } from 'next';

export default function robots(): MetadataRoute.Robots {
  const baseUrl = process.env.NEXT_PUBLIC_PUBLIC_HOST
    ? `https://${process.env.NEXT_PUBLIC_PUBLIC_HOST}`
    : 'https://skavia-bd.vercel.app';

  return {
    rules: {
      userAgent: '*',
      allow: '/',
      disallow: [
        '/api/admin/',
        '/dashboard/',
        '/admins/',
        '/finance/',
        '/security/',
        '/settings/',
        '/bookings/',
        '/verifications/',
        '/teams/',
        '/disputes/',
        '/notifications/',
        '/reports/',
        '/releases/',
        '/super-admin/',
        '/company-admin/',
        '/branch-manager/',
        '/system-admin/',
        '/hr/',
        '/staff/',
        '/support/',
      ],
    },
    sitemap: `${baseUrl}/sitemap.xml`,
  };
}
