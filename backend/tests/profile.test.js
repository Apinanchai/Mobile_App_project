const { api, pool, resetDb, tokenFor, auth } = require('./helpers');

let ploy;
beforeAll(async () => {
  await resetDb();
  ploy = await tokenFor('ploy');
});
afterAll(() => pool.end());

describe('profile (screens 17, 18)', () => {
  test('GET returns user + counts', async () => {
    const res = await api().get('/api/profile').set(auth(ploy));
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({ username: 'ploy', role: 'user' });
    expect(res.body.data.stats).toEqual({ recipeCount: 3, favoriteCount: 3 });
  });

  test('PATCH updates displayName and bio', async () => {
    const res = await api().patch('/api/profile').set(auth(ploy))
      .send({ displayName: 'พลอยใหม่', bio: 'ชอบกินไข่' });
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({ displayName: 'พลอยใหม่', bio: 'ชอบกินไข่' });
  });

  test('PATCH ignores role, email and username', async () => {
    const res = await api().patch('/api/profile').set(auth(ploy))
      .send({ role: 'admin', email: 'hack@x.com', username: 'root' });
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({ role: 'user', email: 'ploy@university.ac.th', username: 'ploy' });
  });

  test('PATCH validates lengths', async () => {
    const res = await api().patch('/api/profile').set(auth(ploy))
      .send({ displayName: '', bio: 'ก'.repeat(161) });
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('displayName');
    expect(res.body.error.details).toHaveProperty('bio');
  });

  test('bio can be cleared', async () => {
    const res = await api().patch('/api/profile').set(auth(ploy)).send({ bio: '' });
    expect(res.body.data.user.bio).toBeNull();
  });

  test('GET /api/profile/recipes lists only my recipes', async () => {
    const res = await api().get('/api/profile/recipes').set(auth(ploy));
    expect(res.body.pagination.total).toBe(3);
    expect(res.body.data.every((r) => r.author.username === 'ploy')).toBe(true);
  });

  test('avatar upload accepts a PNG', async () => {
    const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');
    const res = await api().post('/api/profile/avatar').set(auth(ploy))
      .attach('image', PNG, { filename: 'me.png', contentType: 'image/png' });
    expect(res.status).toBe(200);
    expect(res.body.data.user.avatarUrl).toMatch(/^\/uploads\/avatars\/.+\.png$/);
  });
});
