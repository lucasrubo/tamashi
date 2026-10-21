import { notFound } from 'next/navigation';

// Qualquer caminho que não existe cai aqui, para o 404 sair dentro do layout do idioma.
export default function NaoExiste() {
  notFound();
}
