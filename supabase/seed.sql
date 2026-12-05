-- ==============================================================================
-- SKAVIA PLATFORM — REFERENCE SEED DATA (NON-USER PLATFORM CONFIGURATION ONLY)
-- ==============================================================================
-- ZERO-FAKE POLICY:
--   * Strictly prohibits inserting demo users, fake customers, fake workers,
--     fake projects, fake payments, or overwriting Super Admin identity.
--   * Contains only canonical RBAC roles, permissions, 8 SKAVIA branches,
--     taxonomy categories, and default 15% commission rule.
-- ==============================================================================

-- 1. Canonical Roles (7 Roles)
INSERT INTO public.roles (role_id, role_name, description) VALUES
    ('00000000-0000-4000-8000-000000000001', 'Super Admin', 'Full system and platform governance'),
    ('00000000-0000-4000-8000-000000000002', 'Company Admin', 'Platform operations, payments & user dispute oversight'),
    ('00000000-0000-4000-8000-000000000003', 'Branch Manager', 'Oversees a specialization branch, workers, and verifications'),
    ('00000000-0000-4000-8000-000000000004', 'Worker', 'Service provider executing individual or team jobs'),
    ('00000000-0000-4000-8000-000000000005', 'Individual Customer', 'Standard client posting service requirements'),
    ('00000000-0000-4000-8000-000000000006', 'Business Client', 'Enterprise client commissioning multi-skill projects'),
    ('00000000-0000-4000-8000-000000000007', 'Organization', 'External organization / institutional client')
ON CONFLICT (role_id) DO NOTHING;

-- 2. Canonical 8 Specialization Branches (HOME, TECH, AGRI, LOGI, DIGI, BIZ, CONS, EVNT)
INSERT INTO public.branches (branch_id, name, code, description, is_active) VALUES
    ('b1111111-1111-4111-8111-111111111111', 'SKAVIA Technical', 'TECH', 'Electrical, HVAC, Networking & Electronics', TRUE),
    ('b2222222-2222-4222-8222-222222222222', 'SKAVIA Home', 'HOME', 'Sanitary, Plumbing, Painting & Carpentry', TRUE),
    ('b3333333-3333-4333-8333-333333333333', 'SKAVIA Business', 'BIZ', 'Turnkey commercial fit-outs & enterprise SLAs', TRUE),
    ('b4444444-4444-4444-8444-444444444444', 'SKAVIA Agriculture', 'AGRI', 'Drip irrigation & agricultural pump automation', TRUE),
    ('b5555555-5555-4555-8555-555555555555', 'SKAVIA Logistics', 'LOGI', 'Trade equipment transport & dispatch', TRUE),
    ('b6666666-6666-4666-8666-666666666666', 'SKAVIA Digital', 'DIGI', 'Structured cabling, PoE CCTV & POS networking', TRUE),
    ('b7777777-7777-4777-8777-777777777777', 'SKAVIA Construction', 'CONS', 'Civil renovation, masonry & gypsum partitions', TRUE),
    ('b8888888-8888-4888-8888-888888888888', 'SKAVIA Events', 'EVNT', 'Staging, AV rigging & high-voltage event power', TRUE)
ON CONFLICT (code) DO UPDATE SET
    name = EXCLUDED.name,
    description = EXCLUDED.description,
    is_active = TRUE;

-- 3. Canonical Service Categories (resolve branch_id dynamically by immutable branch code)
INSERT INTO public.categories (category_id, branch_id, name, slug, icon_name, description) VALUES
    ('a1111111-1111-4111-8111-111111111111', (SELECT branch_id FROM public.branches WHERE code = 'TECH' LIMIT 1), 'Electrical Solutions', 'electrical', 'bolt', 'Wiring, DB board balancing, emergency short-circuits'),
    ('a2222222-2222-4222-8222-222222222222', (SELECT branch_id FROM public.branches WHERE code = 'TECH' LIMIT 1), 'HVAC & Cooling Systems', 'ac-cooling', 'ac_unit', 'Inverter AC repair, gas charging, master servicing'),
    ('a3333333-3333-4333-8333-333333333333', (SELECT branch_id FROM public.branches WHERE code = 'HOME' LIMIT 1), 'Plumbing & Waterline', 'plumbing', 'water_drop', 'Sanitary fittings, water pump install, concealed pipe repair'),
    ('a4444444-4444-4444-8444-444444444444', (SELECT branch_id FROM public.branches WHERE code = 'DIGI' LIMIT 1), 'IT & Security Infrastructure', 'it-security', 'security', 'CCTV, MikroTik networking, WiFi mesh, smart locks'),
    ('a5555555-5555-4555-8555-555555555555', (SELECT branch_id FROM public.branches WHERE code = 'CONS' LIMIT 1), 'Interior Renovation & Paint', 'renovation-paint', 'format_paint', 'Wall waterproofing, acrylic paint, gypsum false ceiling'),
    ('a6666666-6666-4666-8666-666666666666', (SELECT branch_id FROM public.branches WHERE code = 'HOME' LIMIT 1), 'Carpentry & Woodcraft', 'carpentry', 'handyman', 'Modular kitchen, solid wood doors, custom office furniture')
