'use client';
import { useEffect, useSyncExternalStore } from 'react';
import { THEMES, DEFAULT_THEME, type ThemeName } from '@/lib/tokens';

const KEY = 'tamashi-theme';
const listeners = new Set<() => void>();
let chosen: ThemeName | null = null;

function subscribe(onChange: () => void) {
  listeners.add(onChange);
  return () => { listeners.delete(onChange); };
}

function readTheme(): ThemeName {
  if (chosen) return chosen;
  try {
    const saved = localStorage.getItem(KEY);
    if (saved && saved in THEMES) return saved as ThemeName;
  } catch {}
  return DEFAULT_THEME;
}

function chooseTheme(name: ThemeName) {
  chosen = name;
  try { localStorage.setItem(KEY, name); } catch {}
  listeners.forEach((l) => l());
}

export function ThemePicker() {
  const theme = useSyncExternalStore(subscribe, readTheme, () => DEFAULT_THEME);

  useEffect(() => {
    document.documentElement.dataset.theme = theme;
  }, [theme]);

  return (
    <fieldset className="flex items-center gap-2">
      <legend className="sr-only">Tema de cor</legend>
      {(Object.keys(THEMES) as ThemeName[]).map((name) => (
        <label key={name} className="flex cursor-pointer">
          <input
            type="radio" name="tema" value={name} aria-label={name}
            checked={theme === name} onChange={() => chooseTheme(name)}
            className="peer sr-only"
          />
          <span
            className="size-4 rounded-full opacity-70 transition-transform peer-checked:scale-125 peer-checked:opacity-100 peer-checked:ring-2 peer-checked:ring-fg/60 peer-focus-visible:outline-2 peer-focus-visible:outline-offset-3 peer-focus-visible:outline-accent hover:opacity-100"
            style={{ background: THEMES[name] }}
          />
        </label>
      ))}
    </fieldset>
  );
}
