// Unit tests for small helpers — no database.
const env = require('../../src/config/env');
const { absolutize, baseUrlFor } = require('../../src/middleware/absoluteUrls');
const { publicRecipe, adminRecipe, paginated } = require('../../src/utils/serialize');
const { detectImageType } = require('../../src/middleware/upload');
const { hashPassword, verifyPassword } = require('../../src/utils/password');
const { describeDbError } = require('../../scripts/db-setup');

describe('absolutize (image URLs)', () => {
  const base = 'http://10.0.2.2:3000';

  test('turns imageUrl / avatarUrl paths into full URLs, at any depth', () => {
    const body = {
      data: [
        { imageUrl: '/uploads/recipes/a.png', author: { avatarUrl: '/uploads/avatars/b.jpg' } },
        { imageUrl: null, author: { avatarUrl: null } },
      ],
    };
    expect(absolutize(body, base)).toEqual({
      data: [
        { imageUrl: `${base}/uploads/recipes/a.png`, author: { avatarUrl: `${base}/uploads/avatars/b.jpg` } },
        { imageUrl: null, author: { avatarUrl: null } },
      ],
    });
  });

  test('leaves other fields, other strings and dates alone', () => {
    const d = new Date('2026-11-12T00:00:00Z');
    const out = absolutize({ title: '/uploads/not-an-image-field', imageUrl: 'https://cdn.example/x.png', createdAt: d }, base);
    expect(out.title).toBe('/uploads/not-an-image-field');
    expect(out.imageUrl).toBe('https://cdn.example/x.png');
    expect(out.createdAt).toBe(d);
  });

  test('base URL: PUBLIC_URL wins, otherwise the host the app called', () => {
    const req = { protocol: 'http', get: () => '192.168.1.10:3000' };
    const saved = env.publicUrl;
    try {
      env.publicUrl = '';
      expect(baseUrlFor(req)).toBe('http://192.168.1.10:3000');
      env.publicUrl = 'https://dormkitchen.example';
      expect(baseUrlFor(req)).toBe('https://dormkitchen.example');
    } finally {
      env.publicUrl = saved;
    }
  });
});

describe('serialize', () => {
  const row = {
    id: 1, title: 'x', author: { id: 2, username: 'chanan' },
    _authorEmail: 'chanan@lamduan.mfu.ac.th', _authorRole: 'user',
  };

  test('publicRecipe hides the owner email / role', () => {
    const r = publicRecipe(row);
    expect(r).not.toHaveProperty('_authorEmail');
    expect(r.author).not.toHaveProperty('email');
  });

  test('adminRecipe shows the owner email / role', () => {
    expect(adminRecipe(row).author).toEqual({ id: 2, username: 'chanan', email: 'chanan@lamduan.mfu.ac.th', role: 'user' });
  });

  test('paginated computes totalPages (at least 1)', () => {
    expect(paginated([], 0, { page: 1, limit: 20 }).pagination.totalPages).toBe(1);
    expect(paginated([], 41, { page: 1, limit: 20 }).pagination.totalPages).toBe(3);
  });
});

describe('detectImageType (upload check)', () => {
  test('recognises real JPG and PNG headers', () => {
    expect(detectImageType(Buffer.from([0xff, 0xd8, 0xff, 0xe0]))).toBe('jpg');
    expect(detectImageType(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0]))).toBe('png');
  });

  test('rejects anything else, whatever the file name says', () => {
    expect(detectImageType(Buffer.from('GIF89a......'))).toBeNull();
    expect(detectImageType(Buffer.from('<?php echo 1; ?>'))).toBeNull();
    expect(detectImageType(Buffer.alloc(0))).toBeNull();
  });
});

describe('password hashing', () => {
  test('argon2id hash verifies the right password only', async () => {
    const hash = await hashPassword('Password123');
    expect(hash.startsWith('$argon2id$v=19$m=19456,t=2,p=1$')).toBe(true);
    expect(await verifyPassword(hash, 'Password123')).toBe(true);
    expect(await verifyPassword(hash, 'password123')).toBe(false);
  });

  test('same password gives a different hash each time (random salt)', async () => {
    expect(await hashPassword('Password123')).not.toBe(await hashPassword('Password123'));
  });

  test('a broken hash never throws, it just fails', async () => {
    expect(await verifyPassword('not-a-hash', 'x')).toBe(false);
  });
});

describe('describeDbError (setup messages)', () => {
  test('MySQL not running -> hint to start XAMPP', () => {
    const err = new AggregateError([Object.assign(new Error(''), { code: 'ECONNREFUSED' })], '');
    expect(describeDbError(err)).toMatch(/^ECONNREFUSED .*XAMPP/);
  });

  test('wrong password -> points at .env', () => {
    expect(describeDbError({ code: 'ER_ACCESS_DENIED_ERROR', message: 'x' })).toMatch(/\.env/);
  });
});
