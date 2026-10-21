'use client';

import { useRef, useState, useTransition } from 'react';
import { useRouter } from 'next/navigation';
import { adicionarMidia, descartarEnvio, editarMidia, limparSoltos, moverMidia, prepararEnvio, removerMidia } from '@/app/admin/versoes/actions';
import { LEGENDA_MAX, MIDIA_TIPOS, midiaErro } from '@/lib/admin/midia';

type Aviso = { ok: boolean; message: string } | null;

const campo = 'rounded-key border border-line bg-bg px-3 py-2 text-small';
const botao = 'rounded-full border border-line px-3 py-1 text-small font-medium hover:border-accent disabled:opacity-60';

// Qual item das notas a mídia mostra (opcional).
function SeletorItem({ notas, valor, onChange, name }: { notas: string[]; valor: number | null; onChange: (v: number | null) => void; name: string }) {
  return (
    <select name={name} value={valor ?? ''} onChange={(e) => onChange(e.target.value ? Number(e.target.value) : null)}
      className={`${campo} min-w-0`} aria-label="Item das notas">
      <option value="">Nenhum item</option>
      {notas.map((n, i) => (
        <option key={i} value={i + 1}>{`${i + 1}. ${n.length > 60 ? `${n.slice(0, 60)}…` : n}`}</option>
      ))}
    </select>
  );
}

// O arquivo vai do navegador direto ao Storage por um link assinado; depois a
// ação liga ele à release.
export function EnviarMidia({ releaseId, notas }: { releaseId: number; notas: string[] }) {
  const router = useRouter();
  const form = useRef<HTMLFormElement>(null);
  const [item, setItem] = useState<number | null>(null);
  const [legenda, setLegenda] = useState('');
  const [etapa, setEtapa] = useState('');
  const [aviso, setAviso] = useState<Aviso>(null);

  async function enviar(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const arquivo = new FormData(e.currentTarget).get('arquivo');
    if (!(arquivo instanceof File)) return setAviso({ ok: false, message: 'Escolha um arquivo.' });
    const erro = midiaErro(arquivo);
    if (erro) return setAviso({ ok: false, message: erro });

    setAviso(null);
    let enviado = '';
    try {
      setEtapa('Preparando…');
      const envio = await prepararEnvio(releaseId, arquivo.type, arquivo.size);
      if (!envio.ok) return setAviso(envio);

      setEtapa('Enviando…');
      enviado = envio.caminho;
      const res = await fetch(envio.url, {
        method: 'PUT',
        headers: { apikey: envio.chave, 'content-type': arquivo.type, 'cache-control': 'max-age=31536000', 'x-upsert': 'false' },
        body: arquivo,
      });
      if (!res.ok) {
        enviado = '';
        return setAviso({ ok: false, message: 'O Storage recusou o arquivo.' });
      }

      setEtapa('Salvando…');
      const r = await adicionarMidia(releaseId, envio.caminho, legenda, item);
      enviado = '';
      setAviso(r);
      if (r.ok) {
        form.current?.reset();
        setLegenda('');
        setItem(null);
        router.refresh();
      }
    } catch {
      setAviso({ ok: false, message: 'Não deu para enviar agora.' });
      // O arquivo pode ter chegado sem ser ligado à release: tenta tirar.
      if (enviado) descartarEnvio(releaseId, enviado).catch(() => {});
    } finally {
      setEtapa('');
    }
  }

  return (
    <form ref={form} onSubmit={enviar} className="flex flex-col gap-3 rounded-tile border border-line p-4">
      <h3 className="text-small font-medium">Adicionar imagem ou vídeo</h3>
      <input type="file" name="arquivo" required accept={Object.keys(MIDIA_TIPOS).join(',')}
        className="text-small file:mr-3 file:rounded-full file:border file:border-line file:bg-transparent file:px-3 file:py-1 file:text-fg" />
      <div className="grid gap-3 sm:grid-cols-[1fr_16rem]">
        <input type="text" value={legenda} onChange={(e) => setLegenda(e.target.value)} maxLength={LEGENDA_MAX}
          placeholder="Legenda (opcional)" aria-label="Legenda" className={campo} />
        <SeletorItem name="item" notas={notas} valor={item} onChange={setItem} />
      </div>
      <div className="flex items-center gap-3">
        <button type="submit" disabled={!!etapa} className="rounded-full bg-accent px-4 py-1.5 text-small font-medium text-bg disabled:opacity-60">
          {etapa || 'Enviar'}
        </button>
        <span className="text-caption text-muted">PNG, JPG, WebP, GIF, MP4 ou WebM, até 50 MB.</span>
        {aviso && <span role={aviso.ok ? 'status' : 'alert'} className={`text-small ${aviso.ok ? 'text-muted' : 'text-danger'}`}>{aviso.message}</span>}
      </div>
    </form>
  );
}