ON CONFLICT (category_id) DO NOTHING;

-- 4. Default Platform Commission Rule (15% Commission / 85% Worker Pool / 0% Surcharge)
INSERT INTO public.commission_rules (branch_id, category_id, fee_percent, is_active, effective_from)
SELECT NULL, NULL, 0.1500, TRUE, NOW()
WHERE NOT EXISTS (
    SELECT 1 FROM public.commission_rules
    WHERE branch_id IS NULL AND category_id IS NULL AND is_active = TRUE
);

-- 5. Canonical Enterprise Admin Permissions (45 Keys) & Role Mappings
INSERT INTO public.permissions (permission_key, domain, risk_tier, requires_step_up, requires_maker_checker, description)
VALUES
    ('analytics.global.view', 'analytics', 'Low', FALSE, FALSE, 'View platform-wide operational and revenue analytics'),
    ('branch.analytics.view', 'analytics', 'Low', FALSE, FALSE, 'View branch-scoped operational metrics'),
    ('branch.view', 'branches', 'Low', FALSE, FALSE, 'Read specialization branches'),
    ('branch.manage', 'branches', 'High', TRUE, FALSE, 'Create and update specialization branches'),
    ('branch.staff.assign', 'branches', 'High', TRUE, FALSE, 'Assign Branch Managers to specialization branches'),
    ('customer.view', 'customers', 'Low', FALSE, FALSE, 'View customer and corporate profiles'),
    ('customer.update', 'customers', 'Medium', FALSE, FALSE, 'Edit customer or organization profile fields'),
    ('customer.suspend', 'customers', 'High', TRUE, FALSE, 'Suspend or reactivate customer accounts'),
    ('worker.view', 'workers', 'Low', FALSE, FALSE, 'View specialist profiles and metrics'),
    ('worker.verify', 'workers', 'Medium', FALSE, FALSE, 'Approve or reject specialist KYC and trade certificates'),
    ('worker.suspend', 'workers', 'High', TRUE, FALSE, 'Suspend or reactivate specialist accounts'),
    ('worker.branch.assign', 'workers', 'Medium', FALSE, FALSE, 'Assign specialists to specialization branches'),
    ('worker.availability.view', 'workers', 'Low', FALSE, FALSE, 'Inspect specialist availability schedules'),
    ('service.view', 'catalog', 'Low', FALSE, FALSE, 'View service categories, services, and skills'),
    ('service.manage', 'catalog', 'Medium', FALSE, FALSE, 'Create or update service categories, services, and skills'),
    ('service.branch.manage', 'catalog', 'Medium', FALSE, FALSE, 'Manage branch service offerings'),
    ('pricing.manage', 'finance', 'High', TRUE, FALSE, 'Update service base rates'),
    ('commission.manage', 'finance', 'Critical', TRUE, TRUE, 'Submit or approve platform commission rate changes'),
    ('booking.view', 'operations', 'Low', FALSE, FALSE, 'Inspect service bookings'),
    ('booking.manage', 'operations', 'Medium', FALSE, FALSE, 'Assign, reschedule, or transition service bookings'),
    ('project.team.manage', 'projects', 'Medium', FALSE, FALSE, 'Assemble project squads and monitor tasks'),
    ('complaint.view', 'disputes', 'Low', FALSE, FALSE, 'View customer and worker complaints'),
    ('complaint.manage', 'disputes', 'Medium', FALSE, FALSE, 'Triage complaints into disputes'),
    ('dispute.view', 'disputes', 'Low', FALSE, FALSE, 'Inspect dispute timelines and notes'),
    ('dispute.resolve', 'disputes', 'High', TRUE, FALSE, 'Resolve disputes and recommend refunds'),
    ('payment.view', 'finance', 'Low', FALSE, FALSE, 'View payment transactions and invoices'),
    ('payment.refund.request', 'finance', 'High', TRUE, TRUE, 'Request maker-checker customer refund'),
    ('payment.refund.approve', 'finance', 'Critical', TRUE, TRUE, 'Approve and execute gateway customer refund'),
    ('payout.view', 'finance', 'Low', FALSE, FALSE, 'Inspect worker payout requests'),
    ('payout.request', 'finance', 'High', TRUE, TRUE, 'Submit maker-checker payout approval request'),
    ('payout.approve', 'finance', 'Critical', TRUE, TRUE, 'Approve or settle worker payout disbursement'),
    ('report.view', 'reports', 'Low', FALSE, FALSE, 'View financial and audit reports'),
    ('admin.view', 'governance', 'Low', FALSE, FALSE, 'View admin portal users and access posture'),
    ('admin.invite', 'governance', 'High', TRUE, FALSE, 'Invite new Company Admin or Branch Manager'),
    ('admin.create', 'governance', 'Critical', TRUE, FALSE, 'Create administrative accounts'),
    ('admin.suspend', 'governance', 'Critical', TRUE, FALSE, 'Suspend or reactivate admin accounts'),
    ('admin.permission.update', 'governance', 'Critical', TRUE, FALSE, 'Grant or revoke ABAC permission overrides'),
    ('security.audit.view', 'security', 'High', TRUE, FALSE, 'View immutable admin audit logs'),
    ('security.incident.manage', 'security', 'Critical', TRUE, FALSE, 'Review and update security incidents'),
    ('security.session.revoke', 'security', 'High', TRUE, FALSE, 'Terminate active admin sessions'),
    ('system.settings.manage', 'security', 'Critical', TRUE, FALSE, 'Modify platform system settings'),
    ('system.backup.view', 'security', 'Low', FALSE, FALSE, 'View database backup verification telemetry'),
    ('release.view', 'releases', 'Low', FALSE, FALSE, 'View mobile app release manifests'),
    ('release.manage', 'releases', 'Critical', TRUE, FALSE, 'Stage, inspect, and roll back mobile APK releases'),
    ('release.publish', 'releases', 'Critical', TRUE, FALSE, 'Publish production APK releases')
