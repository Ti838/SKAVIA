/** The shared look of every mail. */

export function escapeHtml(value: string): string {
  return value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');
}

export function buildBrandedServiceHtml(params: {
  accentHex?: string;
  eyebrow: string;
  heading: string;
  recipientName: string;
  lead: string;
  rows: Array<{ label: string; value: string }>;
  footerNote?: string;
}): string {
  const accent = params.accentHex ?? '#0134AB';
  const rowsHtml = params.rows
    .map(
      (r) =>
        `<div><strong>${escapeHtml(r.label)}:</strong> ${escapeHtml(r.value)}</div>`
    )
    .join('\n          ');
  const footer = params.footerNote
    ? `<p style="font-size: 12px; color: #64748b; margin-top: 18px;">${escapeHtml(params.footerNote)}</p>`
    : '';
  return `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 580px; margin: 0 auto; border: 1px solid #e2e8f0; border-radius: 12px; overflow: hidden;">
      <div style="background: ${escapeHtml(accent)}; color: #ffffff; padding: 20px 24px;">
        <p style="margin: 0; font-size: 11px; letter-spacing: 0.08em; text-transform: uppercase; opacity: 0.88;">${escapeHtml(params.eyebrow)}</p>
        <h1 style="margin: 6px 0 0; font-size: 19px;">${escapeHtml(params.heading)}</h1>
      </div>
      <div style="padding: 24px; color: #0f172a; line-height: 1.6;">
        <p style="margin-top: 0;">Hello <strong>${escapeHtml(params.recipientName)}</strong>,</p>
        <p>${escapeHtml(params.lead)}</p>
        <div style="background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 8px; padding: 14px 16px; margin: 16px 0; font-size: 13px;">
          ${rowsHtml}
        </div>
        ${footer}
      </div>
    </div>
  `;
}
