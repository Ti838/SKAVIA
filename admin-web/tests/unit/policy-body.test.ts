import * as React from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import { describe, expect, it } from 'vitest';
import { PolicyBody } from '@/features/legal/PolicyBody';

(globalThis as { React?: typeof React }).React = React;
const render = (markdown: string) =>
  renderToStaticMarkup(React.createElement(PolicyBody, { markdown }));

describe('PolicyBody', () => {
  it('shows headings, lists and links instead of Markdown signs', () => {
    const html = render(
      '# Terms (v1)\r\n\r\nWelcome\nto **SKAVIA**.\r\n\r\n## 1. Scope\n- First\n- Second\n\nSee https://skavia-bd.vercel.app/contact.'
    );
    expect(html).not.toMatch(/#|\*\*|Terms \(v1\)/);
    expect(html).toContain('Welcome to <strong>SKAVIA</strong>.');
    expect(html).toMatch(/<h2[^>]*>1\. Scope<\/h2>/);
    expect(html).toContain('<li>First</li><li>Second</li>');
    expect(html).toMatch(/href="https:\/\/skavia-bd\.vercel\.app\/contact"[^>]*>[^<]+<\/a>\./);
  });

  it('keeps separate lists apart and never drops text', () => {
    const html = render('Intro\n1. One\n2. Two\n- Dot\ncontinued\n### Sub');
    expect(html).toContain('<p>Intro</p>');
    expect(html).toMatch(/<ol[^>]*><li>One<\/li><li>Two<\/li><\/ol>/);
    expect(html).toContain('<li>Dot continued</li>');
    expect(html).toMatch(/<h3[^>]*>Sub<\/h3>/);
  });

  it('treats HTML in a policy as text', () => {
    expect(render('<script>alert(1)</script>')).not.toContain('<script>');
  });
});
