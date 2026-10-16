import { describe, it, expect } from 'vitest';
import { normalizeEmail } from './waitlist';

describe('normalizeEmail', () => {
  it('apara e põe em minúsculas', () => {
    expect(normalizeEmail('  Foo@Example.COM ')).toBe('foo@example.com');
  });
  it.each(['', 'foo', 'foo@', '@x.com', 'a b@x.com', 'foo@x', `${'a'.repeat(250)}@x.com`])(
    'rejeita %j', (raw) => expect(normalizeEmail(raw)).toBeNull(),
  );
});
