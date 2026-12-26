import { defineConfig } from 'vitest/config';
import path from 'node:path';

export default defineConfig({
  // Next.js compiles JSX itself, so tsconfig keeps it as is; the tests need it compiled.
  oxc: { jsx: { runtime: 'automatic' } },
  test: {
    environment: 'node',
    globals: true,
    include: ['tests/unit/**/*.test.ts', 'tests/integration/**/*.test.ts'],
  },
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
});

