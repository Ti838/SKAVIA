import { describe, expect, it } from 'vitest';
import fs from 'node:fs';
import path from 'node:path';

function collectFiles(dir: string): string[] {
  const entries = fs.readdirSync(dir, { withFileTypes: true });
  const files: string[] = [];
  for (const entry of entries) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      files.push(...collectFiles(fullPath));
    } else if (entry.isFile() && /\.(ts|tsx)$/.test(entry.name)) {
      files.push(fullPath);
    }
  }
  return files;
}

describe('Zero AI on Website & Admin Web policy', () => {
  const srcRoot = path.resolve(__dirname, '../../src');

  it('removes AiCopilotDrawer and /api/admin/ai route completely', () => {
    expect(fs.existsSync(path.join(srcRoot, 'components/shell/AiCopilotDrawer.tsx'))).toBe(false);
    expect(fs.existsSync(path.join(srcRoot, 'app/api/admin/ai/route.ts'))).toBe(false);
  });

  it('ensures no Web UI file renders an AI Copilot drawer, floating AI button, or AI navigation', () => {
    const files = collectFiles(srcRoot);
    const forbiddenPatterns = [
      /AiCopilotDrawer/,
      /\/api\/admin\/ai/,
      /SKAVIA AI Copilot/i,
      /Open SKAVIA AI/i,
      /Ask SKAVIA AI/i,
    ];
    for (const file of files) {
      const content = fs.readFileSync(file, 'utf8');
      for (const pattern of forbiddenPatterns) {
        expect(content, `${path.relative(srcRoot, file)} matched ${pattern}`).not.toMatch(pattern);
      }
    }
  });
});