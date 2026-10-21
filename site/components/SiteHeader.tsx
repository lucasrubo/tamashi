'use client';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useLayoutEffect, useRef, useState } from 'react';
import { motion } from 'motion/react';
import { FRAME, ISLAND, SPRING } from '@/lib/tokens';
import { useReducedMotionSafe } from '@/lib/useReducedMotionSafe';
import { useMe, type Me } from '@/lib/auth/useMe';
import { useLang } from '@/lib/i18n-client';
import { localized, splitLang, withLang, type Lang } from '@/lib/i18n';
import { NAV_ICONS } from './NavIcons';
import { LangSwitch } from './LangSwitch';
import { Soul } from './Soul';

const NAV = [
  { href: '/recursos', label: { pt: 'Recursos', en: 'Features' } },
  { href: '/atalhos', label: { pt: 'Atalhos', en: 'Shortcuts' } },
  { href: '/versoes', label: { pt: 'Versões', en: 'Releases' } },
  { href: '/feedback', label: { pt: 'Feedback', en: 'Feedback' } },
] as const;

const TXT = localized({
  pt: { home: 'Tamashi, página inicial', nav: 'Principal', account: 'Minha conta', join: 'Entrar na lista', joinLong: 'Entrar na lista de espera' },
  en: { home: 'Tamashi, home page', nav: 'Main', account: 'My account', join: 'Join the waitlist', joinLong: 'Join the waitlist' },
});

const { thickness: T, radius: R, fillet: S, islandRadius: IR } = FRAME;

// bottom: a ilha do menu no celular, encaixada na borda de baixo (yt = topo dela).
type Box = { w: number; h: number; top?: { x0: number; x1: number; yb: number }; bottom?: { x0: number; x1: number; yt: number } };

// O encaixe de baixo é o de cima girado 180°: percorrido da direita para a esquerda.
function bottomNotch(h: number, b: NonNullable<Box['bottom']>) {
  const r = Math.min(IR, h - T - S - b.yt);
  const y = h - T;
  return [
    `H${b.x1 + S}`, `A${S},${S} 0 0 1 ${b.x1},${y - S}`,
    `V${b.yt + r}`, `A${r},${r} 0 0 0 ${b.x1 - r},${b.yt}`,
    `H${b.x0 + r}`, `A${r},${r} 0 0 0 ${b.x0},${b.yt + r}`,
    `V${y - S}`, `A${S},${S} 0 0 1 ${b.x0 - S},${y}`,
  ];
}

// O buraco da moldura com o encaixe da ilha no topo, como no shader do app:
// curvas côncavas ligando a moldura à ilha e cantos arredondados embaixo dela.
function topNotch({ x0, x1, yb }: NonNullable<Box['top']>) {
  const r = Math.min(IR, (yb - T - S));
  return [
    `H${x0 - S}`, `A${S},${S} 0 0 1 ${x0},${T + S}`,
    `V${yb - r}`, `A${r},${r} 0 0 0 ${x0 + r},${yb}`,
    `H${x1 - r}`, `A${r},${r} 0 0 0 ${x1},${yb - r}`,
    `V${T + S}`, `A${S},${S} 0 0 1 ${x1 + S},${T}`,
  ];
}

function holePath({ w, h, top, bottom }: Box) {
  return [
    `M${T + R},${T}`,
    ...(top ? topNotch(top) : []),
    `H${w - T - R}`, `A${R},${R} 0 0 1 ${w - T},${T + R}`,
    `V${h - T - R}`, `A${R},${R} 0 0 1 ${w - T - R},${h - T}`,
    ...(bottom ? bottomNotch(h, bottom) : []),
    `H${T + R}`, `A${R},${R} 0 0 1 ${T},${h - T - R}`,
    `V${T + R}`, `A${R},${R} 0 0 1 ${T + R},${T}`,
    'Z',
  ].join(' ');
}

// A ilha nasce recolhida e abre na mola do app; as abas entram em cascata
// (contentDelayMs 60, contentStaggerMs 40, contentFadeMs 160 em config/tokens.json).
const FADE = (i: number) => ({ delay: 0.06 + i * 0.04, duration: 0.16 });

