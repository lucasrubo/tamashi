'use client';
import { useEffect, useState } from 'react';
import { THEMES, DEFAULT_THEME, type ThemeName } from '@/lib/tokens';

const KEY = 'tamashi-theme';

export function ThemePicker() {
  const [theme, setTheme] = useState<ThemeName>(DEFAULT_THEME);

  useEffect(() => {
    try {
      const saved = localStorage.getItem(KEY) as ThemeName | null;
      if (saved && saved in THEMES) setTheme(saved);
    } catch {}
  }, []);

  useEffect(() => {
    document.documentElement.dataset.theme = theme;
    try { localStorage.setItem(KEY, theme); } catch {}
  }, [theme]);

  return (
    <div className="flex items-center gap-1.5" role="radiogroup" aria-label="Tema de cor">
      {(Object.keys(THEMES) as ThemeName[]).map((name) => (
        <button
          key={name}
          role="radio"
          aria-checked={theme === name}
          aria-label={name}
          onClick={() => setTheme(name)}
          className={`size-4 rounded-full transition-transform ${theme === name ? 'scale-125 ring-2 ring-fg/60' : 'opacity-70 hover:opacity-100'}`}
          style={{ background: THEMES[name] }}
        />
      ))}
    </div>
  );
}
