#!/usr/bin/env node
/**
 * SKAVIA V1.0.0 — Markdown + Vector Diagram to Enterprise A4 PDF Generator
 * Uses Playwright Chromium installed in admin-web/node_modules/playwright.
 */
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(new URL('../admin-web/package.json', import.meta.url));
const { chromium } = require('playwright');

const REPORTS_DIR = path.resolve('docs/reports');

const REPORT_FILES = [
  {
    md: 'SKAVIA_SRS_COMPLIANCE_AND_FULFILLMENT_REPORT.md',
    pdf: 'SKAVIA_SRS_COMPLIANCE_AND_FULFILLMENT_REPORT.pdf',
    subtitle: 'Independent Traceability Matrix Against Approved Baseline SKAVIA_SRS.pdf',
  },
  {
    md: 'SKAVIA_BEYOND_SRS_ADDITIONAL_FEATURES_REPORT.md',
    pdf: 'SKAVIA_BEYOND_SRS_ADDITIONAL_FEATURES_REPORT.pdf',
    subtitle: 'Capabilities Delivered Beyond Baseline SRS & Sec 6.2 Boundary Disclosure',
  },
  {
    md: 'SKAVIA_SYSTEM_ARCHITECTURE_DOCUMENTATION.md',
    pdf: 'SKAVIA_SYSTEM_ARCHITECTURE_DOCUMENTATION.pdf',
    subtitle: 'Three-Product Separation, Mobile/Web/Edge Layers & Security Flows',
  },
  {
    md: 'SKAVIA_DATABASE_ARCHITECTURE_DOCUMENTATION.md',
    pdf: 'SKAVIA_DATABASE_ARCHITECTURE_DOCUMENTATION.pdf',
    subtitle: 'PostgreSQL 17 Schema, 38 Migrations, RLS Matrix & Clean-Slate Audit',
  },
  {
    md: 'SKAVIA_ADMIN_AND_PERMISSION_GUIDE.md',
    pdf: 'SKAVIA_ADMIN_AND_PERMISSION_GUIDE.pdf',
    subtitle: 'Four Independent Portals, Invitation Hierarchy & Step-Up MFA Operations',
  },
  {
    md: 'SKAVIA_DEPLOYMENT_AND_RELEASE_GUIDE.md',
    pdf: 'SKAVIA_DEPLOYMENT_AND_RELEASE_GUIDE.pdf',
    subtitle: 'Vercel, Supabase, Firebase, Android APK/AAB & Multi-Platform CI/CD',
  },
  {
    md: 'SKAVIA_DEVELOPER_DOCUMENTATION.md',
    pdf: 'SKAVIA_DEVELOPER_DOCUMENTATION.pdf',
    subtitle: 'Environment Setup, Verification Commands & Repository Conventions',
  },
  {
    md: 'SKAVIA_FINAL_RELEASE_READINESS_REPORT.md',
    pdf: 'SKAVIA_FINAL_RELEASE_READINESS_REPORT.pdf',
    subtitle: 'Go-Live Gate Assessment, Clean-Slate Status & Owner Launch Checklist',
  },
];