export function SiteHeader() {
  const island = useRef<HTMLElement>(null);
  const dock = useRef<HTMLElement>(null);
  const content = useRef<HTMLDivElement>(null);
  const [box, setBox] = useState<Box | null>(null);
  const [size, setSize] = useState<{ w: number; h: number } | null>(null);
  const lang = useLang();
  const t = TXT[lang];
  // O menu compara pelo caminho sem o /en.
  const pathname = splitLang(usePathname()).path;
  const reduced = useReducedMotionSafe();
  const me = useMe();

  // Tamanho final da ilha, pelo conteúdo; é ele que reserva o espaço da página.
  useLayoutEffect(() => {
    const el = content.current;
    if (!el) return;
    const measure = () => {
      const s = { w: el.offsetWidth, h: el.offsetHeight + T };
      setSize(s);
      // No celular a ilha de cima some (o menu fica embaixo): a página começa na moldura.
      const shown = !!island.current && getComputedStyle(island.current).display !== 'none';
      document.documentElement.style.setProperty('--island-bottom', `${shown ? s.h : T}px`);
    };
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    window.addEventListener('resize', measure);
    return () => { ro.disconnect(); window.removeEventListener('resize', measure); };
  }, []);

  // A moldura acompanha a ilha quadro a quadro enquanto a mola anda.
  useLayoutEffect(() => {
    const el = island.current;
    if (!el) return;
    const measure = () => {
      const r = getComputedStyle(el).display !== 'none' ? el.getBoundingClientRect() : null;
      const d = dock.current?.getBoundingClientRect();
      const bottom = d && d.width > 0 ? { x0: d.left, x1: d.right, yt: d.top } : undefined;
      document.documentElement.style.setProperty('--dock-height', `${bottom ? window.innerHeight - bottom.yt : 0}px`);
      setBox({ w: window.innerWidth, h: window.innerHeight, top: r ? { x0: r.left, x1: r.right, yb: r.bottom } : undefined, bottom });
    };
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    if (dock.current) ro.observe(dock.current);
    window.addEventListener('resize', measure);
    return () => { ro.disconnect(); window.removeEventListener('resize', measure); };
  }, []);

  const hole = box && holePath(box);
  const at = (i: number) => (reduced ? { duration: 0 } : FADE(i));

  return (
    <>
      {box && hole && (
        <svg aria-hidden className="pointer-events-none fixed inset-0 z-40" width={box.w} height={box.h}>
          <path d={`M0,0 H${box.w} V${box.h} H0 Z ${hole}`} fillRule="evenodd" className="fill-frame" />
          <path d={hole} fill="none" strokeWidth={2} className="stroke-frame-edge" />
        </svg>
      )}
      <motion.header
        ref={island}
        initial={{ width: ISLAND.collapsed.w, height: ISLAND.collapsed.h + T }}
        animate={size ? { width: size.w, height: size.h } : undefined}
        transition={reduced ? { duration: 0 } : SPRING}
        className="fixed left-1/2 top-0 z-50 hidden -translate-x-1/2 overflow-hidden bg-frame sm:block"
        style={{ borderBottomLeftRadius: IR, borderBottomRightRadius: IR }}
      >
        <div
          ref={content}
          className="absolute left-1/2 top-0 flex w-max max-w-[calc(100vw-3.5rem)] -translate-x-1/2 flex-wrap items-center justify-center gap-x-4 gap-y-1.5 px-3 py-2"
          style={{ paddingTop: T + 8 }}
        >
          <motion.div initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} transition={at(0)}>
            {/* A Tama viva, como no menu do celular. */}
            <Link href={withLang('/', lang)} aria-label={t.home} className="flex items-center px-1.5">
              <Soul budget="tiny" label="" className="h-7 w-4" />
            </Link>
          </motion.div>
          <nav aria-label={t.nav} className="hidden flex-wrap items-center justify-center gap-1.5 text-small sm:flex">
            {NAV.map((n, i) => {
              const current = pathname.startsWith(n.href);
              return (
                <motion.div key={n.href} initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} transition={at(i + 1)}>
                  <Link
                    href={withLang(n.href, lang)}
                    aria-current={current ? 'page' : undefined}
                    className={`relative block rounded-full px-2.5 py-1 sm:px-3 transition-colors ${current ? 'font-semibold text-accent' : 'text-muted hover:bg-fg/6 hover:text-fg'}`}
                  >
                    {current && (
                      <motion.span
                        layoutId="aba-atual"
                        transition={reduced ? { duration: 0 } : SPRING}
                        className="absolute inset-0 -z-10 rounded-full bg-accent/18"
                      />
                    )}
                    {n.label[lang]}
                  </Link>
                </motion.div>
              );
            })}
            <motion.div initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} transition={at(NAV.length + 1)}>
              {me ? (
                <Link href={withLang('/conta', lang)} aria-label={t.account} className="ml-1.5 block size-7 overflow-hidden rounded-full ring-1 ring-line">
                  {me.avatar_url
                    // Fotos vêm de domínios variados (Google, Discord, upload): <img> em vez de next/image.
                    // eslint-disable-next-line @next/next/no-img-element
                    ? <img src={me.avatar_url} alt="" referrerPolicy="no-referrer" className="size-full object-cover" />
                    : <span className="flex size-full items-center justify-center bg-accent text-caption font-semibold text-bg">{me.username[0].toUpperCase()}</span>}
                </Link>
              ) : me === null ? (
                <Link href={withLang('/entrar', lang)} className="ml-1.5 block whitespace-nowrap rounded-full bg-accent px-3 py-1 font-medium text-bg">{t.join}</Link>
              ) : (
                // Ainda não se sabe quem é: espaço do avatar vazio, sem piscar "Entrar".
                <span aria-hidden className="ml-1.5 block size-7" />
              )}
            </motion.div>
            <motion.div initial={{ opacity: 0, y: -6 }} animate={{ opacity: 1, y: 0 }} transition={at(NAV.length + 2)}>
              <LangSwitch className="block rounded-full px-2 py-1 text-caption font-medium text-muted transition-colors hover:bg-fg/6 hover:text-fg" />
            </motion.div>
          </nav>
        </div>
      </motion.header>
      <MobileDock ref={dock} pathname={pathname} reduced={reduced} me={me} lang={lang} />
    </>
  );
}

