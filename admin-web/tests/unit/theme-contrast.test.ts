import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const css = readFileSync(path.resolve(__dirname, '../../src/app/globals.css'), 'utf8');

function colours(selector: string): Record<string, string> {
  const block = css.slice(css.indexOf(selector)).split('}')[0]!;
  return Object.fromEntries([...block.matchAll(/--([\w-]+):\s*(#[0-9A-F]{6});/gi)].map((m) => [m[1]!, m[2]!]));
}

function luminance(hex: string): number {
  const [r, g, b] = [1, 3, 5].map((i) => {
    const s = parseInt(hex.slice(i, i + 2), 16) / 255;
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r! + 0.7152 * g! + 0.0722 * b!;
}

function contrast(a: string, b: string): number {
  const [low, high] = [luminance(a), luminance(b)].sort((x, y) => x - y);
  return (high! + 0.05) / (low! + 0.05);
}

describe.each([
  ['light', colours(':root {')],
  ['dark', colours('[data-theme="dark"], .dark {')],
])('text is readable in the %s theme', (_, c) => {
  it.each([
    ['text-primary', 'bg-surface', 7],
    ['text-secondary', 'bg-surface', 4.5],
    ['text-muted', 'bg-surface', 4.5],
    ['brand-primary', 'bg-surface', 4.5],
    ['on-brand-primary', 'brand-primary', 4.5],
  ])('%s on %s', (text, surface, needed) => {
    expect(contrast(c[text]!, c[surface]!)).toBeGreaterThanOrEqual(needed);
  });
});
