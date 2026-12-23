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
    headlineTop: 'SKAVIA Agriculture —',
    headlineAccent: 'Irrigation, Pumps & Agri-Tech.',
    summary:
      'Specialized agricultural engineering including drip irrigation design, solar & submersible pump installation, greenhouse climate controls, and soil sensor deployment.',
    protocolTag: 'AGRI-ENGINEERING PROTOCOLS',
    protocolTitle: 'Field-Tested Agricultural Reliability',
    protocolDescription:
      'Every irrigation and pump specialist assignment includes transparent scope quoting, arrival OTP verification, and milestone-backed escrow settlement.',
    accentHex: '#10B981',
    safeguards: [
      { title: 'Pump & Borehole Calibration', description: 'Verified pressure, flow-rate, and electrical load testing before job sign-off.' },
      { title: 'Structured Quote Negotiation', description: 'Agree on equipment, pipework, and labor rates inside booking chat before escrow.' },
      { title: 'Physical Arrival OTP', description: '4-digit cryptographic handshake confirms on-site field arrival before work begins.' },
    ],
  },
  logi: {
    code: 'LOGI',
    slug: 'logi',
    name: 'SKAVIA Logistics',
    headlineTop: 'SKAVIA Logistics —',
    headlineAccent: 'Equipment Transport & Dispatch.',
    summary:
      'Dedicated trade logistics, heavy equipment shifting, generator & HVAC unit rigging, and scheduled B2B material dispatch across Dhaka and regional hubs.',
    protocolTag: 'CHAIN-OF-CUSTODY LOGISTICS',
    protocolTitle: 'Accountable Dispatch & Handover',
    protocolDescription:
      'Track transport assignments from pickup to site delivery with verified specialist profiles, agreed pricing, and documented handover records.',
    accentHex: '#F59E0B',
    safeguards: [
      { title: 'Verified Fleet & Rigging', description: 'Trained handling specialists for sensitive commercial and industrial equipment.' },
      { title: 'Milestone Escrow', description: 'Funds are held safely in escrow and released only after confirmed delivery.' },
      { title: 'Transparent Pricing', description: 'Zero hidden client surcharges; 85% goes directly to the specialist pool.' },
    ],
  },
  digi: {
    code: 'DIGI',
    slug: 'digi',
    name: 'SKAVIA Digital',
    headlineTop: 'SKAVIA Digital —',
    headlineAccent: 'Networking, CCTV & Smart Systems.',
    summary:
      'Structured Cat6/fiber cabling, PoE IP surveillance, access control biometrics, POS networking, and office IT rack commissioning.',
    protocolTag: 'DIGITAL INFRASTRUCTURE',
    protocolTitle: 'Clean Cabling & Uptime Standards',
    protocolDescription:
      'From residential smart locks to multi-floor enterprise LAN racks, review specialist credentials and test every port before completion.',
    accentHex: '#6366F1',
    safeguards: [
      { title: 'Tested Port & Signal Handover', description: 'Verify camera feeds, NVR storage, and network continuity prior to OTP release.' },
      { title: 'Privacy & Access Security', description: 'Credential handover protocols ensure only the client retains admin control.' },
      { title: 'Audit-Ready Invoices', description: 'Download itemized PDF receipts and verification QR codes for every booking.' },
    ],
  },
  biz: {
    code: 'BIZ',
    slug: 'biz',
    name: 'SKAVIA Business',
    headlineTop: 'SKAVIA Business —',
    headlineAccent: 'Turnkey Commercial & SLA Teams.',
    summary:
      'Multi-specialist commercial fit-outs, preventive facility maintenance SLAs, office electrical & HVAC contracts, and team-leader coordinated projects.',
    protocolTag: 'ENTERPRISE & COMMERCIAL SLAS',
    protocolTitle: 'Multi-Disciplinary Team Execution',
    protocolDescription:
      'Coordinate verified teams with milestone-based budgets, dedicated Team Leaders, and centralized company financial reporting.',
    accentHex: '#0EA5E9',
    safeguards: [
      { title: 'Team Leader Coordination', description: 'Assign tasks across multi-trade specialists with real-time milestone tracking.' },
      { title: '85/15 Transparent Split', description: '0% client surcharge with full ledger visibility and downloadable VAT/receipt PDFs.' },
      { title: 'Dispute & Quality Governance', description: 'Branch Manager and Finance Maker-Checker oversight protect commercial contracts.' },
    ],
  },
  cons: {
    code: 'CONS',
    slug: 'cons',
    name: 'SKAVIA Construction',
    headlineTop: 'SKAVIA Construction —',
    headlineAccent: 'Civil Renovation & Fit-Outs.',
    summary:
      'Masonry, waterproofing, gypsum partitions, false ceilings, structural tiling, and turnkey interior civil contracting with milestone accountability.',
    protocolTag: 'CIVIL & STRUCTURAL STANDARDS',
    protocolTitle: 'Milestone-Governed Site Execution',
    protocolDescription:
      'Break larger renovation scopes into clear milestones with structured quotes, material transparency, and verified completion checks.',
    accentHex: '#EF4444',
    safeguards: [
      { title: 'Milestone Breakdown', description: 'Approve each phase of civil work independently before releasing stage funds.' },
      { title: 'Material & Scope Clarity', description: 'Document labor vs. material terms directly in the immutable booking quote log.' },
      { title: 'Safety & Site Discipline', description: 'Verified specialists operating under SKAVIA Community & Safety Guidelines.' },
    ],
  },
  evnt: {
    code: 'EVNT',
    slug: 'evnt',
    name: 'SKAVIA Events',
    headlineTop: 'SKAVIA Events —',
    headlineAccent: 'Staging, Lighting & Power Setup.',
    summary:
      'Temporary high-voltage power distribution, stage trussing, architectural & event lighting, AV cabling, and rapid teardown crews.',
    protocolTag: 'EVENT INFRASTRUCTURE',
    protocolTitle: 'On-Time Setup & Load Safety',
    protocolDescription:
      'Time-critical event rigging and power balancing backed by arrival OTP timestamps and coordinated specialist teams.',
    accentHex: '#EC4899',
    safeguards: [
      { title: 'Time-Bound Arrival OTP', description: 'Cryptographic arrival verification ensures crews are on-site ahead of schedule.' },
      { title: 'Electrical Load Safety', description: 'Balanced 3-phase and backup generator distribution by qualified technicians.' },
      { title: 'Team Roster Dispatch', description: 'Book coordinated AV, lighting, and rigging crews in one unified workflow.' },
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
