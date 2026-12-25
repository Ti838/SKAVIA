interface HeroAtmosphereProps {
  dark: boolean;
  variant?: 'hero' | 'subpage' | 'enterprise' | 'technical';
  className?: string;
}

/** Brand-blue page-header surface shared by every public page. Text on it is white. */
export function HeroAtmosphere({ className = '' }: HeroAtmosphereProps) {
  return (
    <div className={`absolute inset-0 pointer-events-none bg-[#003399] ${className}`} aria-hidden="true" />
  );
}
