const { api, pool, resetDb, tokenFor, auth } = require('./helpers');

let chanan, flim;
beforeAll(async () => {
  await resetDb();
  [chanan, flim] = await Promise.all([tokenFor('chanan'), tokenFor('flim')]);
});
afterAll(() => pool.end());

describe('favorites (screen 16)', () => {
  test('lists my saved recipes', async () => {
    const res = await api().get('/api/favorites').set(auth(chanan));
    expect(res.status).toBe(200);
    expect(res.body.pagination.total).toBe(3);
    expect(res.body.data.every((r) => r.isFavorite)).toBe(true);
  });

  test('can filter favorites by equipment', async () => {
    const res = await api().get('/api/favorites?equipment=3').set(auth(chanan));
    expect(res.body.data.map((r) => r.title)).toEqual(['เต้าหู้ซีอิ๊วง่าย ๆ']);
  });

  test('empty list for a new user (screen 30A)', async () => {
    const res = await api().get('/api/favorites').set(auth(flim));
    expect(res.body.data).toEqual([]);
  });

  test('save is idempotent and shows up in detail + list', async () => {
    expect((await api().put('/api/favorites/3').set(auth(flim))).status).toBe(200);
    expect((await api().put('/api/favorites/3').set(auth(flim))).status).toBe(200);
    const list = await api().get('/api/favorites').set(auth(flim));
    expect(list.body.data.map((r) => r.id)).toEqual([3]);
    const detail = await api().get('/api/recipes/3').set(auth(flim));
    expect(detail.body.data.isFavorite).toBe(true);
  });

  test('unsave removes it (and is idempotent)', async () => {
    expect((await api().delete('/api/favorites/3').set(auth(flim))).status).toBe(200);
    expect((await api().delete('/api/favorites/3').set(auth(flim))).status).toBe(200);
    const list = await api().get('/api/favorites').set(auth(flim));
    expect(list.body.data).toEqual([]);
  });

  test('404 when saving a recipe that does not exist', async () => {
    expect((await api().put('/api/favorites/9999').set(auth(flim))).status).toBe(404);
  });

  test('requires login', async () => {
    expect((await api().get('/api/favorites')).status).toBe(401);
  });
});
