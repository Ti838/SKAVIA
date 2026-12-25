export interface BranchLandingMeta {
  code: 'HOME' | 'TECH' | 'AGRI' | 'LOGI' | 'DIGI' | 'BIZ' | 'CONS' | 'EVNT';
  slug: string;
  name: string;
  headlineTop: string;
  headlineAccent: string;
  summary: string;
  protocolTag: string;
  protocolTitle: string;
  protocolDescription: string;
  accentHex: string;
  safeguards: Array<{ title: string; description: string }>;
}

export const BRANCH_LANDING_MAP: Record<string, BranchLandingMeta> = {
  agri: {
    code: 'AGRI',
    slug: 'agri',
    name: 'SKAVIA Agriculture',
    headlineTop: 'Farm work,',
    headlineAccent: 'from pumps to irrigation.',
    summary: 'Pump installation, irrigation, greenhouse work and machinery repair.',
    protocolTag: 'Good to know',
    protocolTitle: 'Before the work starts',
    protocolDescription: 'Agree what will be done, the parts needed and the price.',
    accentHex: '#10B981',
    safeguards: [
      { title: 'Price agreed first', description: 'Accept the quote in chat before any work starts.' },
      { title: 'Tested before handover', description: 'Ask the specialist to run the pump or system with you.' },
      { title: 'You confirm the work', description: 'Share your completion code only after you have checked the finished job.' },
    ],
  },
  logi: {
    code: 'LOGI',
    slug: 'logi',
    name: 'SKAVIA Logistics',
    headlineTop: 'Moving and transport,',
    headlineAccent: 'for homes and sites.',
    summary: 'Equipment moving, generator and AC unit handling, and site deliveries.',
    protocolTag: 'Good to know',
    protocolTitle: 'Before the move',
    protocolDescription: 'Share photos, sizes and both addresses so the quote is right.',
    accentHex: '#F59E0B',
    safeguards: [
      { title: 'Price agreed first', description: 'Accept the quote in chat before any work starts.' },
      { title: 'Everything in one place', description: 'Your booking keeps the address, time and price together.' },
      { title: 'You confirm the work', description: 'Share your completion code only after you have checked the finished job.' },
    ],
  },
  digi: {
    code: 'DIGI',
    slug: 'digi',
    name: 'SKAVIA Digital',
    headlineTop: 'Networks, CCTV and POS,',
    headlineAccent: 'set up properly.',
    summary: 'Office cabling, Wi-Fi, cameras, access control and POS terminals.',
    protocolTag: 'Good to know',
    protocolTitle: 'Before you sign off',
    protocolDescription: 'Test each camera, network point and login with the specialist.',
    accentHex: '#6366F1',
    safeguards: [
      { title: 'Price agreed first', description: 'Accept the quote in chat before any work starts.' },
      { title: 'You keep the passwords', description: 'Get every admin login handed over to you when the job ends.' },
      { title: 'You confirm the work', description: 'Share your completion code only after you have checked the finished job.' },
    ],
  },
  biz: {
    code: 'BIZ',
    slug: 'biz',
    name: 'SKAVIA Business',
    headlineTop: 'Care for your shop',
    headlineAccent: 'or office.',
    summary: 'Regular maintenance, repairs and fit-outs for shops, offices and factories.',
    protocolTag: 'Good to know',
    protocolTitle: 'How bigger jobs work',
    protocolDescription: 'Split the work into milestones, and approve each one before it is paid.',
    accentHex: '#0EA5E9',
    safeguards: [
      { title: 'Price agreed first', description: 'Accept the quote in chat before any work starts.' },
      { title: 'One person in charge', description: 'A team leader coordinates the different trades.' },
      { title: 'You confirm the work', description: 'Share your completion code only after you have checked the finished job.' },
    ],
  },
  cons: {
    code: 'CONS',
    slug: 'cons',
    name: 'SKAVIA Construction',
    headlineTop: 'Renovation and fit-out,',
    headlineAccent: 'step by step.',
    summary: 'Masonry, waterproofing, partitions, ceilings, tiling and full interiors.',
    protocolTag: 'Good to know',
    protocolTitle: 'How a renovation works',
    protocolDescription: 'Break the work into clear stages with a price for each.',
    accentHex: '#EF4444',
    safeguards: [
      { title: 'Price agreed first', description: 'Accept the quote in chat before any work starts.' },
      { title: 'Labour and materials', description: 'Agree in writing who buys the materials.' },
      { title: 'You confirm the work', description: 'Share your completion code only after you have checked the finished job.' },
    ],
  },
  evnt: {
    code: 'EVNT',
    slug: 'evnt',
    name: 'SKAVIA Events',
    headlineTop: 'Stage, sound and lighting',
    headlineAccent: 'for your event.',
    summary: 'Stage setup, lighting, AV and temporary power, with a crew to take it down.',
    protocolTag: 'Good to know',
    protocolTitle: 'Before the event',
    protocolDescription: 'Rigging, power and AV crews for your event, planned with you in advance.',
    accentHex: '#EC4899',
    safeguards: [
      { title: 'Price agreed first', description: 'Accept the quote in chat before any work starts.' },
      { title: 'One crew', description: 'Book the stage, sound and lighting people together.' },
      { title: 'You confirm the work', description: 'Share your completion code only after you have checked the finished job.' },
    ],
  },
};

export function getBranchSlugForCode(code: string): string {
  const upper = code.trim().toUpperCase();
  if (upper === 'HOME') return 'home';
  if (upper === 'TECH') return 'technical';
  if (upper === 'CORP' || upper === 'BIZ') return 'biz';
  return upper.toLowerCase();
}