ON CONFLICT (permission_key) DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, FALSE
FROM public.roles r CROSS JOIN public.permissions p
WHERE r.role_name = 'Super Admin'
ON CONFLICT (role_id, permission_key) DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, FALSE
FROM public.roles r
JOIN public.permissions p ON p.permission_key IN (
    'analytics.global.view', 'branch.analytics.view', 'branch.view',
    'customer.view', 'customer.update', 'customer.suspend',
    'worker.view', 'worker.verify', 'worker.suspend', 'worker.branch.assign', 'worker.availability.view',
    'service.view', 'service.manage', 'service.branch.manage',
    'booking.view', 'booking.manage', 'project.team.manage',
    'complaint.view', 'complaint.manage', 'dispute.view', 'dispute.resolve',
    'payment.view', 'payment.refund.request', 'payout.view', 'payout.request', 'report.view'
)
WHERE r.role_name = 'Company Admin'
ON CONFLICT (role_id, permission_key) DO NOTHING;

INSERT INTO public.role_permissions (role_id, permission_key, branch_scoped)
SELECT r.role_id, p.permission_key, TRUE
FROM public.roles r
JOIN public.permissions p ON p.permission_key IN (
    'branch.analytics.view', 'branch.view', 'customer.view',
    'worker.view', 'worker.verify', 'worker.suspend', 'worker.availability.view',
    'service.view', 'service.branch.manage', 'booking.view', 'booking.manage',
    'project.team.manage', 'complaint.view', 'complaint.manage', 'dispute.view', 'report.view'
)
WHERE r.role_name = 'Branch Manager'
ON CONFLICT (role_id, permission_key) DO NOTHING;

