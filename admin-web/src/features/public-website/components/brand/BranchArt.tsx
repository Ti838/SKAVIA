import type { ReactNode } from 'react';

/**
 * One flat illustration per branch, drawn in the logo's colours. Light comes
 * from the top left. White, ink and the four ribbon colours only.
 */
const W = '#FFFFFF';
const INK = '#04133F';
const ROYAL = '#0134AB';
const BLUE = '#0176DA';
const SEA = '#05A7C9';
const MINT = '#15E7CA';

const ART: Record<string, ReactNode> = {
  // A basin with running water
  HOME: (
    <>
      <path d="M150 34h34a16 16 0 0 1 16 16v26h-18V54a4 4 0 0 0-4-4h-28z" fill={W} />
      <rect x="128" y="26" width="24" height="34" rx="6" fill={W} />
      <rect x="104" y="36" width="26" height="14" rx="7" fill={MINT} />
      <path d="M186 80c8 12 10 17 10 22a10 10 0 0 1-20 0c0-5 2-10 10-22z" fill={MINT} />
      <path d="M96 118h150v10a42 42 0 0 1-42 42h-66a42 42 0 0 1-42-42z" fill={W} />
      <path d="M170 118h76v10a42 42 0 0 1-42 42h-34z" fill="#D5E6FA" />
      <rect x="86" y="108" width="170" height="14" rx="7" fill={W} />
    </>
  ),
  // A split AC blowing air
  TECH: (
    <>
      <rect x="70" y="30" width="190" height="72" rx="14" fill={W} />
      <path d="M170 30h76a14 14 0 0 1 14 14v44a14 14 0 0 1-14 14h-76z" fill="#D5E6FA" />
      <rect x="84" y="80" width="162" height="10" rx="5" fill={ROYAL} />
      <circle cx="238" cy="52" r="6" fill={MINT} />
      {[0, 1, 2].map((i) => (
        <path
          key={i}
          d={`M${112 + i * 50} 114c0 14 16 14 16 28s-16 14-16 28`}
          fill="none"
          stroke={i === 1 ? W : MINT}
          strokeWidth="9"
          strokeLinecap="round"
        />
      ))}
    </>
  ),
  // Brick wall and trowel
  CONS: (
    <>
      {[0, 1, 2].map((r) =>
        [0, 1, 2, 3].map((c) => (
          <rect
            key={`${r}${c}`}
            x={74 + c * 48 - (r % 2) * 22}
            y={92 + r * 26}
            width="44"
            height="22"
            rx="4"
            fill={(r + c) % 3 === 0 ? MINT : (r + c) % 3 === 1 ? W : '#D5E6FA'}
          />
        ))
      )}
      <path d="M120 78l74-34 18 34z" fill={W} />
      <path d="M160 78l34-34 18 34z" fill="#D5E6FA" />
      <path d="M196 48l22-14" stroke={INK} strokeWidth="8" strokeLinecap="round" />
      <path d="M218 34l26-8" stroke={MINT} strokeWidth="14" strokeLinecap="round" />
    </>
  ),
  // Delivery truck
  LOGI: (
    <>
      <rect x="60" y="52" width="120" height="86" rx="10" fill={W} />
      <path d="M120 52h50a10 10 0 0 1 10 10v66a10 10 0 0 1-10 10h-50z" fill="#D5E6FA" />
      <path d="M186 78h40a12 12 0 0 1 10 5l18 26v29h-68z" fill={MINT} />
      <path d="M198 90h25l12 18h-37z" fill={ROYAL} />
      <circle cx="100" cy="142" r="20" fill={INK} />
      <circle cx="100" cy="142" r="8" fill={W} />
      <circle cx="218" cy="142" r="20" fill={INK} />
      <circle cx="218" cy="142" r="8" fill={W} />
      <path d="M36 74h16M28 96h24M36 118h16" stroke={W} strokeWidth="7" strokeLinecap="round" />
    </>
  ),
  // Till screen joined to a network
  DIGI: (
    <>
      <rect x="82" y="30" width="156" height="100" rx="12" fill={W} />
      <rect x="94" y="42" width="132" height="76" rx="6" fill={ROYAL} />
      <path d="M140 130h40l8 28h-56z" fill="#D5E6FA" />
      <rect x="116" y="154" width="88" height="12" rx="6" fill={W} />
      <path d="M116 98l30-28 28 18 32-30" fill="none" stroke={MINT} strokeWidth="7" strokeLinecap="round" strokeLinejoin="round" />
      <circle cx="146" cy="70" r="7" fill={W} />
      <circle cx="174" cy="88" r="7" fill={W} />
    </>
  ),
  // Shop front
  BIZ: (
    <>
      <rect x="82" y="72" width="156" height="98" rx="6" fill={W} />
      <rect x="98" y="100" width="62" height="70" fill={ROYAL} />
      <rect x="174" y="100" width="50" height="38" rx="4" fill={SEA} />
      <path d="M174 138l50-38v34a4 4 0 0 1-4 4z" fill="#D5E6FA" />
      <circle cx="150" cy="138" r="4" fill={MINT} />
      {[0, 1, 2, 3, 4, 5].map((i) => (
        <path key={i} d={`M${74 + i * 29} 38h29v36a14.5 14.5 0 0 1-29 0z`} fill={i % 2 ? W : MINT} />
      ))}
      <rect x="74" y="30" width="174" height="12" rx="4" fill={INK} />
    </>
  ),
  // Water pump and seedlings
  AGRI: (
    <>
      <rect x="86" y="68" width="74" height="70" rx="12" fill={W} />
      <path d="M122 68h26a12 12 0 0 1 12 12v46a12 12 0 0 1-12 12h-26z" fill="#D5E6FA" />
      <path d="M160 88h36a14 14 0 0 1 14 14v10" fill="none" stroke={W} strokeWidth="16" />
      <path d="M210 122c9 14 11 19 11 25a11 11 0 0 1-22 0c0-6 2-11 11-25z" fill={INK} />
      <circle cx="112" cy="102" r="15" fill={ROYAL} />
      <path d="M112 102l7-8" stroke={MINT} strokeWidth="4" strokeLinecap="round" />
      <path d="M58 170h206" stroke={INK} strokeWidth="10" strokeLinecap="round" />
      {[244, 72].map((x) => (
        <path key={x} d={`M${x} 166v-26c-14 0-18-9-18-18 13 0 18 8 18 18 0-10 5-18 18-18 0 9-4 18-18 18`} fill={W} stroke={W} strokeWidth="3" />
      ))}
    </>
  ),
  // Stage lights
  EVNT: (
    <>
      <path d="M100 58l-44 106h70z" fill={W} opacity=".55" />
      <path d="M160 58l-36 106h72z" fill={W} opacity=".85" />
      <path d="M220 58l-26 106h70z" fill={W} opacity=".55" />
      <rect x="62" y="24" width="196" height="10" rx="5" fill={INK} />
      {[100, 160, 220].map((x) => (
        <g key={x}>
          <rect x={x - 3} y="30" width="6" height="12" fill={INK} />
          <path d={`M${x - 13} 40h26l7 20h-40z`} fill={ROYAL} />
          <rect x={x - 20} y="57" width="40" height="7" rx="3.5" fill={BLUE} />
        </g>
      ))}
      <rect x="50" y="160" width="220" height="14" rx="4" fill={INK} />
    </>
  ),
};

export function BranchArt({ code, className = '' }: { code: string; className?: string }) {
  return (
    <svg viewBox="0 0 320 190" className={className} aria-hidden="true">
      {ART[code] ?? ART.HOME}
    </svg>
  );
}

/** Tile colours move along the ribbon, from royal to mint. */
export const BRANCH_FILL: Record<string, { bg: string; ink: string }> = {
  HOME: { bg: '#0134AB', ink: '#FFFFFF' },
  TECH: { bg: '#0150C8', ink: '#FFFFFF' },
  CONS: { bg: '#0163D0', ink: '#FFFFFF' },
  LOGI: { bg: '#0070C4', ink: '#FFFFFF' },
  DIGI: { bg: '#0079B8', ink: '#FFFFFF' },
  BIZ: { bg: '#05A7C9', ink: '#04133F' },
  AGRI: { bg: '#0CC1C6', ink: '#04133F' },
  EVNT: { bg: '#15D9C6', ink: '#04133F' },
};
