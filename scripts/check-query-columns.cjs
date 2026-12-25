// Usage: node scripts/check-query-columns.cjs
// Compares columns used in .from(t).select/eq/order/insert/update with the migrations. Read-only.
const fs = require('fs'), path = require('path');
const R = path.join(__dirname, '..') + path.sep;
const walk = (d, re, o = []) => { for (const e of fs.readdirSync(d, { withFileTypes: true })) { if (/node_modules|\.next/.test(e.name)) continue; const p = path.join(d, e.name); e.isDirectory() ? walk(p, re, o) : re.test(p) && o.push(p); } return o; };
const T = {}, fns = new Set(), views = new Set();
const strip = s => s.replace(/--[^\n]*/g, '');
const splitTop = s => { const o = []; let d = 0, q = false, c = ''; for (const ch of s) { if (ch === "'") q = !q; if (!q) { if (ch === '(') d++; if (ch === ')') d--; if (ch === ',' && !d) { o.push(c); c = ''; continue; } } c += ch; } o.push(c); return o; };
for (const f of fs.readdirSync(R + 'supabase/migrations').filter(f => f.endsWith('.sql')).sort()) {
  const s = strip(fs.readFileSync(R + 'supabase/migrations/' + f, 'utf8'));
  for (const m of s.matchAll(/CREATE TABLE (?:IF NOT EXISTS )?(?:public\.)?"?(\w+)"?\s*\(/gi)) {
    let i = m.index + m[0].length, d = 1, j = i, q = false;
    while (d && j < s.length) { const c = s[j++]; if (c === "'") q = !q; if (!q) { if (c === '(') d++; if (c === ')') d--; } }
    const set = T[m[1]] ??= new Set();
    for (const c of splitTop(s.slice(i, j - 1))) { const n = c.trim().match(/^"?(\w+)"?/)?.[1]; if (n && !/^(constraint|primary|unique|foreign|check|exclude|like)$/i.test(n)) set.add(n); }
  }
  for (const m of s.matchAll(/ALTER TABLE (?:IF EXISTS )?(?:ONLY )?(?:public\.)?(\w+)([^;]*);/gi)) {
    for (const c of m[2].matchAll(/ADD COLUMN (?:IF NOT EXISTS )?"?(\w+)"?/gi)) (T[m[1]] ??= new Set()).add(c[1]);
    for (const c of m[2].matchAll(/RENAME COLUMN (\w+) TO (\w+)/gi)) { T[m[1]]?.delete(c[1]); T[m[1]]?.add(c[2]); }
  }
  for (const m of s.matchAll(/CREATE (?:OR REPLACE )?(?:MATERIALIZED )?VIEW (?:IF NOT EXISTS )?(?:public\.)?(\w+)/gi)) views.add(m[1]);
  for (const m of s.matchAll(/CREATE (?:OR REPLACE )?FUNCTION (?:public\.)?(\w+)/gi)) fns.add(m[1]);
}
const consts = {};
for (const m of fs.readFileSync(R + 'lib/core/constants/database_tables.dart', 'utf8').matchAll(/(\w+)\s*=\s*'(\w+)'/g)) consts[m[1]] = m[2];
const out = new Set(); let queries = 0;
const checkSel = (t, sel, at) => {
  if (!T[t] || views.has(t)) return;
  for (let c of splitTop(sel)) {
    c = c.trim(); if (!c || c === '*' || c.includes('$')) continue;
    const e = c.match(/^(?:\w+\s*:\s*)?(\w+)(?:!\w+)*\s*\(([\s\S]*)\)$/);
    if (e) { if (T[e[1]]) checkSel(e[1], e[2], at); continue; }
    c = c.replace(/^\w+\s*:\s*(?!:)/, '').replace(/::.*$/, '').replace(/->.*/, '').trim();
    if (/^\w+$/.test(c) && !T[t].has(c)) out.add(`${at}  ${t}.${c}`);
  }
};
for (const f of [...walk(R + 'lib', /\.dart$/), ...walk(R + 'admin-web/src', /\.tsx?$/), ...walk(R + 'supabase/functions', /\.ts$/)]) {
  const s = fs.readFileSync(f, 'utf8'), rel = path.relative(R, f);
  const line = i => rel + ':' + s.slice(0, i).split('\n').length;
  for (const m of s.matchAll(/(?<!storage\s*)\.from\(\s*(?:'(\w+)'|"(\w+)"|DatabaseTables\.(\w+))\s*,?\s*\)/g)) {
    if (/storage\s*$/.test(s.slice(Math.max(0, m.index - 12), m.index))) continue;
    const t = m[1] || m[2] || consts[m[3]]; queries++;
    if (!T[t] && !views.has(t)) { out.add(`${line(m.index)}  UNKNOWN TABLE ${t || m[3]}`); continue; }
    const rest = s.slice(m.index + m[0].length); let end = rest.search(/;|\.from\(/); if (end < 0) end = 800;
    const ch = rest.slice(0, end), at = line(m.index);
    const sel = ch.match(/^\s*(?:\.(?:insert|update|upsert)\([\s\S]*?\)\s*)?\.select\(\s*((?:(?:'[^']*'|"[^"]*"|`[^`]*`)\s*\+?\s*)+)/);
    if (sel) checkSel(t, [...sel[1].matchAll(/'([^']*)'|"([^"]*)"|`([^`]*)`/g)].map(x => x[1] ?? x[2] ?? x[3]).join(''), at);
    if (T[t] && !views.has(t)) for (const c of ch.matchAll(/\.(?:eq|neq|gt|gte|lt|lte|order|inFilter|in|isFilter|is|ilike|like|contains)\(\s*['"](\w+)['"]/g)) if (!T[t].has(c[1])) out.add(`${at}  ${t}.${c[1]} (filter)`);
  }
  for (const m of s.matchAll(/\.rpc(?:<[^>]*>)?\(\s*['"](\w+)['"]/g)) if (!fns.has(m[1])) out.add(`${line(m.index)}  UNKNOWN RPC ${m[1]}`);
}
console.log(`tables ${Object.keys(T).length}, functions ${fns.size}, queries ${queries}, mismatches ${out.size}`);
console.log([...out].join('\n'));
if (out.size) process.exit(1);
