import type { NextConfig } from "next";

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
  // Foto de perfil vai por server action (até 2 MB + folga do multipart).
  experimental: { serverActions: { bodySizeLimit: '3mb' } },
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