-- 6. Canonical Reference Service Offerings (Non-user catalog baseline)
INSERT INTO public.services (service_id, category_id, name, description, base_price) VALUES
    ('c1111111-1111-4111-8111-111111111101', (SELECT category_id FROM public.categories WHERE slug = 'electrical' LIMIT 1), 'DB Board Balancing & Breaker Upgrade', 'Inspection, load balancing, and MCCB/RCCB replacement for residential and commercial distribution boards.', 1500.00),
    ('c1111111-1111-4111-8111-111111111102', (SELECT category_id FROM public.categories WHERE slug = 'electrical' LIMIT 1), 'Three-Phase Industrial Wiring & Earthing', 'Full three-phase line routing, busbar termination, and earth pit resistance verification.', 3500.00),
    ('c1111111-1111-4111-8111-111111111103', (SELECT category_id FROM public.categories WHERE slug = 'electrical' LIMIT 1), 'IPS / Inverter & Backup Changeover Setup', 'Automatic changeover switch installation, battery bank wiring, and surge protection.', 1800.00),
    ('c2222222-2222-4222-8222-222222222201', (SELECT category_id FROM public.categories WHERE slug = 'ac-cooling' LIMIT 1), 'Inverter AC Master Chemical Servicing', 'Complete indoor/outdoor coil jet-wash, drain line flush, and cooling airflow calibration.', 1600.00),
    ('c2222222-2222-4222-8222-222222222202', (SELECT category_id FROM public.categories WHERE slug = 'ac-cooling' LIMIT 1), 'AC Refrigerant Leak Test & Gas Charging', 'Nitrogen pressure leak detection, flare resealing, vacuuming, and R32/R410A refrigerant refill.', 2800.00),
    ('c2222222-2222-4222-8222-222222222203', (SELECT category_id FROM public.categories WHERE slug = 'ac-cooling' LIMIT 1), 'VRF / Chiller HVAC Diagnostics & Repair', 'Commercial multi-split and chiller fault diagnostics, PCB testing, and compressor health check.', 4500.00),
    ('c3333333-3333-4333-8333-333333333301', (SELECT category_id FROM public.categories WHERE slug = 'plumbing' LIMIT 1), 'Concealed Pipe Leak Detection & Repair', 'Pressure-tested waterline diagnostics, concealed PPR/uPVC joint sealing, and wall restoration.', 1700.00),
    ('c3333333-3333-4333-8333-333333333302', (SELECT category_id FROM public.categories WHERE slug = 'plumbing' LIMIT 1), 'Water Booster Pump & Overhead Tank Piping', 'Centrifugal/submersible pump installation, float switch automation, and non-return valve fitting.', 2200.00),
    ('c3333333-3333-4333-8333-333333333303', (SELECT category_id FROM public.categories WHERE slug = 'plumbing' LIMIT 1), 'Complete Sanitary & Mixer Fitting', 'Commodes, concealed cisterns, thermostatic mixers, and kitchen grease trap installation.', 1400.00),
    ('c4444444-4444-4444-8444-444444444401', (SELECT category_id FROM public.categories WHERE slug = 'it-security' LIMIT 1), 'PoE IP CCTV Camera & NVR Installation', 'HD/4K IP camera mounting, Cat6 PoE termination, NVR RAID storage, and mobile remote viewing setup.', 3200.00),
    ('c4444444-4444-4444-8444-444444444402', (SELECT category_id FROM public.categories WHERE slug = 'it-security' LIMIT 1), 'Enterprise MikroTik & WiFi Mesh Setup', 'Structured Cat6 cabling, patch panel termination, MikroTik router VLANs, and ceiling AP roaming.', 3800.00),
    ('c4444444-4444-4444-8444-444444444403', (SELECT category_id FROM public.categories WHERE slug = 'it-security' LIMIT 1), 'Biometric Access Control & Smart Lock Setup', 'RFID/fingerprint door controller installation, magnetic lock wiring, and attendance software sync.', 2500.00),
    ('c5555555-5555-4555-8555-555555555501', (SELECT category_id FROM public.categories WHERE slug = 'renovation-paint' LIMIT 1), 'Wall Damp Treatment & Waterproofing Coat', 'Moisture scraping, elastomeric crack filler, and two-coat damp-proof sealer before finish paint.', 3000.00),
    ('c5555555-5555-4555-8555-555555555502', (SELECT category_id FROM public.categories WHERE slug = 'renovation-paint' LIMIT 1), 'Luxury Acrylic Interior Repainting', 'Putty skimming, sanding, primer coat, and washable low-VOC acrylic roller finish.', 4200.00),
    ('c5555555-5555-4555-8555-555555555503', (SELECT category_id FROM public.categories WHERE slug = 'renovation-paint' LIMIT 1), 'Gypsum False Ceiling & Acoustic Partition', 'GI framing, 12mm gypsum board installation, joint taping, and recessed LED cove preparation.', 5500.00),
    ('c6666666-6666-4666-8666-666666666601', (SELECT category_id FROM public.categories WHERE slug = 'carpentry' LIMIT 1), 'Solid Wood Door Crafting & Mortise Lock Fit', 'Seasoned timber frame planing, hinge mortising, smart/cylinder lock fitting, and alignment.', 2400.00),
    ('c6666666-6666-4666-8666-666666666602', (SELECT category_id FROM public.categories WHERE slug = 'carpentry' LIMIT 1), 'Modular Kitchen Cabinet Assembly & Hinges', 'Soft-close hydraulic hinge fitting, marine ply cabinet leveling, and countertop cutouts.', 4800.00),
    ('c6666666-6666-4666-8666-666666666603', (SELECT category_id FROM public.categories WHERE slug = 'carpentry' LIMIT 1), 'Custom Office Workstation & Wardrobe Fit', 'Melamine/veneer board assembly, drawer channel replacement, and wall-anchor shelving.', 3200.00)