// Celular: o menu vira uma ilha encaixada embaixo, só com ícones, e a Tama
// num círculo branco no meio leva para a lista de espera.
const DOCK_LEFT = NAV.slice(0, 2);
const DOCK_RIGHT = NAV.slice(2);

function MobileDock({ ref, pathname, reduced, me, lang }: { ref: React.Ref<HTMLElement>; pathname: string; reduced: boolean; me: Me | null | undefined; lang: Lang }) {
  const t = TXT[lang];
  const item = (n: (typeof NAV)[number]) => {
    const current = pathname.startsWith(n.href);
    return (
      <Link
        key={n.href}
        href={withLang(n.href, lang)}
        aria-label={n.label[lang]}
        title={n.label[lang]}
        aria-current={current ? 'page' : undefined}
        className={`relative flex size-11 items-center justify-center rounded-full transition-colors ${current ? 'text-accent' : 'text-muted active:text-fg'}`}
      >
        {current && (
          <motion.span layoutId="aba-dock" transition={reduced ? { duration: 0 } : SPRING} className="absolute inset-0 -z-10 rounded-full bg-accent/18" />
        )}
        {NAV_ICONS[n.href]}
      </Link>
    );
  };
  return (
    <nav
      ref={ref}
      aria-label={t.nav}
      className="fixed bottom-0 left-1/2 z-50 flex -translate-x-1/2 items-center gap-1.5 bg-frame px-3 pt-2 sm:hidden"
      style={{ borderTopLeftRadius: IR, borderTopRightRadius: IR, paddingBottom: `calc(${T + 6}px + env(safe-area-inset-bottom))` }}
    >
      {DOCK_LEFT.map(item)}
      <Link
        href={withLang(me ? '/conta' : '/entrar', lang)}
        aria-label={me ? t.account : t.joinLong}
        title={me ? t.account : t.joinLong}
        className="relative mx-1 -mt-7 flex size-15 items-center justify-center overflow-hidden rounded-full bg-fg shadow-island ring-6 ring-frame transition-transform active:scale-95"
      >
        {/* A Tama é clara: invertida (e girada de volta no matiz) ela fica escura no círculo branco. */}
        <Soul budget="tiny" label="" className="h-12 w-7 [filter:invert(1)_hue-rotate(180deg)_saturate(1.6)]" />
      </Link>
      {DOCK_RIGHT.map(item)}
    </nav>
  );
}
