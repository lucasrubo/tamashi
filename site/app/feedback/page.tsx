import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import { cookies } from 'next/headers';
import { fetchBoard, isVoterId, VOTER_COOKIE } from '@/lib/feedback';
import { FeedbackBoard } from '@/components/FeedbackBoard';

export const metadata: Metadata = pageMeta('/feedback');

export default async function FeedbackPage() {
  const voter = (await cookies()).get(VOTER_COOKIE)?.value;
  const items = await fetchBoard(isVoterId(voter) ? voter : null);

  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">Feedback</h1>
      <p className="mt-4 max-w-text text-lead text-muted">
        O que a comunidade pediu e em que pé está. Curta o que você também quer ver no Tamashi: o mais votado sobe na fila.
        Para mandar o seu, abra a Config do app e vá em Feedback.
      </p>

      {items === null ? (
        <p role="status" className="mt-block max-w-text border-t border-line pt-8 text-muted">
          Não deu para carregar o mural agora. Volta daqui a pouco.
        </p>
      ) : items.length === 0 ? (
        <p className="mt-block max-w-text border-t border-line pt-8 text-muted">
          Ainda não tem nada no mural. Os primeiros pedidos aparecem aqui em breve.
        </p>
      ) : (
        <FeedbackBoard items={items} />
      )}
    </div>
  );
}
