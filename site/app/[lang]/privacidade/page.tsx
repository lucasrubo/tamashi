import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import Link from 'next/link';
import { withLang } from '@/lib/i18n';
import { getLang } from '@/lib/i18n-server';

export async function generateMetadata(): Promise<Metadata> {
  return pageMeta('/privacidade', await getLang());
}

const EMAIL = 'lucasrubo1@gmail.com';
const H2 = 'text-title font-semibold';
const SECTION = 'max-w-text border-t border-line py-8';
const LIST = 'mt-4 list-disc space-y-1.5 pl-5 marker:text-muted';
const A = 'text-accent underline underline-offset-4';

// Texto corrido com links no meio: uma versão inteira por idioma, em vez de frases soltas.
function Pt() {
  return (
    <>
      <h1 className="text-headline font-semibold tracking-tight">Privacidade</h1>
      <p className="mt-4 max-w-text text-lead text-muted">
        O que o Tamashi manda para fora do seu PC, o que fica só nele, por quanto tempo guardamos e como desligar.
      </p>

      <section className={`mt-block ${SECTION}`}>
        <h2 className={H2}>O que é coletado</h2>
        <ul className={LIST}>
          <li>
            Um ID aleatório do dispositivo, criado na primeira vez que o Tamashi abre. Ele separa um PC do outro, mas não diz
            quem você é.
          </li>
          <li>A versão do Tamashi e a do Windows.</li>
          <li>Relatórios de erro: onde o app caiu e o final do log daquele momento.</li>
          <li>
            O log do próprio app: o que ele fez e os avisos que deu. Não tem teclas digitadas, conteúdo de notificações, títulos
            de janela nem arquivos seus. Antes de enviar, a pasta e o nome do seu usuário do Windows são trocados por um texto
            genérico.
          </li>
          <li>
            O feedback que você manda pela Config, junto com o ID do dispositivo. Ele aparece no{' '}
            <Link href="/feedback" className={A}>mural público</Link>, então não escreva
            dados pessoais nele.
          </li>
          <li>Os votos no mural, ligados a um cookie anônimo do site.</li>
          <li>Visitas ao site, contadas pelo Vercel Analytics sem cookies: a página vista, de onde você veio, o país e o tipo de navegador e aparelho.</li>
          <li>O e-mail que você deixar na lista de espera, só para avisar das novidades do Tamashi.</li>
        </ul>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>O que fica só no seu PC</h2>
        <p className="mt-4">
          Para funcionar, o Tamashi escuta o teclado (os atalhos, como a tecla Windows) e lê as notificações do Windows (para
          mostrar na ilha). Nada disso sai do computador. O log e os relatórios de erro também ficam guardados no PC.
        </p>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>Onde fica e por quanto tempo</h2>
        <p className="mt-4">
          Os dados ficam guardados num servidor na nuvem, com acesso restrito. Logs e relatórios de erro são apagados depois de 90 dias. Um dispositivo que
          não aparece há 180 dias também é apagado. Feedback, votos e e-mails da lista de espera ficam até você pedir para
          apagar.
        </p>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>Como controlar</h2>
        <ul className={LIST}>
          <li>
            Para parar de enviar, desligue <strong className="font-medium">Enviar relatórios de erro</strong> em Config ›
            Sistema. Desligado, o app para de enviar erros e log.
          </li>
          <li>
            Para ver ou apagar o que já foi enviado, escreva para{' '}
            <a href={`mailto:${EMAIL}`} className={A}>{EMAIL}</a>. A gente te ajuda a achar o
            que é seu.
          </li>
        </ul>
      </section>
    </>
  );
}

function En() {
  return (
    <>
      <h1 className="text-headline font-semibold tracking-tight">Privacy</h1>
      <p className="mt-4 max-w-text text-lead text-muted">
        What Tamashi sends out of your PC, what stays only on it, how long we keep it and how to turn it off.
      </p>

      <section className={`mt-block ${SECTION}`}>
        <h2 className={H2}>What is collected</h2>
        <ul className={LIST}>
          <li>
            A random device ID, created the first time Tamashi opens. It tells one PC from another, but it doesn’t say who
            you are.
          </li>
          <li>The Tamashi version and the Windows version.</li>
          <li>Error reports: where the app crashed and the tail of the log at that moment.</li>
          <li>
            The app’s own log: what it did and the warnings it gave. It has no keystrokes, notification contents, window
            titles or files of yours. Before sending, your Windows user folder and name are replaced with generic text.
          </li>
          <li>
            The feedback you send from Settings, along with the device ID. It shows up on the{' '}
            <Link href={withLang('/feedback', 'en')} className={A}>public board</Link>, so don’t put personal data in it.
          </li>
          <li>Votes on the board, tied to an anonymous cookie from this site.</li>
          <li>Site visits, counted by Vercel Analytics without cookies: the page viewed, where you came from, the country and the type of browser and device.</li>
          <li>The email you leave on the waitlist, only to let you know about Tamashi news.</li>
        </ul>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>What stays only on your PC</h2>
        <p className="mt-4">
          To work, Tamashi listens to the keyboard (for shortcuts like the Windows key) and reads Windows notifications (to
          show them on the island). None of that leaves your computer. The log and error reports are also kept on the PC.
        </p>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>Where it’s kept and for how long</h2>
        <p className="mt-4">
          The data is stored on a cloud server with restricted access. Logs and error reports are deleted after 90 days. A
          device that hasn’t shown up for 180 days is deleted too. Feedback, votes and waitlist emails are kept until you ask
          us to delete them.
        </p>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>How to control it</h2>
        <ul className={LIST}>
          <li>
            To stop sending, turn off <strong className="font-medium">Send error reports</strong> in Settings › System.
            When it’s off, the app stops sending errors and logs.
          </li>
          <li>
            To see or delete what was already sent, write to{' '}
            <a href={`mailto:${EMAIL}`} className={A}>{EMAIL}</a>. We’ll help you find what’s yours.
          </li>
        </ul>
      </section>
    </>
  );
}

export default async function PrivacidadePage() {
  const lang = await getLang();
  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      {lang === 'en' ? <En /> : <Pt />}
    </div>
  );
}