const SVGS = {
  SYSTEM_ARCHITECTURE: `<div class="diagram-card"><div class="diagram-title">Figure 1 — SKAVIA Three-Product Architecture & Integration Topology</div>
  <svg viewBox="0 0 920 340" width="100%" xmlns="http://www.w3.org/2000/svg" style="font-family:Inter,Arial,sans-serif">
    <defs><marker id="arr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse"><path d="M 0 1 L 10 5 L 0 9 z" fill="#475569"/></marker></defs>
    <rect x="16" y="16" width="260" height="120" rx="10" fill="#EFF6FF" stroke="#2563EB" stroke-width="1.5"/>
    <text x="146" y="40" text-anchor="middle" font-size="13" font-weight="700" fill="#1E3A8A">1. Flutter Client App (lib/)</text>
    <text x="146" y="60" text-anchor="middle" font-size="11" fill="#1E40AF">Individual Customer · Worker · Business · Org</text>
    <text x="146" y="78" text-anchor="middle" font-size="11" fill="#334155">Dynamic Project Team Leader</text>
    <text x="146" y="98" text-anchor="middle" font-size="10" fill="#475569">v1.0.16+2016 · Signed APK/AAB Live</text>

    <rect x="330" y="16" width="260" height="120" rx="10" fill="#F0FDF4" stroke="#16A34A" stroke-width="1.5"/>
    <text x="460" y="40" text-anchor="middle" font-size="13" font-weight="700" fill="#14532D">2. Public Discovery Web ((public))</text>
    <text x="460" y="60" text-anchor="middle" font-size="11" fill="#166534">Home · Branches · Catalog · Download</text>
    <text x="460" y="78" text-anchor="middle" font-size="11" fill="#334155">Privacy · Terms · Contact · Careers</text>
    <text x="460" y="98" text-anchor="middle" font-size="10" fill="#475569">Zero Operational User Dashboards</text>

    <rect x="644" y="16" width="260" height="120" rx="10" fill="#FAF5FF" stroke="#7C3AED" stroke-width="1.5"/>
    <text x="774" y="40" text-anchor="middle" font-size="13" font-weight="700" fill="#4C1D95">3. Four Admin Portals (admin-web)</text>
    <text x="774" y="60" text-anchor="middle" font-size="11" fill="#5B21B6">Super Admin · Company Admin</text>
    <text x="774" y="78" text-anchor="middle" font-size="11" fill="#334155">Branch Manager · Staff Category Portal</text>
    <text x="774" y="98" text-anchor="middle" font-size="10" fill="#475569">HMAC Cookie + Step-Up WebAuthn MFA</text>

    <rect x="80" y="190" width="460" height="130" rx="10" fill="#ECFDF5" stroke="#059669" stroke-width="1.5"/>
    <text x="310" y="216" text-anchor="middle" font-size="13" font-weight="700" fill="#065F46">Supabase Cloud (PG 17 · mfsrvtvgjrwrwapkmlxg)</text>
    <text x="310" y="238" text-anchor="middle" font-size="11" fill="#064E3B">38 Migrations · 80+ Tables · 100% RLS Enabled · Double-Entry COA</text>
    <text x="310" y="258" text-anchor="middle" font-size="11" fill="#334155">5 Edge Functions: analyze-requirement, create-sslcommerz-session,</text>
    <text x="310" y="274" text-anchor="middle" font-size="11" fill="#334155">verify-sslcommerz-ipn, send-push-notification, sync-firebase-auth</text>
    <text x="310" y="296" text-anchor="middle" font-size="10" fill="#475569">7 Storage Buckets · Clean-Slate Verified (1 Owner Admin, 0 Fake Operational Rows)</text>

    <rect x="590" y="190" width="314" height="130" rx="10" fill="#FFFBEB" stroke="#D97706" stroke-width="1.5"/>
    <text x="747" y="216" text-anchor="middle" font-size="13" font-weight="700" fill="#78350F">External Services &amp; Gateways</text>
    <text x="747" y="238" text-anchor="middle" font-size="11" fill="#92400E">Firebase Auth + FCM Push (skavia-113a3)</text>
    <text x="747" y="258" text-anchor="middle" font-size="11" fill="#334155">Email Failover: SMTP -&gt; Brevo -&gt; Resend</text>
    <text x="747" y="276" text-anchor="middle" font-size="11" fill="#B45309">SSLCommerz v4: Sandbox Active (Live Cutover Pending)</text>
    <text x="747" y="294" text-anchor="middle" font-size="10" fill="#64748B">Carrier SMS OTP: Unconfigured (Fails Closed 503)</text>

    <line x1="146" y1="136" x2="230" y2="188" stroke="#475569" stroke-width="1.5" marker-end="url(#arr)"/>
    <line x1="460" y1="136" x2="360" y2="188" stroke="#475569" stroke-width="1.5" marker-end="url(#arr)"/>
    <line x1="774" y1="136" x2="490" y2="188" stroke="#475569" stroke-width="1.5" marker-end="url(#arr)"/>
    <line x1="540" y1="255" x2="588" y2="255" stroke="#475569" stroke-width="1.5" marker-end="url(#arr)"/>
  </svg></div>`,

  AUTH_FLOW: `<div class="diagram-card"><div class="diagram-title">Figure 2 — Dual Identity Flow: Mobile JWT Bridge vs Four-Surface Admin Portal</div>
  <svg viewBox="0 0 920 220" width="100%" xmlns="http://www.w3.org/2000/svg" style="font-family:Inter,Arial,sans-serif">
    <rect x="20" y="20" width="420" height="180" rx="8" fill="#F8FAFC" stroke="#3B82F6" stroke-width="1.4"/>
    <text x="230" y="44" text-anchor="middle" font-size="12" font-weight="700" fill="#1D4ED8">Track A: Mobile App End-Users (Flutter)</text>
    <text x="36" y="72" font-size="11" fill="#1E293B">1. Sign in via Firebase Auth (Email/Pass, Google, Email OTP)</text>
    <text x="36" y="96" font-size="11" fill="#1E293B">2. Call Edge Function sync-firebase-auth to upsert user identity</text>
    <text x="36" y="120" font-size="11" fill="#1E293B">3. Attach Firebase RS256 JWT on Supabase PostgREST/RPC calls</text>
    <text x="36" y="144" font-size="11" fill="#1E293B">4. PostgreSQL skavia_uid() verifies sub claim &amp; enforces RLS</text>
    <text x="36" y="172" font-size="10" fill="#0F766E">Note: No admin role can ever be self-assigned via mobile onboarding.</text>

    <rect x="480" y="20" width="420" height="180" rx="8" fill="#FAF5FF" stroke="#7C3AED" stroke-width="1.4"/>
    <text x="690" y="44" text-anchor="middle" font-size="12" font-weight="700" fill="#5B21B6">Track B: Enterprise Admin &amp; Staff Portals (Next.js)</text>
    <text x="496" y="72" font-size="11" fill="#1E293B">1. Surface-locked login (/super-admin, /company-admin, /branch-manager, /staff)</text>
    <text x="496" y="96" font-size="11" fill="#1E293B">2. POST /api/admin/auth/session verifies Firebase JWT &amp; assertSurfaceRole</text>
    <text x="496" y="120" font-size="11" fill="#1E293B">3. Issue HMAC-SHA256 HttpOnly cookie bound to active user_sessions</text>
    <text x="496" y="144" font-size="11" fill="#1E293B">4. High-risk routes enforce 10m Step-Up MFA (WebAuthn Passkey / TOTP)</text>
    <text x="496" y="172" font-size="10" fill="#6D28D9">Note: Branch Managers locked strictly to assigned admin_branch_assignments.</text>
  </svg></div>`,

  DATABASE_ERD: `<div class="diagram-card"><div class="diagram-title">Figure 1 — Core PostgreSQL 17 Domain Relationships (38 Migrations, 100% RLS)</div>
  <svg viewBox="0 0 920 260" width="100%" xmlns="http://www.w3.org/2000/svg" style="font-family:Inter,Arial,sans-serif">
    <rect x="20" y="20" width="210" height="96" rx="8" fill="#EFF6FF" stroke="#2563EB"/>
    <text x="125" y="42" text-anchor="middle" font-size="12" font-weight="700" fill="#1E3A8A">Identity &amp; RBAC</text>
    <text x="125" y="62" text-anchor="middle" font-size="10.5" fill="#1E293B">users · roles (12) · permissions (48)</text>
    <text x="125" y="78" text-anchor="middle" font-size="10.5" fill="#1E293B">admin_profiles · staff_profiles</text>
    <text x="125" y="94" text-anchor="middle" font-size="10.5" fill="#1E293B">admin_invitations · system_bootstrap_state</text>

    <rect x="260" y="20" width="200" height="96" rx="8" fill="#F0FDF4" stroke="#16A34A"/>
    <text x="360" y="42" text-anchor="middle" font-size="12" font-weight="700" fill="#14532D">Catalog &amp; Workforce</text>
    <text x="360" y="62" text-anchor="middle" font-size="10.5" fill="#1E293B">branches (8) · categories (6)</text>
    <text x="360" y="78" text-anchor="middle" font-size="10.5" fill="#1E293B">services (18) · skills (24)</text>
    <text x="360" y="94" text-anchor="middle" font-size="10.5" fill="#1E293B">worker_profiles · verifications</text>

    <rect x="490" y="20" width="200" height="96" rx="8" fill="#FEF3C7" stroke="#D97706"/>
    <text x="590" y="42" text-anchor="middle" font-size="12" font-weight="700" fill="#78350F">Matching &amp; Execution</text>
    <text x="590" y="62" text-anchor="middle" font-size="10.5" fill="#1E293B">requirements · match_results · post_bids</text>
    <text x="590" y="78" text-anchor="middle" font-size="10.5" fill="#1E293B">service_requests · service_request_otps</text>
    <text x="590" y="94" text-anchor="middle" font-size="10.5" fill="#1E293B">projects · teams · tasks · milestones</text>

    <rect x="720" y="20" width="180" height="96" rx="8" fill="#FDF2F8" stroke="#DB2777"/>
    <text x="810" y="42" text-anchor="middle" font-size="12" font-weight="700" fill="#831843">Chat, Support &amp; Legal</text>
    <text x="810" y="62" text-anchor="middle" font-size="10.5" fill="#1E293B">conversations · messages</text>
    <text x="810" y="78" text-anchor="middle" font-size="10.5" fill="#1E293B">reviews · disputes · support_tickets</text>
    <text x="810" y="94" text-anchor="middle" font-size="10.5" fill="#1E293B">legal_policy_docs · consent_events</text>

    <rect x="140" y="146" width="640" height="96" rx="8" fill="#ECFDF5" stroke="#059669" stroke-width="1.5"/>
    <text x="460" y="168" text-anchor="middle" font-size="12" font-weight="700" fill="#065F46">Escrow Settlement, Double-Entry General Ledger &amp; Release Control</text>
    <text x="460" y="188" text-anchor="middle" font-size="11" fill="#1E293B">payments (15%/85%/0%) -&gt; worker_earnings -&gt; payout_requests &lt;-&gt; maker_checker_approvals</text>
    <text x="460" y="206" text-anchor="middle" font-size="11" fill="#1E293B">chart_of_accounts (12) -&gt; journal_entries / journal_lines | document_sequences (11) -&gt; financial_documents</text>
    <text x="460" y="224" text-anchor="middle" font-size="10.5" fill="#0F766E">worker_commission_ledger &amp; worker_refund_recovery_ledger automatically reconciled before payout disbursement</text>
  </svg></div>`,

  CICD_PIPELINE: `<div class="diagram-card"><div class="diagram-title">Figure 1 — SKAVIA Automated CI Verification &amp; Multi-Platform Release Workflows</div>
  <svg viewBox="0 0 920 210" width="100%" xmlns="http://www.w3.org/2000/svg" style="font-family:Inter,Arial,sans-serif">
    <rect x="20" y="24" width="210" height="162" rx="8" fill="#EFF6FF" stroke="#2563EB"/>
    <text x="125" y="48" text-anchor="middle" font-size="12" font-weight="700" fill="#1E3A8A">ci.yml (Every Push / PR)</text>
    <text x="34" y="74" font-size="10.5" fill="#1E293B">1. check-release-consistency.mjs</text>
    <text x="34" y="96" font-size="10.5" fill="#1E293B">2. admin-web: tsc + eslint + vitest</text>
    <text x="34" y="118" font-size="10.5" fill="#1E293B">3. admin-web: next build</text>
    <text x="34" y="140" font-size="10.5" fill="#1E293B">4. flutter analyze --no-pub lib test</text>
    <text x="34" y="162" font-size="10.5" fill="#1E293B">5. flutter test --no-pub</text>

    <rect x="260" y="24" width="200" height="162" rx="8" fill="#F0FDF4" stroke="#16A34A"/>
    <text x="360" y="48" text-anchor="middle" font-size="12" font-weight="700" fill="#14532D">build-android-release.yml</text>
    <text x="274" y="74" font-size="10.5" fill="#1E293B">Tag v*.*.* / Manual Dispatch</text>
    <text x="274" y="96" font-size="10.5" fill="#1E293B">- Signed Universal APK (51.1 MB)</text>
    <text x="274" y="118" font-size="10.5" fill="#1E293B">- Signed Play .aab (73.9 MB)</text>
    <text x="274" y="140" font-size="10.5" fill="#1E293B">- jarsigner verify + SHA-256</text>
    <text x="274" y="162" font-size="10.5" fill="#1E293B">- GitHub Release + Super Admin</text>

    <rect x="490" y="24" width="410" height="162" rx="8" fill="#FFFBEB" stroke="#D97706"/>
    <text x="695" y="48" text-anchor="middle" font-size="12" font-weight="700" fill="#78350F">Apple &amp; Desktop Platform Workflows</text>
    <text x="506" y="74" font-size="10.5" fill="#1E293B">• release-windows.yml &amp; release-linux.yml -&gt; Win x64 ZIP / Linux tar.gz (LIVE)</text>
    <text x="506" y="98" font-size="10.5" fill="#1E293B">• release-ios.yml (macos-latest): Unsigned build OR Signed IPA with certs</text>
    <text x="506" y="122" font-size="10.5" fill="#1E293B">• release-macos.yml (macos-latest): flutter build macos -&gt; Universal .zip</text>
    <text x="506" y="158" font-size="10" fill="#92400E">iOS/macOS store signing secrets &amp; Play Console listing managed externally by Owner.</text>
  </svg></div>`,

  RELEASE_CONTROL_EVIDENCE: `<div class="diagram-card"><div class="diagram-title">Figure 1 — V1.0.0 Production Launch Gate Status Overview</div>
  <svg viewBox="0 0 920 180" width="100%" xmlns="http://www.w3.org/2000/svg" style="font-family:Inter,Arial,sans-serif">
    <rect x="20" y="20" width="280" height="140" rx="8" fill="#ECFDF5" stroke="#059669" stroke-width="1.5"/>
    <text x="160" y="44" text-anchor="middle" font-size="12" font-weight="700" fill="#065F46">Ready For Owner Config</text>
    <text x="34" y="70" font-size="10.5" fill="#1E293B">✓ Supabase Clean-Slate (38 Migrations / 0 Lint)</text>
    <text x="34" y="90" font-size="10.5" fill="#1E293B">✓ 1 Owner Super Admin Bootstrap Locked</text>
    <text x="34" y="110" font-size="10.5" fill="#1E293B">✓ Vercel Web + 4 Portals Live (200 OK)</text>
    <text x="34" y="130" font-size="10.5" fill="#1E293B">✓ Android APK + Win x64 + Linux x64 Live</text>

    <rect x="320" y="20" width="280" height="140" rx="8" fill="#EFF6FF" stroke="#2563EB" stroke-width="1.5"/>
    <text x="460" y="44" text-anchor="middle" font-size="12" font-weight="700" fill="#1E3A8A">Ready For Staging</text>
    <text x="334" y="70" font-size="10.5" fill="#1E293B">• Play Store .aab Built &amp; Verified</text>
    <text x="334" y="90" font-size="10.5" fill="#1E293B">• iOS/macOS Workflows Ready for Signing</text>
    <text x="334" y="110" font-size="10.5" fill="#1E293B">• Email Failover Chain Configured</text>
    <text x="334" y="130" font-size="10.5" fill="#1E293B">• Launch Readiness Dashboard (/releases)</text>

    <rect x="620" y="20" width="280" height="140" rx="8" fill="#FFF1F2" stroke="#E11D48" stroke-width="1.5"/>
    <text x="760" y="44" text-anchor="middle" font-size="12" font-weight="700" fill="#9F1239">External Owner Cutover Needed</text>
    <text x="634" y="70" font-size="10.5" fill="#1E293B">! SSLCommerz Live Merchant Cutover</text>
    <text x="634" y="90" font-size="10.5" fill="#1E293B">! Carrier SMS OTP Provider Keys</text>
    <text x="634" y="110" font-size="10.5" fill="#1E293B">! Firebase Console 4 Test Users Delete</text>
    <text x="634" y="130" font-size="10.5" fill="#1E293B">! Tax BIN + Apple Signing Secrets</text>
  </svg></div>`,
};

