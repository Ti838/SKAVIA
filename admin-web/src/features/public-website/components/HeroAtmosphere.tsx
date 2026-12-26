import { BranchArt } from './brand/BranchArt';

interface HeroAtmosphereProps {
  /** Branch code whose illustration stands in front of the ribbon. */
  art?: string;
  dark: boolean;
  variant?: 'hero' | 'subpage' | 'enterprise' | 'technical';
  className?: string;
}

/** Royal page-header surface with the logo's ribbon. Text on it is white. */
export function HeroAtmosphere({ className = '', art }: HeroAtmosphereProps) {
  return (
    <div className={`pointer-events-none absolute inset-0 overflow-hidden bg-[#0134AB] ${className}`} aria-hidden="true">
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        src="/images/brand-ribbon.webp"
        alt=""
        className="absolute -right-40 -top-16 w-[30rem] max-w-none opacity-40 sm:-right-24 sm:-top-28 sm:w-[36rem] sm:opacity-60 lg:right-0 lg:opacity-100 xl:right-[6%]"
      />
      <div className="absolute inset-0 bg-[linear-gradient(90deg,#0134AB_30%,rgba(1,52,171,0.75)_55%,rgba(1,52,171,0)_80%)]" />
      {art && <BranchArt code={art} className="absolute -bottom-3 right-[4%] hidden h-[19rem] drop-shadow-[0_18px_24px_rgba(4,19,63,0.45)] lg:block xl:right-[10%]" />}
    </div>
  );
}
