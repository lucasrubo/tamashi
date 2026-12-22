import type { NextConfig } from "next";
import { DOWNLOAD_URL, ISSUES_URL } from "./lib/site";

// Cabeçalhos de segurança em todas as respostas. A CSP fica só no que não quebra o
// site: sem iframe de terceiros (clickjacking), sem <object> e sem <base> trocado.
// Uma CSP de scripts exigiria nonce em toda página (docs: content-security-policy).
const SEGURANCA = [
  { key: 'Content-Security-Policy', value: "frame-ancestors 'none'; object-src 'none'; base-uri 'self'" },
  { key: 'X-Content-Type-Options', value: 'nosniff' },
  { key: 'Referrer-Policy', value: 'strict-origin-when-cross-origin' },
  { key: 'Permissions-Policy', value: 'camera=(), microphone=(), geolocation=(), payment=()' },
  { key: 'Strict-Transport-Security', value: 'max-age=63072000; includeSubDomains' },
];

const nextConfig: NextConfig = {
  async headers() {
    return [{ source: '/(.*)', headers: SEGURANCA }];
  },
  // Endereços de quando o site tinha conta. O app até a 0.7.8 ainda abre /app/conectar e
  // /conta: quem cai aqui vai para o download da versão sem login.
  async redirects() {
    const sairam = ['/conta', '/entrar', '/app/conectar', '/convite/:codigo', '/comprar'];
    return [
      ...sairam.flatMap((source) => [
        { source, destination: '/versoes', permanent: false },
        { source: `/en${source}`, destination: '/en/versoes', permanent: false },
      ]),
      { source: '/:lang(en)?/feedback', destination: ISSUES_URL, permanent: false },
      { source: '/baixar', destination: DOWNLOAD_URL, permanent: false },
    ];
  },
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