function esc(s) {
  return s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}

function inlineMd(text) {
  let out = esc(text);
  out = out.replace(/`([^`]+)`/g, (_, code) => {
    const cls = badgeClassFor(code);
    if (cls) return `<span class="badge ${cls}">${code}</span>`;
    return `<code>${code}</code>`;
  });
  out = out.replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>');
  out = out.replace(/\*([^*]+)\*/g, '<em>$1</em>');
  out = out.replace(/\[([^\]]+)\]\(([^)]+)\)/g, '<a href="$2">$1</a>');
  return out;
}

function badgeClassFor(txt) {
  switch (txt) {
    case 'FULLY IMPLEMENTED AND VERIFIED':
    case 'READY FOR OWNER ADMIN CONFIGURATION':
      return 'badge-emerald';
    case 'IMPLEMENTED BUT NOT FULLY VERIFIED':
    case 'READY FOR STAGING':
      return 'badge-blue';
    case 'PARTIALLY IMPLEMENTED':
    case 'REQUIRES OWNER APPROVAL':
      return 'badge-amber';
    case 'BLOCKED BY EXTERNAL DEPENDENCY':
      return 'badge-rose';
    case 'NOT IMPLEMENTED':
    case 'NOT APPLICABLE':
      return 'badge-slate';
    default:
      return '';
  }
}

function mdToHtml(md) {
  const lines = md.replace(/\r\n/g, '\n').split('\n');
  let html = '';
  const toc = [];
  let inCode = false;
  let codeBuf = [];
  let inList = false;
  let inTable = false;
  let tableHeaderDone = false;
  let docTitle = 'SKAVIA Document';

  const closeList = () => { if (inList) { html += '</ul>\n'; inList = false; } };
  const closeTable = () => { if (inTable) { html += '</tbody></table></div>\n'; inTable = false; tableHeaderDone = false; } };

  for (let i = 0; i < lines.length; i += 1) {
    const raw = lines[i];
    const line = raw.trimEnd();

    if (line.startsWith('```')) {
      closeList();
      closeTable();
      if (!inCode) { inCode = true; codeBuf = []; }
      else {
        html += `<pre><code>${esc(codeBuf.join('\n'))}</code></pre>\n`;
        inCode = false;
      }
      continue;
    }
    if (inCode) { codeBuf.push(raw); continue; }

    const diagMatch = line.match(/^<!--\s*DIAGRAM:([A-Z0-9_]+)\s*-->$/);
    if (diagMatch) {
      closeList();
      closeTable();
      html += SVGS[diagMatch[1]] || '';
      continue;
    }

    if (line.startsWith('# ')) {
      closeList();
      closeTable();
      docTitle = line.slice(2).trim();
      continue;
    }
    if (line.startsWith('## ')) {
      closeList();
      closeTable();
      const title = line.slice(3).trim();
      const id = 'sec-' + (toc.length + 1);
      toc.push({ id, title });
      html += `<h2 id="${id}">${inlineMd(title)}</h2>\n`;
      continue;
    }
    if (line.startsWith('### ')) {
      closeList();
      closeTable();
      html += `<h3>${inlineMd(line.slice(4).trim())}</h3>\n`;
      continue;
    }
    if (line === '---') {
      closeList();
      closeTable();
      html += '<hr/>\n';
      continue;
    }

    if (line.startsWith('|')) {
      closeList();
      const cells = line.slice(1, -1).split('|').map((c) => c.trim());
      if (/^[\s|:-]+$/.test(line.replace(/[^|\-:\s]/g, '')) && cells.every((c) => /^:?-+:?$/.test(c))) {
        tableHeaderDone = true;
        continue;
      }
      if (!inTable) {
        inTable = true;
        tableHeaderDone = false;
        html += '<div class="table-wrap"><table><thead><tr>' + cells.map((c) => `<th>${inlineMd(c)}</th>`).join('') + '</tr></thead><tbody>\n';
      } else {
        html += '<tr>' + cells.map((c) => `<td>${inlineMd(c)}</td>`).join('') + '</tr>\n';
      }
      continue;
    } else {
      closeTable();
    }

    if (/^[-*]\s+/.test(line) || /^\d+\.\s+/.test(line)) {
      if (!inList) { html += '<ul>\n'; inList = true; }
      const item = line.replace(/^[-*]\s+|^\d+\.\s+/, '');
      html += `<li>${inlineMd(item)}</li>\n`;
      continue;
    } else {
      closeList();
    }

    if (line.trim() === '') continue;
    html += `<p>${inlineMd(line.trim())}</p>\n`;
  }
  closeList();
  closeTable();

  return { docTitle, toc, bodyHtml: html };
}

