import Image from 'next/image';

export function PlatformFooter() {
  return (
    <footer className="relative z-10 w-full border-t border-[var(--border-subtle)] px-4 py-4 text-[var(--text-muted)] sm:px-6">
      <div className="mx-auto flex w-full max-w-7xl flex-col items-center justify-between gap-3 text-center sm:flex-row sm:text-left">
        <p className="text-xs">
          © {new Date().getFullYear()} SKAVIA · Accountable Workforce Platform
        </p>
        <a
          href="https://bita-studio.vercel.app/"
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-2 rounded-lg transition-opacity hover:opacity-80"
          aria-label="A product of BITA STUDIO"
        >
          <Image
            src="/images/bita-studio-logo.png"
            alt=""
            width={28}
            height={28}
            className="h-7 w-7 object-contain"
          />
          <span className="flex flex-col text-left leading-tight">
            <span className="text-[9px] font-mono tracking-wider">A PRODUCT OF</span>
            <span className="text-xs font-bold text-[var(--text-secondary)]">BITA STUDIO</span>
          </span>
        </a>
      </div>
    </footer>
  );
}
