export function Keycap({ children, pressed }: { children: React.ReactNode; pressed: boolean }) {
  return (
    <kbd
      className={`inline-flex min-w-9 items-center justify-center rounded-lg border px-2.5 py-1.5 font-sans text-sm transition-all duration-150 ${
        pressed ? 'translate-y-0.5 border-accent bg-accent/20 text-accent shadow-none' : 'border-line bg-surface text-fg shadow-[0_3px_0_0_#26262f]'
      }`}
    >
      {children}
    </kbd>
  );
}
