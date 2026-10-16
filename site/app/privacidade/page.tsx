import type { Metadata } from 'next';
import { pageMeta } from '@/lib/site';
import Link from 'next/link';

export const metadata: Metadata = pageMeta('/privacidade');

const EMAIL = 'lucasrubo1@gmail.com';

export default function PrivacidadePage() {
  return (
    <div className="mx-auto box-content max-w-text px-4 pt-block sm:px-6">
      <h1 className="text-headline font-semibold tracking-tight">Privacidade</h1>
      <p className="mt-4 max-w-text text-lead text-muted">
        O que o Tamashi manda para fora do seu PC, o que fica só nele, por quanto tempo guardamos e como desligar.
      </p>

      <section className="mt-block max-w-text border-t border-line py-8">
        <h2 className="text-title font-semibold">O que é coletado</h2>
        <ul className="mt-4 list-disc space-y-1.5 pl-5 marker:text-muted">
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
            <Link href="/feedback" className="text-accent underline underline-offset-4">mural público</Link>, então não escreva
            dados pessoais nele.
          </li>
          <li>Os votos no mural, ligados a um cookie anônimo do site.</li>
          <li>Visitas ao site, contadas pelo Vercel Analytics sem cookies: a página vista, de onde você veio, o país e o tipo de navegador e aparelho.</li>
          <li>O e-mail que você deixar na lista de espera, só para avisar das novidades do Tamashi.</li>
        </ul>
      </section>

      <section className="max-w-text border-t border-line py-8">
        <h2 className="text-title font-semibold">O que fica só no seu PC</h2>
        <p className="mt-4">
          Para funcionar, o Tamashi escuta o teclado (os atalhos, como a tecla Windows) e lê as notificações do Windows (para
          mostrar na ilha). Nada disso sai do computador. O log e os relatórios de erro também ficam guardados no PC.
        </p>
      </section>

      <section className="max-w-text border-t border-line py-8">
        <h2 className="text-title font-semibold">Onde fica e por quanto tempo</h2>
        <p className="mt-4">
          Os dados ficam guardados num servidor na nuvem, com acesso restrito. Logs e relatórios de erro são apagados depois de 90 dias. Um dispositivo que
          não aparece há 180 dias também é apagado. Feedback, votos e e-mails da lista de espera ficam até você pedir para
          apagar.
        </p>
      </section>

      <section className="max-w-text border-t border-line py-8">
        <h2 className="text-title font-semibold">Como controlar</h2>
        <ul className="mt-4 list-disc space-y-1.5 pl-5 marker:text-muted">
          <li>
            Para parar de enviar, desligue <strong className="font-medium">Enviar relatórios de erro</strong> em Config ›
            Sistema. Desligado, o app para de enviar erros e log.
          </li>
          <li>
            Para ver ou apagar o que já foi enviado, escreva para{' '}
            <a href={`mailto:${EMAIL}`} className="text-accent underline underline-offset-4">{EMAIL}</a>. A gente te ajuda a achar o
            que é seu.
          </li>
        </ul>
      </section>
    </div>
  );
}
