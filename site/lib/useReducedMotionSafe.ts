'use client';
import { useSyncExternalStore } from 'react';
import { useReducedMotion } from 'motion/react';

const noop = () => () => {};

// useReducedMotion() pode devolver true já no 1º render do cliente, enquanto o servidor
// renderiza como null. Tratamos como false até hidratar, para o HTML bater.
export function useReducedMotionSafe(): boolean {
  const reduced = useReducedMotion();
  const hydrated = useSyncExternalStore(noop, () => true, () => false);
  return hydrated && !!reduced;
}
