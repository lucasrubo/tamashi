import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import { cookies } from 'next/headers';
import { fetchBoard, isVoterId, VOTER_COOKIE } from '@/lib/feedback';
import { FeedbackBoard } from '@/components/FeedbackBoard';
import { localized } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export async function generateMetadata(): Promise<Metadata> {
  return pageMeta('/feedback', await getLang());
}

// Os pedidos do mural ficam como foram escritos (em pt-BR).
const T = localized({
  pt: {
    lead: 'O que a comunidade pediu e em que pé está. Curta o que você também quer ver no Tamashi: o mais votado sobe na fila. Para mandar o seu, abra a Config do app e vá em Feedback.',
    error: 'Não deu para carregar o mural agora. Volta daqui a pouco.',
    empty: 'Ainda não tem nada no mural. Os primeiros pedidos aparecem aqui em breve.',
  },
  en: {
    lead: 'What the community has asked for and where it stands. Upvote what you\u2019d also like to see in Tamashi: the most voted moves up the queue. To send yours, open Settings in the app and go to Feedback. Posts are mostly in Portuguese.',
    error: 'Couldn\u2019t load the board right now. Try again in a bit.',
    empty: 'Nothing on the board yet. The first requests will show up here soon.',
  },
});

export default async function FeedbackPage() {
  const t = T[await getLang()];
  const voter = (await cookies()).get(VOTER_COOKIE)?.value;
  const items = await fetchBoard(isVoterId(voter) ? voter : null);

  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">Feedback</h1>
      <p className="mt-4 max-w-text text-lead text-muted">
        {t.lead}
      </p>

      {items === null ? (
        <p role="status" className="mt-block max-w-text border-t border-line pt-8 text-muted">
          {t.error}
        </p>
      ) : items.length === 0 ? (
        <p className="mt-block max-w-text border-t border-line pt-8 text-muted">
          {t.empty}
        </p>
      ) : (
        <FeedbackBoard items={items} />
      )}
    </div>
  );
}
