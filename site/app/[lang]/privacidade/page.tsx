import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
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
        O Tamashi não tem conta e não manda seus dados para nós. Aqui está o que ele acessa na internet e o que fica no seu PC.
      </p>

      <section className={`mt-block ${SECTION}`}>
        <h2 className={H2}>O que fica só no seu PC</h2>
        <p className="mt-4">
          Para funcionar, o Tamashi escuta o teclado (os atalhos, como a tecla Windows) e lê as notificações do Windows (para
          mostrar na ilha). Nada disso sai do computador. O log e os relatórios de erro também ficam só no PC, em{' '}
          <code>%LOCALAPPDATA%\Tamashi</code>.
        </p>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>O que o app acessa na internet</h2>
        <ul className={LIST}>
          <li>O GitHub, para procurar e baixar versões novas. Como em qualquer acesso, o GitHub vê o seu endereço IP.</li>
          <li>A Anthropic, só se você usa o Claude Code: o app consulta o seu uso com o login que já está no PC.</li>
        </ul>
        <p className="mt-4">
          Até a versão 0.7.8, o Tamashi tinha conta e mandava relatórios de erro. Para apagar o que foi enviado naquela época,
          escreva para <a href={`mailto:${EMAIL}`} className={A}>{EMAIL}</a>.
        </p>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>O que o site usa</h2>
        <ul className={LIST}>
          <li>Visitas contadas pelo Vercel Analytics sem cookies: a página vista, de onde você veio, o país e o tipo de navegador e aparelho.</li>
          <li>Um cookie com o idioma escolhido.</li>
          <li>As doações são feitas na página do Stripe, que guarda os dados do pagamento. O site não os recebe nem guarda.</li>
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
        Tamashi has no account and doesn’t send us your data. Here is what it accesses on the internet and what stays on your PC.
      </p>

      <section className={`mt-block ${SECTION}`}>
        <h2 className={H2}>What stays only on your PC</h2>
        <p className="mt-4">
          To work, Tamashi listens to the keyboard (for shortcuts like the Windows key) and reads Windows notifications (to
          show them on the island). None of that leaves your computer. The log and error reports also stay only on the PC, in{' '}
          <code>%LOCALAPPDATA%\Tamashi</code>.
        </p>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>What the app accesses on the internet</h2>
        <ul className={LIST}>
          <li>GitHub, to look for and download new versions. As with any request, GitHub sees your IP address.</li>
          <li>Anthropic, only if you use Claude Code: the app checks your usage with the sign-in already on the PC.</li>
        </ul>
        <p className="mt-4">
          Up to version 0.7.8, Tamashi had accounts and sent error reports. To delete what was sent back then, write to{' '}
          <a href={`mailto:${EMAIL}`} className={A}>{EMAIL}</a>.
        </p>
      </section>

      <section className={SECTION}>
        <h2 className={H2}>What this site uses</h2>
        <ul className={LIST}>
          <li>Visits counted by Vercel Analytics without cookies: the page viewed, where you came from, the country and the type of browser and device.</li>
          <li>A cookie with the language you picked.</li>
          <li>Donations happen on Stripe’s page, which keeps the payment details. This site neither receives nor stores them.</li>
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
