import type { Metadata } from 'next';
import localFont from 'next/font/local';
import { SakugaProvider } from '@/components/sakuga';
import { LanguageProvider } from '@/lib/l10n/LanguageContext';
import './globals.css';

// Self-hosted variable fonts keep builds deterministic offline and across CI runners.
const plusJakartaSans = localFont({
  src: '../../node_modules/@fontsource-variable/plus-jakarta-sans/files/plus-jakarta-sans-latin-wght-normal.woff2',
  weight: '500 800',
  variable: '--font-jakarta',
  display: 'swap',
});

const inter = localFont({
  src: '../../node_modules/@fontsource-variable/inter/files/inter-latin-wght-normal.woff2',
  weight: '400 700',
  variable: '--font-inter',
  display: 'swap',
});

const notoSansBengali = localFont({
  src: '../../node_modules/@fontsource-variable/noto-sans-bengali/files/noto-sans-bengali-bengali-wght-normal.woff2',
  weight: '400 700',
  variable: '--font-bengali',
  display: 'swap',
});

export const metadata: Metadata = {
  metadataBase: new URL('https://skavia-bd.vercel.app'),
  title: {
    default: 'SKAVIA Bangladesh | Services, Company Info & App Download',
    template: '%s | SKAVIA BD',
  },
  description:
    'Discover SKAVIA, its public service areas, and company information, then download the official mobile app for user services.',
  keywords: [
    'SKAVIA',
    'SKAVIA BD',
    'SKAVIA Bangladesh',
    'official SKAVIA Android app',
    'SKAVIA APK download',
    'Android app Bangladesh',
    'skilled workforce bangladesh',
    'on-demand services bd',
    'skilled service professionals',
  ],
  authors: [{ name: 'SKAVIA' }],
  creator: 'SKAVIA',
  publisher: 'SKAVIA BD',
  alternates: {
    canonical: 'https://skavia-bd.vercel.app',
  },
  robots: {
    index: true,
    follow: true,
    googleBot: {
      index: true,
      follow: true,
      'max-video-preview': -1,
      'max-image-preview': 'large',
      'max-snippet': -1,
    },
  },
  openGraph: {
    title: 'SKAVIA Bangladesh | Services, Company Info & App Download',
    description: 'Discover SKAVIA and its public service areas, and download the official mobile app.',
    url: 'https://skavia-bd.vercel.app',
    siteName: 'SKAVIA BD',
    images: [
      {
        url: '/images/skavia-logo.png',
        width: 512,
        height: 512,
        alt: 'SKAVIA BD Official Logo',
      },
    ],
    locale: 'en_US',
    type: 'website',
  },
  twitter: {
    card: 'summary',
    title: 'SKAVIA Bangladesh | Services, Company Info & App Download',
    description: 'Discover SKAVIA and its public service areas, and download the official mobile app.',
    images: ['/images/skavia-logo.png'],
  },
  icons: {
    icon: [
      { url: '/favicon.ico', sizes: 'any' },
      { url: '/favicon.png', type: 'image/png' },
    ],
    shortcut: '/favicon.png',
    apple: '/apple-touch-icon.png',
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <script
          dangerouslySetInnerHTML={{
            __html: `
              (function() {
                try {
                  var saved = localStorage.getItem('skavia-theme');
                  var prefersDark = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
                  var isDark = saved === 'dark' || ((!saved || saved === 'system') && prefersDark);
                  if (isDark) {
                    document.documentElement.classList.add('dark');
                    document.documentElement.setAttribute('data-theme', 'dark');
                  } else {
                    document.documentElement.classList.remove('dark');
                    document.documentElement.setAttribute('data-theme', 'light');
                  }
                } catch (e) {}
              })();
            `,
          }}
        />
        <script
          type="application/ld+json"
          dangerouslySetInnerHTML={{
            __html: JSON.stringify({
              '@context': 'https://schema.org',
              '@type': 'WebSite',
              name: 'SKAVIA BD',
              alternateName: ['SKAVIA', 'skavia-bd', 'SKAVIA Bangladesh', 'skavia-bd.vercel.app'],
              url: 'https://skavia-bd.vercel.app',
              description:
                'Discover SKAVIA, explore public service information, and download the official mobile application.',
              publisher: {
                '@type': 'Organization',
                name: 'SKAVIA BD',
                url: 'https://skavia-bd.vercel.app',
                logo: 'https://skavia-bd.vercel.app/images/skavia-logo.png',
              },
            }),
          }}
        />
      </head>
      <body
        suppressHydrationWarning
        className={`${plusJakartaSans.variable} ${inter.variable} ${notoSansBengali.variable} min-h-screen antialiased`}
      >
        <LanguageProvider>
          <SakugaProvider>{children}</SakugaProvider>
        </LanguageProvider>
      </body>
    </html>
  );
}
