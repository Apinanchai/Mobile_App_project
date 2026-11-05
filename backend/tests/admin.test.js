const { api, pool, resetDb, tokenFor, auth } = require('./helpers');

let aom, ploy;
beforeAll(async () => {
  await resetDb();
  [aom, ploy] = await Promise.all([tokenFor('aom'), tokenFor('ploy')]);
});
afterAll(() => pool.end());

describe('admin access control', () => {
  test.each([
    ['get', '/api/admin/overview'],
    ['get', '/api/admin/recipes'],
    ['get', '/api/admin/recipes/1'],
    ['delete', '/api/admin/recipes/1'],
    ['get', '/api/admin/users'],
    ['patch', '/api/admin/users/4/role'],
    ['get', '/api/admin/deletion-logs'],
  ])('a normal user gets 403 on %s %s', async (method, url) => {
    const res = await api()[method](url).set(auth(ploy)).send({ reason: 'duplicate', role: 'admin' });
    expect(res.status).toBe(403);
  });

  test('no token gives 401', async () => {
    expect((await api().get('/api/admin/overview')).status).toBe(401);
  });
});

describe('overview & recipe management (screens 26, 27)', () => {
  test('overview counts', async () => {
    const res = await api().get('/api/admin/overview').set(auth(aom));
    expect(res.status).toBe(200);
    expect(res.body.data.totalRecipes).toBe(6);
    expect(res.body.data.users).toEqual({ all: 6, user: 4, admin: 2 });
    expect(res.body.data.latestRecipes[0].title).toBe('ข้าวไข่ข้นนมสด');
  });

  test('recipe list shows owner email + role and the overall total', async () => {
    const res = await api().get('/api/admin/recipes').query({ q: 'ไข่' }).set(auth(aom));
    expect(res.status).toBe(200);
    expect(res.body.pagination.totalAll).toBe(6);
    const r = res.body.data.find((x) => x.title === 'ข้าวไข่ข้นไมโครเวฟ');
    expect(r.author).toMatchObject({ username: 'mint', email: 'mint@university.ac.th', role: 'user' });
  });

  test('filter by owner', async () => {
    const res = await api().get('/api/admin/recipes?author=3').set(auth(aom));
    expect(res.body.pagination.total).toBe(3);
  });
});

describe('admin delete with reason (screen 28)', () => {
  test('reason is required and must be a known value', async () => {
    const a = await api().delete('/api/admin/recipes/1').set(auth(aom)).send({});
    const b = await api().delete('/api/admin/recipes/1').set(auth(aom)).send({ reason: 'because' });
    expect(a.status).toBe(400);
    expect(b.status).toBe(400);
    expect(a.body.error.details).toHaveProperty('reason');
  });

  test('deletes another user’s recipe, writes a log, cascades favorites', async () => {
    const res = await api().delete('/api/admin/recipes/1').set(auth(aom))
      .send({ reason: 'duplicate', note: 'ตรวจพบสูตรที่มีเนื้อหาเหมือนรายการเดิม' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ deletedRecipeId: 1, recipeTitle: 'ข้าวไข่ข้นไมโครเวฟ' });

    expect((await api().get('/api/recipes/1').set(auth(ploy))).status).toBe(404);
    const [[fav]] = await pool.query('SELECT COUNT(*) AS n FROM favorites WHERE recipe_id = 1');
    expect(Number(fav.n)).toBe(0);

    const logs = await api().get('/api/admin/deletion-logs').set(auth(aom));
    expect(logs.body.data[0]).toMatchObject({
      recipeId: 1, recipeTitle: 'ข้าวไข่ข้นไมโครเวฟ', reason: 'duplicate',
      owner: expect.objectContaining({ username: 'mint' }),
      admin: expect.objectContaining({ username: 'aom' }),
    });
  });

  test('404 for a recipe that no longer exists (no log written)', async () => {
    const res = await api().delete('/api/admin/recipes/1').set(auth(aom)).send({ reason: 'duplicate' });
    expect(res.status).toBe(404);
    const [[{ n }]] = await pool.query('SELECT COUNT(*) AS n FROM recipe_deletion_logs');
    expect(Number(n)).toBe(1);
  });
});

describe('users & roles (screen 29)', () => {
  test('list with counts, current user flagged, admins first', async () => {
    const res = await api().get('/api/admin/users').set(auth(aom));
    expect(res.status).toBe(200);
    expect(res.body.counts).toEqual({ all: 6, user: 4, admin: 2 });
    expect(res.body.data[0]).toMatchObject({ username: 'aom', isCurrentUser: true, role: 'admin' });
    expect(res.body.data.find((u) => u.username === 'ploy').recipeCount).toBe(3);
  });

  test('search and filter by role', async () => {
    const res = await api().get('/api/admin/users?q=university&role=user').set(auth(aom));
    expect(res.body.pagination.total).toBe(4);
  });

  test('promote a user to admin', async () => {
    const res = await api().patch('/api/admin/users/6/role').set(auth(aom)).send({ role: 'admin' });
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({ username: 'beam', role: 'admin' });
  });

  test('a demoted admin loses access immediately, even with an old token', async () => {
    const beam = await tokenFor('beam');
    expect((await api().get('/api/admin/overview').set(auth(beam))).status).toBe(200);
    await api().patch('/api/admin/users/6/role').set(auth(aom)).send({ role: 'user' });
    expect((await api().get('/api/admin/overview').set(auth(beam))).status).toBe(403);
  });

  test('cannot change your own role', async () => {
    const res = await api().patch('/api/admin/users/1/role').set(auth(aom)).send({ role: 'user' });
    expect(res.status).toBe(403);
  });

  test('cannot remove the last admin', async () => {
    // aom demotes kant -> aom is now the only admin
    expect((await api().patch('/api/admin/users/2/role').set(auth(aom)).send({ role: 'user' })).status).toBe(200);
    // through the API the last admin can only be targeted by themself, which is blocked (403);
    // the model-level LAST_ADMIN guard also protects against two admins demoting each other at once
    const UserModel = require('../src/models/userModel');
    const { withTransaction } = require('../src/config/db');
    const result = await withTransaction((conn) => UserModel.changeRole(conn, 1, 'user'));
    expect(result).toEqual({ error: 'LAST_ADMIN' });
    const [[{ n }]] = await pool.query("SELECT COUNT(*) AS n FROM users WHERE role = 'admin'");
    expect(Number(n)).toBe(1);
  });

  test('400 for an invalid role, 404 for unknown user', async () => {
    expect((await api().patch('/api/admin/users/3/role').set(auth(aom)).send({ role: 'superadmin' })).status).toBe(400);
    expect((await api().patch('/api/admin/users/999/role').set(auth(aom)).send({ role: 'admin' })).status).toBe(404);
  });
});