ON CONFLICT (service_id) DO NOTHING;

-- 7. Canonical Trade Skills Taxonomy (Used by Specialist Profiles & Matching Engine)
INSERT INTO public.skills (skill_id, category_id, service_id, name, description) VALUES
    ('d1111111-1111-4111-8111-111111111101', (SELECT category_id FROM public.categories WHERE slug = 'electrical' LIMIT 1), 'c1111111-1111-4111-8111-111111111102', 'Three-Phase Industrial Wiring', 'Commercial and industrial three-phase load distribution and panel termination'),
    ('d1111111-1111-4111-8111-111111111102', (SELECT category_id FROM public.categories WHERE slug = 'electrical' LIMIT 1), 'c1111111-1111-4111-8111-111111111101', 'DB Board & Breaker Balancing', 'MCCB, RCCB, isolator sizing and phase load balancing'),
    ('d1111111-1111-4111-8111-111111111103', (SELECT category_id FROM public.categories WHERE slug = 'electrical' LIMIT 1), 'c1111111-1111-4111-8111-111111111103', 'IPS & Inverter Installation', 'Backup power changeover, inverter wiring, and surge protection'),
    ('d1111111-1111-4111-8111-111111111104', (SELECT category_id FROM public.categories WHERE slug = 'electrical' LIMIT 1), 'c1111111-1111-4111-8111-111111111101', 'Short-Circuit Fault Diagnostics', 'Megger insulation testing and emergency fault isolation'),
    ('d2222222-2222-4222-8222-222222222201', (SELECT category_id FROM public.categories WHERE slug = 'ac-cooling' LIMIT 1), 'c2222222-2222-4222-8222-222222222203', 'HVAC Diagnostics', 'Inverter AC, VRF, and commercial cooling fault tracing'),
    ('d2222222-2222-4222-8222-222222222202', (SELECT category_id FROM public.categories WHERE slug = 'ac-cooling' LIMIT 1), 'c2222222-2222-4222-8222-222222222202', 'Freon Gas Charging', 'Nitrogen leak testing, vacuuming, and R32/R410A refrigerant charging'),
    ('d2222222-2222-4222-8222-222222222203', (SELECT category_id FROM public.categories WHERE slug = 'ac-cooling' LIMIT 1), 'c2222222-2222-4222-8222-222222222201', 'Chiller & VRF Coil Servicing', 'Chemical coil descaling and high-pressure HVAC maintenance'),
    ('d2222222-2222-4222-8222-222222222204', (SELECT category_id FROM public.categories WHERE slug = 'ac-cooling' LIMIT 1), 'c2222222-2222-4222-8222-222222222203', 'Inverter AC PCB Repair', 'Outdoor/indoor control board troubleshooting and sensor replacement'),
    ('d3333333-3333-4333-8333-333333333301', (SELECT category_id FROM public.categories WHERE slug = 'plumbing' LIMIT 1), 'c3333333-3333-4333-8333-333333333303', 'Sanitary Plumbing', 'Bathroom fixtures, concealed cisterns, and drainage line plumbing'),
    ('d3333333-3333-4333-8333-333333333302', (SELECT category_id FROM public.categories WHERE slug = 'plumbing' LIMIT 1), 'c3333333-3333-4333-8333-333333333301', 'Concealed Water Leakage Repair', 'Pressure testing and concealed PPR/uPVC pipeline repair'),
    ('d3333333-3333-4333-8333-333333333303', (SELECT category_id FROM public.categories WHERE slug = 'plumbing' LIMIT 1), 'c3333333-3333-4333-8333-333333333302', 'Water Pump & Motor Plumbing', 'Booster pump installation, pressure tank setup, and automatic float switches'),
    ('d3333333-3333-4333-8333-333333333304', (SELECT category_id FROM public.categories WHERE slug = 'plumbing' LIMIT 1), 'c3333333-3333-4333-8333-333333333301', 'PPR Heat-Fusion Piping', 'Hot and cold PPR thermal fusion pipe layout and pressure certification'),
    ('d4444444-4444-4444-8444-444444444401', (SELECT category_id FROM public.categories WHERE slug = 'it-security' LIMIT 1), 'c4444444-4444-4444-8444-444444444401', 'IP Camera Configuration', 'PoE NVR CCTV deployment, subnetting, and remote mobile alerts'),
    ('d4444444-4444-4444-8444-444444444402', (SELECT category_id FROM public.categories WHERE slug = 'it-security' LIMIT 1), 'c4444444-4444-4444-8444-444444444402', 'MikroTik Networking', 'MikroTik RouterOS VLANs, failover WAN, and bandwidth management'),
    ('d4444444-4444-4444-8444-444444444403', (SELECT category_id FROM public.categories WHERE slug = 'it-security' LIMIT 1), 'c4444444-4444-4444-8444-444444444402', 'Structured Cat6 Cabling', 'Rack patch panels, keystone termination, and cable continuity testing'),
    ('d4444444-4444-4444-8444-444444444404', (SELECT category_id FROM public.categories WHERE slug = 'it-security' LIMIT 1), 'c4444444-4444-4444-8444-444444444403', 'Biometric Access & Smart Locks', 'Fingerprint/RFID door access wiring and electromagnetic strike setup'),
    ('d5555555-5555-4555-8555-555555555501', (SELECT category_id FROM public.categories WHERE slug = 'renovation-paint' LIMIT 1), 'c5555555-5555-4555-8555-555555555501', 'Wall Waterproofing', 'Damp treatment, elastomeric membrane coating, and exterior weather sealing'),
    ('d5555555-5555-4555-8555-555555555502', (SELECT category_id FROM public.categories WHERE slug = 'renovation-paint' LIMIT 1), 'c5555555-5555-4555-8555-555555555502', 'Acrylic Paint Application', 'Interior putty skimming, primer prep, and smooth roller finish'),
    ('d5555555-5555-4555-8555-555555555503', (SELECT category_id FROM public.categories WHERE slug = 'renovation-paint' LIMIT 1), 'c5555555-5555-4555-8555-555555555503', 'Gypsum False Ceiling', 'Suspended GI channel framing, gypsum board installation, and lighting coves'),
    ('d5555555-5555-4555-8555-555555555504', (SELECT category_id FROM public.categories WHERE slug = 'renovation-paint' LIMIT 1), 'c5555555-5555-4555-8555-555555555503', 'Acoustic & Civil Partitioning', 'Drywall office partitions, tile grouting, and minor masonry finishing'),
    ('d6666666-6666-4666-8666-666666666601', (SELECT category_id FROM public.categories WHERE slug = 'carpentry' LIMIT 1), 'c6666666-6666-4666-8666-666666666601', 'Solid Wood Door Crafting', 'Seasoned timber frames, mortise lock joinery, and shutter alignment'),
    ('d6666666-6666-4666-8666-666666666602', (SELECT category_id FROM public.categories WHERE slug = 'carpentry' LIMIT 1), 'c6666666-6666-4666-8666-666666666603', 'Furniture Fitting', 'Workstation installation, drawer slides, and modular furniture assembly'),
    ('d6666666-6666-4666-8666-666666666603', (SELECT category_id FROM public.categories WHERE slug = 'carpentry' LIMIT 1), 'c6666666-6666-4666-8666-666666666602', 'Modular Kitchen Cabinetry', 'Marine plywood carcase joinery, soft-close hinges, and laminate edging'),
    ('d6666666-6666-4666-8666-666666666604', (SELECT category_id FROM public.categories WHERE slug = 'carpentry' LIMIT 1), 'c6666666-6666-4666-8666-666666666601', 'Wood Polishing & Veneer Finish', 'Lacquer/PU wood polish and natural veneer surface restoration')
ON CONFLICT (skill_id) DO NOTHING;
