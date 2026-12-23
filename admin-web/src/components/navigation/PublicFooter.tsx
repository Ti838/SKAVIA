import Image from 'next/image';
import Link from 'next/link';
import { Smartphone } from 'lucide-react';
import { SkaviaBrandMark } from '@/components/brand/SkaviaBrandMark';

const linkClass = 'text-sm text-[var(--text-secondary)] transition-colors hover:text-[var(--text-primary)]';

export function PublicFooter() {
  return (
    <footer
      className="border-t px-4 py-14 transition-colors sm:px-6 lg:px-8"
      style={{
        backgroundColor: 'var(--bg-surface)',
        color: 'var(--text-secondary)',
        borderColor: 'var(--border-subtle)',
      }}
    >
      <div className="mx-auto max-w-7xl space-y-10">
        <div className="grid grid-cols-1 gap-10 md:grid-cols-2 lg:grid-cols-4">
          <div className="space-y-4 lg:col-span-2">
            <Link href="/" className="inline-flex items-center gap-2.5">
              <SkaviaBrandMark variant="emblem" size={34} />
              <span className="flex flex-col">
                <span className="font-heading text-base font-extrabold tracking-tight text-[var(--text-primary)]">SKAVIA</span>
                <span className="text-[10px] font-mono tracking-wider text-[var(--text-muted)]">WORKFORCE &amp; SERVICES</span>
              </span>
            </Link>
            <p className="max-w-md text-sm leading-relaxed text-[var(--text-secondary)]">
              Discover SKAVIA&apos;s public service areas and download the app to access the features available to your account.
            </p>
            <a
              href="https://bita-studio.vercel.app/"
              target="_blank"
              rel="noopener noreferrer"
              className="group inline-flex items-center gap-3 rounded-2xl border p-2.5 transition-colors hover:border-[var(--brand-primary)]/50"
              style={{ backgroundColor: 'var(--bg-surface-subtle)', borderColor: 'var(--border-subtle)' }}
            >
              <Image src="/images/bita-studio-logo.png" alt="BITA STUDIO" width={36} height={36} className="h-8 w-auto object-contain" />
              <span className="flex flex-col">
                <span className="text-[10px] font-mono tracking-wider text-[var(--text-muted)]">A PRODUCT OF BITA STUDIO</span>
                <span className="text-xs font-bold text-[var(--text-primary)]">Building Ideas. Engineering the Future.</span>
              </span>
            </a>
          </div>

          <div className="space-y-3">
            <h2 className="text-xs font-mono font-semibold uppercase tracking-wider text-[var(--text-primary)]">Explore</h2>
            <ul className="space-y-2.5">
              <li><Link href="/our-branches" className={linkClass}>Branches</Link></li>
              <li><Link href="/services-catalog" className={linkClass}>Published Services</Link></li>
              <li><Link href="/how-it-works" className={linkClass}>How service requests work</Link></li>
              <li><Link href="/pricing" className={linkClass}>Pricing &amp; Fees</Link></li>
              <li><Link href="/experience" className={linkClass}>Trust &amp; Safety</Link></li>
              <li><Link href="/about" className={linkClass}>About SKAVIA</Link></li>
              <li><Link href="/download" className="inline-flex items-center gap-1.5 text-sm font-semibold text-[var(--brand-primary)] hover:underline"><Smartphone className="h-4 w-4" />Download Mobile App</Link></li>
            </ul>
          </div>

          <div className="space-y-3">
            <h2 className="text-xs font-mono font-semibold uppercase tracking-wider text-[var(--text-primary)]">Help &amp; policies</h2>
            <ul className="space-y-2.5">
              <li><Link href="/contact" className={linkClass}>Contact</Link></li>
              <li><Link href="/faq" className={linkClass}>FAQ</Link></li>
              <li><Link href="/careers" className={linkClass}>Careers</Link></li>
              <li><Link href="/privacy" className={linkClass}>Privacy Policy</Link></li>
              <li><Link href="/terms" className={linkClass}>Terms &amp; Conditions</Link></li>
              <li><Link href="/refund-policy" className={linkClass}>Refund &amp; Cancellation</Link></li>
              <li><Link href="/community-guidelines" className={linkClass}>Community Guidelines</Link></li>
            </ul>
          </div>
        </div>

        <div className="flex flex-col items-center justify-between gap-3 border-t pt-6 text-xs text-[var(--text-muted)] sm:flex-row" style={{ borderColor: 'var(--border-subtle)' }}>
          <p>Â© {new Date().getFullYear()} SKAVIA</p>
          <a href="https://bita-studio.vercel.app/" target="_blank" rel="noopener noreferrer" className="hover:text-[var(--brand-primary)]">Engineered by BITA STUDIO</a>
        </div>
      </div>
    </footer>
  );
}