// Apaga os arquivos da pasta da release que não estão ligados a nenhuma mídia.
export function LimparSoltos({ releaseId }: { releaseId: number }) {
  const [aviso, setAviso] = useState<Aviso>(null);
  const [pending, startTransition] = useTransition();
  return (
    <span className="inline-flex flex-wrap items-center gap-2">
      <button type="button" disabled={pending} className={botao}
        onClick={() => startTransition(async () => {
          try {
            setAviso(await limparSoltos(releaseId));
          } catch {
            setAviso({ ok: false, message: 'Não deu para limpar agora.' });
          }
        })}>
        {pending ? 'Limpando…' : 'Limpar arquivos soltos'}
      </button>
      {aviso && <span role={aviso.ok ? 'status' : 'alert'} className={`text-small ${aviso.ok ? 'text-muted' : 'text-danger'}`}>{aviso.message}</span>}
    </span>
  );
}

// O pai usa legenda e item na key: depois de salvar, o estado recomeça do que o banco gravou.
export function MidiaItem({ id, src, kind, legenda, item, notas, primeira, ultima }: {
  id: number; src: string; kind: 'imagem' | 'video'; legenda: string; item: number | null;
  notas: string[]; primeira: boolean; ultima: boolean;
}) {
  const router = useRouter();
  const [texto, setTexto] = useState(legenda);
  const [citado, setCitado] = useState(item);
  const [confirmando, setConfirmando] = useState(false);
  const [aviso, setAviso] = useState<Aviso>(null);
  const [pending, startTransition] = useTransition();
  const mudou = texto.trim() !== legenda || citado !== item;

  function rodar(acao: () => Promise<{ ok: boolean; message: string }>) {
    setAviso(null);
    startTransition(async () => {
      try {
        const r = await acao();
        setAviso(r.ok ? null : r);
        if (r.ok) router.refresh();
      } catch {
        setAviso({ ok: false, message: 'Não deu para salvar agora.' });
      }
    });
  }

  return (
    <li className="flex flex-col gap-3 rounded-tile border border-line p-3">
      {kind === 'video' ? (
        <video src={src} controls muted playsInline preload="metadata" className="aspect-video w-full rounded-key bg-surface object-contain" />
      ) : (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={src} alt={legenda} loading="lazy" className="aspect-video w-full rounded-key bg-surface object-contain" />
      )}
      <input type="text" value={texto} onChange={(e) => setTexto(e.target.value)} maxLength={LEGENDA_MAX}
        placeholder="Legenda" aria-label="Legenda" className={campo} />
      <SeletorItem name={`item-${id}`} notas={notas} valor={citado} onChange={setCitado} />
      <div className="flex flex-wrap items-center gap-2">
        {mudou && (
          <button type="button" disabled={pending} onClick={() => rodar(() => editarMidia(id, texto, citado))}
            className="rounded-full bg-accent px-3 py-1 text-small font-medium text-bg disabled:opacity-60">Salvar</button>
        )}
        <button type="button" disabled={pending || primeira} onClick={() => rodar(() => moverMidia(id, -1))} className={botao} aria-label="Mover para antes">↑</button>
        <button type="button" disabled={pending || ultima} onClick={() => rodar(() => moverMidia(id, 1))} className={botao} aria-label="Mover para depois">↓</button>
        <button type="button" disabled={pending}
          onClick={() => (confirmando ? rodar(() => removerMidia(id)) : setConfirmando(true))}
          onBlur={() => setConfirmando(false)}
          className={`${botao} ml-auto ${confirmando ? 'border-danger text-danger' : ''}`}>
          {confirmando ? 'Confirmar' : 'Remover'}
        </button>
      </div>
      {aviso && <span role="alert" className="text-small text-danger">{aviso.message}</span>}
    </li>
  );
}
