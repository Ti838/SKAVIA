import { Fragment, type ReactNode } from 'react';

/** Bold text and web links. Everything else stays plain text, never HTML. */
function inline(text: string): ReactNode[] {
  return text.split(/(\*\*[^*]+\*\*|https?:\/\/[^\s)]+[^\s).,;])/g).map((part, i) => {
    if (part.startsWith('**') && part.endsWith('**') && part.length > 4) {
      return <strong key={i}>{part.slice(2, -2)}</strong>;
    }
    if (/^https?:\/\//.test(part)) {
      return (
        <a key={i} href={part} className="break-words text-[var(--brand-primary)] underline">
          {part}
        </a>
      );
    }
    return <Fragment key={i}>{part}</Fragment>;
  });
}

/** Shows a policy written in simple Markdown: headings, lists and paragraphs. */
export function PolicyBody({ markdown }: { markdown: string }) {
  const blocks: ReactNode[] = [];
  let items: string[] = [];
  let ordered = false;
  let paragraph: string[] = [];

  const flush = () => {
    if (items.length > 0) {
      const List = ordered ? 'ol' : 'ul';
      blocks.push(
        <List key={blocks.length} className={`${ordered ? 'list-decimal' : 'list-disc'} space-y-2 pl-6`}>
          {items.map((item, i) => (
            <li key={i}>{inline(item)}</li>
          ))}
        </List>
      );
      items = [];
    }
    if (paragraph.length > 0) {
      blocks.push(<p key={blocks.length}>{inline(paragraph.join(' '))}</p>);
      paragraph = [];
    }
  };

  let first = true;
  for (const raw of markdown.replace(/\r\n/g, '\n').split('\n')) {
    const line = raw.trim();
    const heading = /^(#{1,6})\s+(.*)$/.exec(line);
    const bullet = /^[-*]\s+(.*)$/.exec(line);
    const numbered = /^\d+[.)]\s+(.*)$/.exec(line);
    if (line === '' || /^-{3,}$/.test(line)) {
      flush();
    } else if (heading) {
      flush();
      // The page already shows the title above the policy.
      if (!(first && heading[1] === '#')) {
        const Heading = heading[1]!.length <= 2 ? 'h2' : 'h3';
        blocks.push(
          <Heading key={blocks.length} className={`${Heading === 'h2' ? 'text-xl' : 'text-base'} pt-4 font-bold`}>
            {inline(heading[2]!)}
          </Heading>
        );
      }
    } else if (bullet || numbered) {
      if (paragraph.length > 0 || (items.length > 0 && ordered !== Boolean(numbered))) flush();
      ordered = Boolean(numbered);
      items.push((bullet ?? numbered)![1]!);
    } else if (items.length > 0) {
      items[items.length - 1] += ` ${line}`;
    } else {
      paragraph.push(line);
    }
    if (line !== '') first = false;
  }
  flush();

  return (
    <div className="mt-8 space-y-4 text-base leading-7" style={{ color: 'var(--text-primary)' }}>
      {blocks}
    </div>
  );
}
