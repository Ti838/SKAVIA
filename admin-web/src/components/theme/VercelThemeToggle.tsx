'use client';

import { Laptop, Moon, Sun } from 'lucide-react';

export type ThemeMode = 'system' | 'light' | 'dark';

interface VercelThemeToggleProps {
  themeMode: ThemeMode;
  onSelectTheme: (mode: ThemeMode) => void;
  labels?: Record<ThemeMode, string>;
  compact?: boolean;
  className?: string;
}

/**
 * High-fidelity, Vercel-inspired segmented 3-state theme control.
 * Renders System, Light, and Dark options in a sleek sub-pixel segmented pill.
 */
export function VercelThemeToggle({
  themeMode,
  onSelectTheme,
  labels,
  compact = false,
  className = '',
}: VercelThemeToggleProps) {
  const options: Array<{ mode: ThemeMode; label: string; icon: typeof Laptop }> = [
    { mode: 'system', label: labels?.system ?? 'System', icon: Laptop },
    { mode: 'light', label: labels?.light ?? 'Light', icon: Sun },
    { mode: 'dark', label: labels?.dark ?? 'Dark', icon: Moon },
  ];

  return (
    <div
      role="radiogroup"
      aria-label="Select display theme"
      className={`inline-flex items-center p-0.5 rounded-full border backdrop-blur-md transition-colors ${className}`.trim()}
      style={{ backgroundColor: 'var(--bg-surface-subtle)', borderColor: 'var(--border-subtle)' }}
    >
      {options.map(({ mode, label, icon: Icon }) => {
        const isSelected = themeMode === mode;
        return (
          <button
            key={mode}
            type="button"
            role="radio"
            aria-checked={isSelected}
            aria-label={label}
            onClick={() => onSelectTheme(mode)}
            title={labels ? label : `Select ${label} theme`}
            className={`relative flex items-center justify-center gap-1.5 px-2.5 py-1 text-xs font-medium rounded-full transition-all duration-150 select-none ${
              isSelected ? 'shadow-xs' : 'hover:opacity-80'
            }`}
            style={
              isSelected
                ? { backgroundColor: 'var(--bg-surface)', color: 'var(--text-primary)' }
                : { color: 'var(--text-muted)' }
            }
          >
            <Icon className="h-3.5 w-3.5 shrink-0" />
            {!compact && (
              <span className="text-[11px] font-mono tracking-tight hidden sm:inline">
                {label}
              </span>
            )}
          </button>
        );
      })}
    </div>
  );
}
