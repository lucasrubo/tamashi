import path from 'node:path';
import type { WebpackOverrideFn } from '@remotion/bundler';

// "@" aponta para o site, para importar tokens e o shader da Tama como estão.
// process.cwd(): o CLI carrega este arquivo como CommonJS.
export const webpackOverride: WebpackOverrideFn = (config) => ({
  ...config,
  resolve: {
    ...config.resolve,
    alias: { ...(config.resolve?.alias ?? {}), '@': path.resolve(process.cwd(), '..') },
  },
});
