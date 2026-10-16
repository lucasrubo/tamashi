import type { NextConfig } from "next";

const nextConfig: NextConfig = {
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
