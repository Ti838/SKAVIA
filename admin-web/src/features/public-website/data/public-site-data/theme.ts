export interface PublicThemeTokens {
  dark: boolean;
  railBorder: string;
  surfaceBg: string;
  cardBg: string;
  subtleCardBg: string;
  textPrimary: string;
  textSecondary: string;
  textMuted: string;
  hairlineBg: string;
}

export function getPublicThemeTokens(dark: boolean): PublicThemeTokens {
  return {
    dark,
    railBorder: 'border-transparent',
    surfaceBg: 'bg-[var(--bg-surface-subtle)]',
    cardBg: 'bg-[var(--bg-surface)]',
    subtleCardBg: 'bg-[var(--bg-surface-subtle)]',
    textPrimary: 'text-[var(--text-primary)]',
    textSecondary: 'text-[var(--text-secondary)]',
    textMuted: 'text-slate-500',
    hairlineBg: dark ? 'bg-white/[0.1]' : 'bg-slate-200',
  };
}
