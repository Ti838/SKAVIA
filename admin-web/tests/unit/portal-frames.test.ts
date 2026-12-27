import fs from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';

const APP = path.resolve(__dirname, '../../src/app/(staff-portal)');

describe('portal frames', () => {
  it('does not put the admin frame of the HR page inside the padded staff frame', () => {
    expect(fs.existsSync(path.join(APP, 'layout.tsx'))).toBe(false);
    expect(fs.readFileSync(path.join(APP, 'staff/layout.tsx'), 'utf8')).toContain('max-w-7xl');
    expect(fs.readFileSync(path.join(APP, 'hr/page.tsx'), 'utf8')).toContain('<AdminShell>');
  });
});
