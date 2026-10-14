'use client';
import { useEffect, useState } from 'react';
import { useReducedMotion } from 'motion/react';

// useReducedMotion() pode devolver true já no 1º render do cliente, enquanto o servidor
// renderiza como null. Tratamos como false até montar, para o HTML hidratar igual.
export function useReducedMotionSafe(): boolean {
  const reduced = useReducedMotion();
  const [mounted, setMounted] = useState(false);
  useEffect(() => setMounted(true), []);
  return mounted && !!reduced;
}
