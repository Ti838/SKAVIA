#!/usr/bin/env node
/**
 * SKAVIA — Idempotent Realistic Synthetic QA Seeder (5 Users Per Branch = 40 Users)
 * Reversible cleanly via: node database/scripts/cleanup-synthetic-qa.mjs
 */
import crypto from 'node:crypto';
import { execSync } from 'node:child_process';

const SUPABASE_URL = process.env.SUPABASE_URL || process.env.NEXT_PUBLIC_SUPABASE_URL || 'https://mfsrvtvgjrwrwapkmlxg.supabase.co';
const PROJECT_REF = 'mfsrvtvgjrwrwapkmlxg';

function resolveServiceRoleKey() {
  if (process.env.SUPABASE_SERVICE_ROLE_KEY?.trim()) return process.env.SUPABASE_SERVICE_ROLE_KEY.trim();
  const raw = execSync(`npx supabase projects api-keys --remote=${PROJECT_REF} -o json`, { encoding: 'utf8' });
  const found = JSON.parse(raw).find((k) => k.id === 'service_role' || k.name === 'service_role');
  if (!found?.api_key) throw new Error('Could not resolve Supabase service_role key');
  return found.api_key;
}

function deterministicUuid(namespace, idx) {
  const hex = crypto.createHash('sha256').update(`skavia-qa-v1:${namespace}:${idx}`).digest('hex');
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-4${hex.slice(13, 16)}-8${hex.slice(17, 20)}-${hex.slice(20, 32)}`;
}

function sha256(val) {
  return crypto.createHash('sha256').update(val).digest('hex');
}

function staggeredIso(bIdx, offsetMinutes = 0) {
  const baseMs = Date.now() - (15 - bIdx * 1.7) * 24 * 60 * 60 * 1000;
  return new Date(baseMs + offsetMinutes * 60 * 1000).toISOString();
}

const BRANCH_CONFIGS = [
  {
    code: 'HOME', area: 'Gulshan & Banani, Dhaka', city: 'Dhaka',
    users: [
      { kind: 'customer', name: 'Nusrat Jahan Chowdhury', phone: '+8801711000101', addr: 'House 18, Road 71, Gulshan 2, Dhaka' },
      { kind: 'customer', name: 'Mahmudul Hasan Bhuiyan', phone: '+8801711000102', addr: 'Flat 4B, Road 11, Banani, Dhaka' },
      { kind: 'worker', name: 'Kamrul Islam Sarker', phone: '+8801711000103', title: 'Senior Residential Plumber & Waterline Specialist', rate: 1200, exp: 7 },
      { kind: 'worker', name: 'Tariqul Islam Molla', phone: '+8801711000104', title: 'Interior Painting & Finishing Expert', rate: 1500, exp: 6 },
      { kind: 'org', name: 'Fariha Rahman', orgName: 'Gulshan Crest Residences Ltd.', industry: 'Real Estate & Facility Management', phone: '+8801711000105', addr: 'Plot 24, Gulshan Avenue, Dhaka' },
    ],
  },
  {
    code: 'TECH', area: 'Dhanmondi & Mohammadpur, Dhaka', city: 'Dhaka',
    users: [
      { kind: 'customer', name: 'Farhan Sadik Karim', phone: '+8801711000201', addr: 'House 42, Road 9A, Dhanmondi, Dhaka' },
      { kind: 'customer', name: 'Sadia Afrin Tabassum', phone: '+8801711000202', addr: 'Block C, Tajmahal Road, Mohammadpur, Dhaka' },
      { kind: 'worker', name: 'Mehedi Hasan Akash', phone: '+8801711000203', title: 'Certified HVAC & VRF Cooling Technician', rate: 1800, exp: 8 },
      { kind: 'worker', name: 'Rashedul Alam Mia', phone: '+8801711000204', title: 'Industrial & Home Electrical Engineer', rate: 1600, exp: 9 },
      { kind: 'org', name: 'Tanvir Ahmed Siddiqui', orgName: 'Crescent MedTech Diagnostics', industry: 'Healthcare Infrastructure', phone: '+8801711000205', addr: 'Satmasjid Road, Dhanmondi, Dhaka' },
    ],
  },
  {
    code: 'AGRI', area: 'Savar & Gazipur Agro Belt', city: 'Gazipur',
    users: [
      { kind: 'customer', name: 'Mizanur Rahman Talukder', phone: '+8801711000301', addr: 'Hemayetpur Agro Complex, Savar, Dhaka' },
      { kind: 'customer', name: 'Sharmin Akter Banu', phone: '+8801711000302', addr: 'Konabari Station Road, Gazipur' },
      { kind: 'worker', name: 'Habibur Rahman Bepari', phone: '+8801711000303', title: 'Solar Irrigation & Pump Technician', rate: 1400, exp: 6 },
      { kind: 'worker', name: 'Anwar Hossain Mondal', phone: '+8801711000304', title: 'Cold Storage & Greenhouse Maintenance Tech', rate: 1700, exp: 7 },
      { kind: 'org', name: 'Zahirul Haque Khan', orgName: 'GreenHarvest Agro Ventures', industry: 'Commercial Agriculture', phone: '+8801711000305', addr: 'Joydebpur Chowrasta, Gazipur' },
    ],
  },
  {
    code: 'BIZ', area: 'Motijheel & Karwan Bazar, Dhaka', city: 'Dhaka',
    users: [
      { kind: 'customer', name: 'Nafisa Anjum Kabir', phone: '+8801711000401', addr: 'Level 7, Dilkusha C/A, Motijheel, Dhaka' },
      { kind: 'customer', name: 'Ashraful Alam Chowdhury', phone: '+8801711000402', addr: 'Suite 904, Karwan Bazar, Dhaka' },
      { kind: 'worker', name: 'Sohel Rana Patwary', phone: '+8801711000403', title: 'Corporate Office Fit-Out & Carpentry Lead', rate: 1900, exp: 10 },
      { kind: 'worker', name: 'Imran Hossain Gazi', phone: '+8801711000404', title: 'Enterprise Structured Cabling & CCTV Specialist', rate: 1750, exp: 6 },
      { kind: 'org', name: 'Tasnimul Haque', orgName: 'Padma Maritime Logistics Ltd.', industry: 'Corporate & Trade Services', phone: '+8801711000405', addr: 'BSEC Bhaban, Karwan Bazar, Dhaka' },
    ],
  },
  {
    code: 'CONS', area: 'Uttara & Bashundhara, Dhaka', city: 'Dhaka',
    users: [
      { kind: 'customer', name: 'Rezaul Karim Mazumder', phone: '+8801711000501', addr: 'Sector 11, Road 14, Uttara, Dhaka' },
      { kind: 'customer', name: 'Maliha Rahman Chowdhury', phone: '+8801711000502', addr: 'Block G, Bashundhara R/A, Dhaka' },
      { kind: 'worker', name: 'Jahangir Alam Sikder', phone: '+8801711000503', title: 'Structural Waterproofing & Masonry Supervisor', rate: 2000, exp: 11 },
      { kind: 'worker', name: 'Rubel Mia Howlader', phone: '+8801711000504', title: 'Tile, Sanitary & Interior Civil Specialist', rate: 1550, exp: 8 },
      { kind: 'org', name: 'Kazi Shafiqur Rahman', orgName: 'Meghna Builders & Developers', industry: 'Construction & Civil Engineering', phone: '+8801711000505', addr: 'Sector 7, Uttara, Dhaka' },
    ],
  },
  {
    code: 'DIGI', area: 'Mirpur & Agargaon, Dhaka', city: 'Dhaka',
    users: [
      { kind: 'customer', name: 'Tahmidul Islam Nabil', phone: '+8801711000601', addr: 'Section 10, Mirpur, Dhaka' },
      { kind: 'customer', name: 'Samira Tasnim Haque', phone: '+8801711000602', addr: 'Taltola, Agargaon, Dhaka' },
      { kind: 'worker', name: 'Sajjad Hossain Joy', phone: '+8801711000603', title: 'Fiber Network, Access Control & IT Specialist', rate: 1650, exp: 5 },
      { kind: 'worker', name: 'Naimur Rahman Shuvo', phone: '+8801711000604', title: 'Smart Home Automation & IP Camera Engineer', rate: 1700, exp: 6 },
      { kind: 'org', name: 'Ariful Islam Khan', orgName: 'Dhaka FinOps Digital Hub', industry: 'Technology & Managed IT', phone: '+8801711000605', addr: 'IDB Bhaban Area, Agargaon, Dhaka' },
    ],
  },
  {
    code: 'EVNT', area: 'Banani & Baridhara, Dhaka', city: 'Dhaka',
    users: [
      { kind: 'customer', name: 'Lamia Ferdousi Alam', phone: '+8801711000701', addr: 'Road 18, Block K, Banani, Dhaka' },
      { kind: 'customer', name: 'Sabbir Ahmed Khan', phone: '+8801711000702', addr: 'Diplomatic Zone, Baridhara, Dhaka' },
      { kind: 'worker', name: 'Monirul Islam Ripon', phone: '+8801711000703', title: 'Stage Lighting, Acoustic & Power Rigging Lead', rate: 1850, exp: 8 },
      { kind: 'worker', name: 'Foysal Ahmed Tuhin', phone: '+8801711000704', title: 'Exhibition Booth Carpentry & Truss Technician', rate: 1600, exp: 7 },
      { kind: 'org', name: 'Nabila Yasmin', orgName: 'Bengal Convention & Expo Solutions', industry: 'Events & Hospitality', phone: '+8801711000705', addr: 'Kemal Ataturk Avenue, Banani, Dhaka' },
    ],
  },
  {
    code: 'LOGI', area: 'Tejgaon & Chattogram Port Corridor', city: 'Dhaka',
    users: [
      { kind: 'customer', name: 'Shakil Ahmed Bhuiyan', phone: '+8801711000801', addr: 'Tejgaon Industrial Area, Dhaka' },
      { kind: 'customer', name: 'Ruksana Begum', phone: '+8801711000802', addr: 'Agrabad Commercial Area, Chattogram' },
      { kind: 'worker', name: 'Delwar Hossain Sarkar', phone: '+8801711000803', title: 'Warehouse Racking & Loading Bay Technician', rate: 1500, exp: 7 },
      { kind: 'worker', name: 'Mamunur Rashid', phone: '+8801711000804', title: 'Fleet Generator & Cold-Chain Support Tech', rate: 1750, exp: 9 },
      { kind: 'org', name: 'Javed Iqbal Chowdhury', orgName: 'Karnaphuli Supply Chain Corp.', industry: 'Logistics & Warehousing', phone: '+8801711000805', addr: 'Tejgaon Link Road, Dhaka' },
    ],
  },
];

async function rest(srk, method, path, body, extraHeaders = {}) {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    method,
    headers: {
      apikey: srk,
      Authorization: `Bearer ${srk}`,
      'Content-Type': 'application/json',
      Prefer: 'resolution=merge-duplicates,return=representation',
      ...extraHeaders,
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`REST ${method} ${path} failed (${res.status}): ${text}`);
  return text ? JSON.parse(text) : null;
}

async function rpc(srk, fnName, params) {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fnName}`, {
    method: 'POST',
    headers: { apikey: srk, Authorization: `Bearer ${srk}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(params),
  });
  const text = await res.text();
  if (!res.ok) throw new Error(`RPC ${fnName} failed (${res.status}): ${text}`);
  return text ? JSON.parse(text) : null;
}

async function main() {
  const srk = resolveServiceRoleKey();
  const [branches, categories, roles, skills] = await Promise.all([
    rest(srk, 'GET', 'branches?select=branch_id,name,code'),
    rest(srk, 'GET', 'categories?select=category_id,branch_id,name,slug'),
    rest(srk, 'GET', 'roles?select=role_id,role_name'),
    rest(srk, 'GET', 'skills?select=skill_id,category_id,name'),
  ]);
  const roleByName = Object.fromEntries(roles.map((r) => [r.role_name, r.role_id]));
  const branchByCode = Object.fromEntries(branches.map((b) => [b.code, b]));

  const summary = {
    users: 0, customerProfiles: 0, workerProfiles: 0, organizations: 0,
    requirements: 0, serviceRequests: 0, projects: 0, conversations: 0,
    messages: 0, paymentsSucceeded: 0, paymentsFailed: 0, receipts: 0,
    journalEntries: 0, payouts: 0, refunds: 0, tickets: 0, reviews: 0,
  };

  for (let bIdx = 0; bIdx < BRANCH_CONFIGS.length; bIdx++) {
    const cfg = BRANCH_CONFIGS[bIdx];
    const branch = branchByCode[cfg.code];
    if (!branch) throw new Error(`Missing branch ${cfg.code}`);

    const branchCats = categories.filter((c) => c.branch_id === branch.branch_id);
    const primaryCat = branchCats[0] || categories[bIdx % categories.length];
    const secondaryCat = branchCats[1] || categories[(bIdx + 1) % categories.length];

    const createdUsers = [];
    const createdWorkers = [];
    let orgProfileId = null;
    let orgOwnerUserId = null;

    for (let uIdx = 0; uIdx < cfg.users.length; uIdx++) {
      const u = cfg.users[uIdx];
      const userId = `qa_syn_${cfg.code.toLowerCase()}_${uIdx + 1}`;
      const slugName = u.name.toLowerCase().replace(/[^a-z0-9]+/g, '.').replace(/^\.|\.$/g, '');
      const email = `${slugName}.bd${bIdx + 1}0${uIdx + 1}@gmail.com`;
      const activeMode = u.kind === 'worker' ? 'worker' : u.kind === 'org' ? 'business' : 'customer';

      const nidNumber = `19${85 + ((bIdx * 5 + uIdx) % 15)}${String(104200 + bIdx * 100 + uIdx * 17).padStart(6, '0')}`;
      const dobYear = 1984 + ((bIdx * 3 + uIdx * 2) % 16);
      const dobMonth = String(((bIdx + uIdx) % 12) + 1).padStart(2, '0');
      const dobDay = String(((bIdx * 3 + uIdx * 5) % 27) + 1).padStart(2, '0');
      const userCreatedIso = staggeredIso(bIdx, -(240 - uIdx * 15));
      const gender = uIdx === 0 || (uIdx === 4 && bIdx % 2 === 0) ? 'female' : 'male';

      await rest(srk, 'POST', 'users?on_conflict=user_id', {
        user_id: userId, full_name: u.name, email, phone: u.phone, status: 'Active',
        active_mode: activeMode, location: cfg.area, preferred_language: 'en', timezone: 'Asia/Dhaka',
        date_of_birth: `${dobYear}-${dobMonth}-${dobDay}`,
        gender,
        emergency_contact_name: `${u.name.split(' ')[0]} Family Contact`,
        emergency_contact_phone: `+88018${String(22000100 + bIdx * 10 + uIdx)}`,
        privacy_settings: {
          profile_visibility: 'public',
          share_phone_with_assigned_specialist: true,
          data_sharing_consent: true,
          nid_number: nidNumber,
          nid_submitted_at: userCreatedIso,
        },
        account_status: 'active', verification_status: 'Verified', profile_completion_percentage: 100,
        created_at: userCreatedIso, updated_at: userCreatedIso,
      });
      summary.users++;
      createdUsers.push({ userId, ...u, email });

      await rest(srk, 'POST', 'user_addresses?on_conflict=id', {
        id: deterministicUuid('addr', `${cfg.code}_${uIdx}`), user_id: userId,
        label: u.kind === 'org' ? 'Head Office' : 'Primary Address',
        recipient_name: u.name, recipient_phone: u.phone,
        address_line: u.addr || cfg.area, zone: cfg.area, city: cfg.city, is_default: true,
      });

      if (u.kind === 'customer') {
        await rest(srk, 'POST', 'user_roles?on_conflict=user_id,role_id', {
          user_id: userId, role_id: roleByName['Individual Customer'],
        });
        await rest(srk, 'POST', 'customer_profiles?on_conflict=user_id', {
          customer_profile_id: deterministicUuid('cust', `${cfg.code}_${uIdx}`),
          user_id: userId, customer_type: 'Individual', billing_address: u.addr,
        });
        summary.customerProfiles++;
      } else if (u.kind === 'worker') {
        await rest(srk, 'POST', 'user_roles?on_conflict=user_id,role_id', {
          user_id: userId, role_id: roleByName['Worker'],
        });
        const cat = uIdx % 2 === 0 ? primaryCat : secondaryCat;
        const wpId = deterministicUuid('wp', `${cfg.code}_${uIdx}`);
        await rest(srk, 'POST', 'worker_profiles?on_conflict=user_id', {
          worker_profile_id: wpId, user_id: userId, branch_id: branch.branch_id, category_id: cat.category_id,
          title: u.title, bio: `Verified specialist serving ${cfg.area} under ${branch.name} with full SLA compliance.`,
          location: cfg.city, working_area: cfg.area, expected_rate: u.rate, years_experience: u.exp,
          verification_status: 'Verified', rating_average: 4.85, total_reviews: 1, completed_jobs: 1, is_available: true,
        });
        summary.workerProfiles++;
        createdWorkers.push({ wpId, userId, ...u, cat });

        for (const sk of skills.filter((s) => s.category_id === cat.category_id).slice(0, 2)) {
          await rest(srk, 'POST', 'worker_skills?on_conflict=worker_profile_id,skill_id', {
            worker_profile_id: wpId, skill_id: sk.skill_id, proficiency_level: 'Expert', years_experience: u.exp,
          });
        }
        await rest(srk, 'POST', 'portfolio_items?on_conflict=portfolio_id', {
          portfolio_id: deterministicUuid('port', `${cfg.code}_${uIdx}`),
          worker_profile_id: wpId,
          title: `${branch.name} Commercial Inspection & Service Delivery`,
          description: `Completed preventative maintenance and commissioning project in ${cfg.area}.`,
        });
        await rest(srk, 'POST', 'verifications?on_conflict=verification_id', {
          verification_id: deterministicUuid('verif', `${cfg.code}_${uIdx}`),
          worker_profile_id: wpId,
          document_type: 'NID',
          document_number: nidNumber,
          document_file_url: `https://mfsrvtvgjrwrwapkmlxg.supabase.co/storage/v1/object/public/public-assets/kyc/${cfg.code.toLowerCase()}_${uIdx + 1}_nid.pdf`,
          status: 'Approved',
          review_notes: 'Bangladesh Smart NID verified against demographic profile.',
          reviewed_at: staggeredIso(bIdx, -120 + uIdx * 10),
          created_at: staggeredIso(bIdx, -180 + uIdx * 10),
        });
        await rest(srk, 'POST', 'certificates?on_conflict=certificate_id', {
          certificate_id: deterministicUuid('cert', `${cfg.code}_${uIdx}`),
          worker_profile_id: wpId,
          title: `BTEB Certified ${cat.name} Specialist`,
          issuing_authority: 'Bangladesh Technical Education Board (BTEB)',
          document_url: `https://mfsrvtvgjrwrwapkmlxg.supabase.co/storage/v1/object/public/public-assets/certs/${cfg.code.toLowerCase()}_${uIdx + 1}.pdf`,
          is_verified: true,
          issued_date: `${2019 + (bIdx % 5)}-06-15`,
        });
        for (const dow of [0, 1, 2, 3, 4]) {
          await rest(srk, 'POST', 'availability_slots?on_conflict=slot_id', {
            slot_id: deterministicUuid('slot', `${cfg.code}_${uIdx}_${dow}`),
            worker_profile_id: wpId,
            day_of_week: dow,
            start_time: '09:00:00',
            end_time: '18:00:00',
            is_booked: dow === 0 && uIdx === 2,
          });
        }
      } else if (u.kind === 'org') {
        orgOwnerUserId = userId;
        await rest(srk, 'POST', 'user_roles?on_conflict=user_id,role_id', [
          { user_id: userId, role_id: roleByName['Business Client'] },
          { user_id: userId, role_id: roleByName['Organization'] },
        ]);
        orgProfileId = deterministicUuid('org', cfg.code);
        await rest(srk, 'POST', 'organization_profiles?on_conflict=organization_id', {
          organization_id: orgProfileId, owner_user_id: userId, name: u.orgName, legal_name: u.orgName,
          registration_number: `REG-BD-${202600 + bIdx + 1}`, trade_license: `TL-DHK-${88010 + bIdx + 1}`,
          branch_id: branch.branch_id, industry: u.industry, contact_email: email, contact_phone: u.phone,
          headquarters_address: u.addr, verification_status: 'Verified', is_active: true,
        });
        summary.organizations++;
        await rest(srk, 'POST', 'organization_members?on_conflict=organization_id,user_id', {
          member_id: deterministicUuid('orgmem', cfg.code), organization_id: orgProfileId,
          user_id: userId, org_role: 'Owner', status: 'Active',
        });
        await rest(srk, 'POST', 'customer_profiles?on_conflict=user_id', {
          customer_profile_id: deterministicUuid('cust', `${cfg.code}_${uIdx}`),
          user_id: userId, organization_id: orgProfileId, customer_type: 'Business',
          company_name: u.orgName, trade_license: `TL-DHK-${88010 + bIdx + 1}`, billing_address: u.addr,
        });
        summary.customerProfiles++;
      }
    }

    const cust1 = createdUsers[0];
    const cust2 = createdUsers[1];
    const w1 = createdWorkers[0];
    const w2 = createdWorkers[1];
    const nowIso = staggeredIso(bIdx, 180);
    const reqIso = staggeredIso(bIdx, 30);
    const otpIso = staggeredIso(bIdx, 95);
    const msg1Iso = staggeredIso(bIdx, 45);
    const msg2Iso = staggeredIso(bIdx, 175);
    const payIso = staggeredIso(bIdx, 190);

    const reqId = deterministicUuid('req', cfg.code);
    await rest(srk, 'POST', 'requirements?on_conflict=requirement_id', {
      requirement_id: reqId, submitted_by: cust1.userId, branch_id: branch.branch_id, category_id: primaryCat.category_id,
      title: `${primaryCat.name} Inspection & Service in ${cfg.area}`,
      description: `Full site inspection, diagnostics, and restoration under ${branch.name} quality SLA.`,
      requirement_type: 'Simple', urgency: bIdx % 2 === 0 ? 'High' : 'Medium',
      location: cfg.area, budget: 4500 + bIdx * 500, status: 'Matched', created_at: reqIso, updated_at: otpIso,
    });
    summary.requirements++;

    const srId = deterministicUuid('sr', cfg.code);
    const totalAmount = 4000 + bIdx * 500;
    const skaviaFee = Number((totalAmount * 0.15).toFixed(2));
    const workerAmount = Number((totalAmount - skaviaFee).toFixed(2));

    const existingSr = await rest(srk, 'GET', `service_requests?service_request_id=eq.${srId}&select=service_request_id`);
    if (existingSr.length === 0) {
      await rest(srk, 'POST', 'service_requests', {
        service_request_id: srId, requirement_id: reqId, client_id: cust1.userId,
        worker_profile_id: w1.wpId, branch_id: branch.branch_id, status: 'Accepted',
        payment_status: 'Unpaid', escrow_status: 'None', agreed_price: totalAmount,
        service_notes: `Scheduled arrival verified and service completed for ${cust1.name}.`,
        otp_hash: sha256(`482${bIdx}`), otp_verified_at: nowIso,
      });
    }
    summary.serviceRequests++;

    await rest(srk, 'POST', 'post_bids?on_conflict=requirement_id,worker_profile_id', {
      bid_id: deterministicUuid('bid', cfg.code), requirement_id: reqId, worker_profile_id: w1.wpId,
      proposed_price: totalAmount, estimated_arrival: 'Within 90 minutes',
      message: 'Ready to inspect with certified diagnostic tools.', status: 'Accepted', service_request_id: srId,
    });

    await rest(srk, 'POST', 'service_request_otps?on_conflict=service_request_id', {
      service_request_id: srId, otp_code: `482${bIdx}`, otp_hash: sha256(`482${bIdx}`), verified_at: nowIso,
    });

    const convId = deterministicUuid('conv', cfg.code);
    await rest(srk, 'POST', 'conversations?on_conflict=conversation_id', {
      conversation_id: convId, service_request_id: srId,
      participant_one: cust1.userId, participant_two: w1.userId, last_message_at: msg2Iso, created_at: msg1Iso,
    });
    summary.conversations++;

    await rest(srk, 'POST', 'messages?on_conflict=message_id', [
      {
        message_id: deterministicUuid('msg1', cfg.code), conversation_id: convId,
        sender_id: cust1.userId, message_text: `Hello ${w1.name}, please confirm your arrival window for ${cfg.area}.`, is_read: true, created_at: msg1Iso,
      },
      {
        message_id: deterministicUuid('msg2', cfg.code), conversation_id: convId,
        sender_id: w1.userId, message_text: 'Arrived on site and verified arrival OTP. Full checkup completed cleanly.', is_read: true, created_at: msg2Iso,
      },
    ]);
    summary.messages += 2;

    await rest(srk, 'POST', 'user_notifications?on_conflict=dedup_key', [
      {
        id: deterministicUuid('notif1', cfg.code), user_id: cust1.userId,
        dedup_key: `qa_syn_notif_${cfg.code}_1`, title: 'Service Completed & Receipt Issued',
        body: `Your ${branch.name} booking has been completed and receipted.`,
        category: 'booking', action_route: '/receipts', metadata: { synthetic_qa: true, branch_code: cfg.code }, is_read: false,
      },
      {
        id: deterministicUuid('notif2', cfg.code), user_id: w1.userId,
        dedup_key: `qa_syn_notif_${cfg.code}_2`, title: 'Earnings Credited to Worker Balance',
        body: `BDT ${workerAmount} allocated from completed ${branch.name} job.`,
        category: 'earnings', action_route: '/earnings', metadata: { synthetic_qa: true, branch_code: cfg.code }, is_read: false,
      },
    ]);

    const payId = deterministicUuid('pay', cfg.code);
    const tranId = `SKV-SBX-${cfg.code}-001`;
    const valId = `VAL-SBX-${cfg.code}-001`;
    const existingPay = await rest(srk, 'GET', `payments?payment_id=eq.${payId}&select=payment_id`);
    if (existingPay.length === 0) {
      await rest(srk, 'POST', 'payments', {
        payment_id: payId, service_request_id: srId, client_id: cust1.userId, branch_id: branch.branch_id,
        total_amount: totalAmount, skavia_fee: skaviaFee, worker_amount: workerAmount,
        commission_percent_snapshot: 0.15, payment_channel: bIdx % 2 === 0 ? 'bkash' : 'nagad',
        gateway_name: 'sslcommerz', tran_id: tranId, idempotency_key: `qa_syn_pay_${cfg.code}_001`, status: 'Pending',
      });
    }

    const rpcRes = await rpc(srk, 'complete_payment_transaction', {
      p_payment_id: payId, p_gateway_name: 'sslcommerz', p_gateway_tx_id: tranId,
      p_val_id: valId, p_verified_amount: totalAmount, p_bank_tran_id: `BNK-SBX-${cfg.code}-001`,
      p_raw_payload: { sandbox: true, synthetic_qa: true, card_type: bIdx % 2 === 0 ? 'bKash-Sandbox' : 'Nagad-Sandbox', branch_code: cfg.code },
    });
    if (!rpcRes?.success) throw new Error(`complete_payment_transaction failed for ${cfg.code}: ${JSON.stringify(rpcRes)}`);
    await rest(srk, 'PATCH', `service_requests?service_request_id=eq.${srId}`, {
      status: 'Completed', otp_verified_at: otpIso, completed_at: nowIso, created_at: reqIso,
    });
    await rest(srk, 'PATCH', `payment_receipts?payment_id=eq.${payId}`, {
      paid_at: payIso, created_at: payIso,
    });
    await rest(srk, 'PATCH', `invoices?payment_id=eq.${payId}`, {
      issued_at: payIso,
    });
    summary.paymentsSucceeded++;
    summary.receipts++;

    await rest(srk, 'POST', 'financial_documents?on_conflict=idempotency_key', {
      document_id: deterministicUuid('doc_rcp', cfg.code),
      document_number: `SKV-RCP-2026-900${bIdx + 1}`, document_type: 'payment_receipt', status: 'Paid',
      branch_id: branch.branch_id, owner_user_id: cust1.userId, counterparty_user_id: w1.userId,
      payment_id: payId, service_request_id: srId, subtotal_bdt: totalAmount, platform_fee_bdt: skaviaFee,
      total_bdt: totalAmount, verification_token_hash: sha256(`qa_syn_verify_${cfg.code}`),
      payload_snapshot: { synthetic_qa: true, sandbox: true, client_name: cust1.name, branch_name: branch.name },
      idempotency_key: `qa_syn_doc_rcp_${cfg.code}`, issued_at: nowIso,
    });

    const jeId = deterministicUuid('je', cfg.code);
    const existingJe = await rest(srk, 'GET', `journal_entries?journal_entry_id=eq.${jeId}&select=journal_entry_id`);
    if (existingJe.length === 0) {
      await rest(srk, 'POST', 'journal_entries', {
        journal_entry_id: jeId, entry_number: `SKV-JRN-2026-900${bIdx + 1}`,
        source_type: 'PAYMENT_CAPTURED', source_id: payId, branch_id: branch.branch_id,
        description: `Sandbox payment capture for ${branch.name} (${tranId})`,
        total_debit_bdt: totalAmount, total_credit_bdt: totalAmount,
        idempotency_key: `qa_syn_je_${cfg.code}`, metadata: { synthetic_qa: true, sandbox: true, branch_code: cfg.code },
      });
    }
    const existingJl = await rest(srk, 'GET', `journal_lines?journal_entry_id=eq.${jeId}&select=journal_line_id`);
    if (existingJl.length === 0) {
      await rest(srk, 'POST', 'journal_lines', [
        { journal_line_id: deterministicUuid('jl1', cfg.code), journal_entry_id: jeId, line_no: 1, account_code: '1010', debit_bdt: totalAmount, credit_bdt: 0, branch_id: branch.branch_id, worker_profile_id: null, client_id: cust1.userId, memo: 'SSLCommerz Sandbox Gateway Clearing' },
        { journal_line_id: deterministicUuid('jl2', cfg.code), journal_entry_id: jeId, line_no: 2, account_code: '2010', debit_bdt: 0, credit_bdt: workerAmount, branch_id: branch.branch_id, worker_profile_id: w1.wpId, client_id: null, memo: 'Worker Escrow Liability (85%)' },
        { journal_line_id: deterministicUuid('jl3', cfg.code), journal_entry_id: jeId, line_no: 3, account_code: '4010', debit_bdt: 0, credit_bdt: skaviaFee, branch_id: branch.branch_id, worker_profile_id: null, client_id: null, memo: 'SKAVIA Platform Commission Revenue (15%)' },
      ]);
    }
    summary.journalEntries++;

    const projId = deterministicUuid('proj', cfg.code);
    await rest(srk, 'POST', 'projects?on_conflict=project_id', {
      project_id: projId, client_id: orgOwnerUserId, organization_id: orgProfileId, branch_id: branch.branch_id,
      title: `${cfg.users[4].orgName} — Quarterly ${branch.name} Contract`,
      description: `Multi-worker SLA contract across ${cfg.area}.`, status: 'Active', total_budget: 25000 + bIdx * 2500,
    });
    summary.projects++;

    const teamId = deterministicUuid('team', cfg.code);
    await rest(srk, 'POST', 'teams?on_conflict=team_id', {
      team_id: teamId, project_id: projId, name: `${branch.name} Execution Unit`, status: 'Active',
    });
    await rest(srk, 'POST', 'team_members?on_conflict=team_member_id', [
      { team_member_id: deterministicUuid('tm1', cfg.code), team_id: teamId, worker_profile_id: w1.wpId, role_in_team: 'Team Leader', is_team_leader: true, allocation_type: 'PERCENTAGE', allocation_value: 60 },
      { team_member_id: deterministicUuid('tm2', cfg.code), team_id: teamId, worker_profile_id: w2.wpId, role_in_team: 'Field Specialist', is_team_leader: false, allocation_type: 'PERCENTAGE', allocation_value: 40 },
    ]);
    await rest(srk, 'POST', 'project_milestones?on_conflict=milestone_id', {
      milestone_id: deterministicUuid('ms', cfg.code), project_id: projId,
      title: 'Phase 1 Site Assessment & Commissioning', description: 'Initial engineering audit and equipment verification.',
      sequence_no: 1, amount_bdt: 12000, status: 'AwaitingPayment',
    });

    await rest(srk, 'POST', 'reviews?on_conflict=review_id', {
      review_id: deterministicUuid('rev', cfg.code), worker_profile_id: w1.wpId,
      service_request_id: srId, client_id: cust1.userId, rating: 5,
      comment: `Prompt arrival, transparent pricing, and clean execution under ${branch.name}.`,
    });
    summary.reviews++;

    await rest(srk, 'POST', 'reputations?on_conflict=worker_profile_id', {
      reputation_id: deterministicUuid('rep', cfg.code), worker_profile_id: w1.wpId,
      overall_score: 4.9, completed_jobs: 1, total_ratings: 1, badge_level: 'Top Rated Specialist',
    });

    await rest(srk, 'POST', 'support_tickets?on_conflict=ticket_number', {
      ticket_id: deterministicUuid('tkt', cfg.code), ticket_number: `SKV-TKT-900${bIdx + 1}`,
      requester_id: cust2.userId, requester_role: 'customer', category: 'Scheduling & Dispatch',
      priority: bIdx < 2 ? 'High' : 'Medium', subject: `Reschedule confirmation for ${branch.name} visit`,
      description: `Requesting morning slot confirmation in ${cfg.area}.`,
      status: bIdx % 2 === 0 ? 'OPEN' : 'RESOLVED', branch_id: branch.branch_id, created_at: staggeredIso(bIdx, 240),
    });
    summary.tickets++;

    if (bIdx < 2) {
      const failPayId = deterministicUuid('pay_fail', cfg.code);
      const failSrId = deterministicUuid('sr_fail', cfg.code);
      await rest(srk, 'POST', 'service_requests?on_conflict=service_request_id', {
        service_request_id: failSrId, client_id: cust2.userId, worker_profile_id: w2.wpId,
        branch_id: branch.branch_id, status: 'Accepted', payment_status: 'Failed', escrow_status: 'None',
        agreed_price: 2500, service_notes: 'Awaiting retry after sandbox card decline.',
      });
      const existingFailPay = await rest(srk, 'GET', `payments?payment_id=eq.${failPayId}&select=payment_id`);
      if (existingFailPay.length === 0) {
        await rest(srk, 'POST', 'payments', {
          payment_id: failPayId, service_request_id: failSrId, client_id: cust2.userId, branch_id: branch.branch_id,
          total_amount: 2500, skavia_fee: 375, worker_amount: 2125, commission_percent_snapshot: 0.15,
          payment_channel: 'card', gateway_name: 'sslcommerz', tran_id: `SKV-SBX-${cfg.code}-FAIL`,
          idempotency_key: `qa_syn_pay_fail_${cfg.code}`, status: 'Failed',
        });
      }
      await rest(srk, 'POST', 'transactions?on_conflict=transaction_id', {
        transaction_id: deterministicUuid('tx_fail', cfg.code), payment_id: failPayId,
        gateway_name: 'sslcommerz', gateway_tx_id: `SKV-SBX-${cfg.code}-FAIL`, amount: 2500, status: 'Failed',
        raw_gateway_payload: { sandbox: true, synthetic_qa: true, reason: 'DECLINED_BY_SANDBOX_ISSUER' },
      });
      summary.paymentsFailed++;

      await rest(srk, 'POST', 'payout_requests?on_conflict=idempotency_key', {
        payout_id: deterministicUuid('payout', cfg.code), worker_profile_id: w1.wpId,
        beneficiary_type: 'Individual', amount: Math.min(workerAmount, 2000),
        channel: bIdx === 0 ? 'bKash' : 'Nagad',
        destination_masked: bIdx === 0 ? '017****0103' : '017****0203',
        status: 'Requested', idempotency_key: `qa_syn_payout_${cfg.code}`, requested_by: w1.userId,
      });
      summary.payouts++;
    }

    if (bIdx === 0) {
      const compId = deterministicUuid('comp', cfg.code);
      const dispId = deterministicUuid('disp', cfg.code);
      await rest(srk, 'POST', 'complaints?on_conflict=complaint_id', {
        complaint_id: compId, filed_by: cust1.userId, service_request_id: srId, branch_id: branch.branch_id,
        category: 'Partial Adjustment', description: 'Requesting partial material cost adjustment after final inspection.', status: 'Open',
      });
      await rest(srk, 'POST', 'disputes?on_conflict=dispute_id', {
        dispute_id: dispId, complaint_id: compId, status: 'Investigating',
      });
      await rest(srk, 'POST', 'refund_requests?on_conflict=idempotency_key', {
        refund_id: deterministicUuid('ref', cfg.code), payment_id: payId, dispute_id: dispId,
        refund_amount: 500, reason: 'Partial adjustment request under sandbox test workflow.',
        status: 'Requested', idempotency_key: `qa_syn_refund_${cfg.code}`, requested_by: cust1.userId,
      });
      summary.refunds++;
    }
  }

  console.log(JSON.stringify({ ok: true, branchesSeeded: BRANCH_CONFIGS.length, summary }, null, 2));
}

main().catch((err) => { console.error(err); process.exit(1); });