function buildDocumentShell({ docTitle, subtitle, toc, bodyHtml }) {
  const tocHtml = toc.length
    ? `<div class="toc-box"><div class="toc-title">Table of Contents</div><div class="toc-grid">${toc
        .map((t) => `<a class="toc-link" href="#${t.id}">${esc(t.title.replace(/`/g, ''))}</a>`)
        .join('')}</div></div>`
    : '';

  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8"/>
<title>${esc(docTitle)}</title>
<style>
  @page { size: A4; margin: 20mm 14mm 18mm 14mm; }
  * { box-sizing: border-box; }
  body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif; color: #0f172a; font-size: 9.5pt; line-height: 1.48; margin: 0; }
  .cover-banner { background: linear-gradient(135deg, #0f172a 0%, #1e3a8a 100%); color: #ffffff; padding: 20px 22px; border-radius: 10px; margin-bottom: 14px; }
  .cover-kicker { font-size: 8pt; font-weight: 700; letter-spacing: 1.4px; text-transform: uppercase; color: #93c5fd; margin-bottom: 6px; }
  .cover-title { font-size: 16pt; font-weight: 800; line-height: 1.25; margin: 0 0 6px 0; }
  .cover-sub { font-size: 9.5pt; color: #cbd5e1; margin: 0 0 12px 0; }
  .meta-row { display: flex; flex-wrap: wrap; gap: 8px; }
  .meta-pill { background: rgba(255,255,255,0.12); border: 1px solid rgba(255,255,255,0.2); border-radius: 999px; padding: 3px 10px; font-size: 7.8pt; color: #e2e8f0; }
  .toc-box { background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 12px 14px; margin-bottom: 16px; break-inside: avoid; }
  .toc-title { font-size: 9.5pt; font-weight: 700; color: #1e293b; text-transform: uppercase; letter-spacing: 0.6px; margin-bottom: 8px; }
  .toc-grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 4px 16px; }
  .toc-link { font-size: 8.6pt; color: #1d4ed8; text-decoration: none; }
  h2 { font-size: 12pt; font-weight: 800; color: #0f172a; border-bottom: 2px solid #2563eb; padding-bottom: 4px; margin: 18px 0 8px 0; break-after: avoid; }
  h3 { font-size: 10.2pt; font-weight: 700; color: #1e3a8a; margin: 12px 0 6px 0; break-after: avoid; }
  p { margin: 5px 0 7px 0; color: #1e293b; }
  ul { margin: 4px 0 8px 18px; padding: 0; }
  li { margin: 3px 0; }
  hr { border: 0; border-top: 1px solid #e2e8f0; margin: 12px 0; }
  code { font-family: Consolas, "Courier New", monospace; background: #f1f5f9; color: #0f172a; padding: 1px 4px; border-radius: 3px; font-size: 8.3pt; }
  pre { background: #0f172a; color: #e2e8f0; padding: 10px 12px; border-radius: 6px; overflow-x: auto; font-size: 8pt; line-height: 1.4; break-inside: avoid; }
  pre code { background: transparent; color: inherit; padding: 0; }
  .table-wrap { margin: 8px 0 12px 0; }
  table { width: 100%; border-collapse: collapse; font-size: 8.1pt; table-layout: auto; }
  thead { display: table-header-group; }
  tr { break-inside: avoid; }
  th { background: #1e293b; color: #ffffff; text-align: left; font-weight: 700; padding: 6px 7px; border: 1px solid #1e293b; }
  td { padding: 4.5px 6px; border: 1px solid #cbd5e1; vertical-align: top; word-break: break-word; }
  td:first-child code { white-space: nowrap; }
  tbody tr:nth-child(even) { background: #f8fafc; }
  .badge { display: inline-block; padding: 1.5px 6px; border-radius: 4px; font-size: 7.2pt; font-weight: 700; letter-spacing: 0.2px; white-space: nowrap; }
  .badge-emerald { background: #dcfce7; color: #166534; border: 1px solid #86efac; }
  .badge-blue { background: #dbeafe; color: #1e40af; border: 1px solid #93c5fd; }
  .badge-amber { background: #fef3c7; color: #92400e; border: 1px solid #fcd34d; }
  .badge-rose { background: #ffe4e6; color: #9f1239; border: 1px solid #fda4af; }
  .badge-slate { background: #f1f5f9; color: #475569; border: 1px solid #cbd5e1; }
  .diagram-card { border: 1px solid #cbd5e1; border-radius: 8px; padding: 10px; background: #ffffff; margin: 10px 0 14px 0; break-inside: avoid; }
  .diagram-title { font-size: 8.5pt; font-weight: 700; color: #334155; margin-bottom: 6px; text-align: center; }
</style>
</head>
<body>
  <div class="cover-banner">
    <div class="cover-kicker">SKAVIA V1.0.0 Official Documentation Suite</div>
    <h1 class="cover-title">${esc(docTitle)}</h1>
    <p class="cover-sub">${esc(subtitle)}</p>
    <div class="meta-row">
      <span class="meta-pill">Release: v1.0.16+2016 / Web v1.0.0</span>
      <span class="meta-pill">Supabase: mfsrvtvgjrwrwapkmlxg (PG 17)</span>
      <span class="meta-pill">Date: December 13, 2026</span>
    </div>
  </div>
  ${tocHtml}
  ${bodyHtml}
</body>
</html>`;
}

async function main() {
  const browser = await chromium.launch({ headless: true });
  try {
    for (const item of REPORT_FILES) {
      const mdPath = path.join(REPORTS_DIR, item.md);
      const pdfPath = path.join(REPORTS_DIR, item.pdf);
      const md = fs.readFileSync(mdPath, 'utf8');
      const parsed = mdToHtml(md);
      const html = buildDocumentShell({ ...parsed, subtitle: item.subtitle });

      const page = await browser.newPage();
      await page.setContent(html, { waitUntil: 'load' });
      await page.pdf({
        path: pdfPath,
        format: 'A4',
        printBackground: true,
        displayHeaderFooter: true,
        margin: { top: '20mm', bottom: '18mm', left: '14mm', right: '14mm' },
        headerTemplate: `<div style="width:100%;font-size:7.5pt;color:#64748b;padding:0 14mm;display:flex;justify-content:space-between;font-family:Arial,sans-serif;"><span>SKAVIA V1.0.0 Documentation</span><span>${esc(item.pdf.replace('.pdf', ''))}</span></div>`,
        footerTemplate: `<div style="width:100%;font-size:7.5pt;color:#64748b;padding:0 14mm;display:flex;justify-content:space-between;font-family:Arial,sans-serif;"><span>Clean-Slate Production Release Candidate · Proprietary</span><span>Page <span class="pageNumber"></span> of <span class="totalPages"></span></span></div>`,
      });
      await page.close();
      const sizeKb = Math.round(fs.statSync(pdfPath).size / 1024);
      console.log(`Generated ${item.pdf} (${sizeKb} KB)`);
    }
  } finally {
    await browser.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
