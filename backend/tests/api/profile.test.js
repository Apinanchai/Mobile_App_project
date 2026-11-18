const { api, pool, resetDb, tokenFor, auth } = require('./helpers');

let chanan;
beforeAll(async () => {
  await resetDb();
  chanan = await tokenFor('chanan');
});
afterAll(() => pool.end());

describe('profile (screens 17, 18)', () => {
  test('GET returns user + counts', async () => {
    const res = await api().get('/api/profile').set(auth(chanan));
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({ username: 'chanan', role: 'user' });
    expect(res.body.data.stats).toEqual({ recipeCount: 3, favoriteCount: 3 });
  });

  test('PATCH updates displayName and bio', async () => {
    const res = await api().patch('/api/profile').set(auth(chanan))
      .send({ displayName: 'พลอยใหม่', bio: 'ชอบกินไข่' });
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({ displayName: 'พลอยใหม่', bio: 'ชอบกินไข่' });
  });

  test('PATCH ignores role, email and username', async () => {
    const res = await api().patch('/api/profile').set(auth(chanan))
      .send({ role: 'admin', email: 'hack@x.com', username: 'root' });
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({ role: 'user', email: 'chanan@lamduan.mfu.ac.th', username: 'chanan' });
  });

  test('PATCH validates lengths', async () => {
    const res = await api().patch('/api/profile').set(auth(chanan))
      .send({ displayName: '', bio: 'ก'.repeat(161) });
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('displayName');
    expect(res.body.error.details).toHaveProperty('bio');
  });

  test('bio can be cleared', async () => {
    const res = await api().patch('/api/profile').set(auth(chanan)).send({ bio: '' });
    expect(res.body.data.user.bio).toBeNull();
  });

  test('GET /api/profile/recipes lists only my recipes', async () => {
    const res = await api().get('/api/profile/recipes').set(auth(chanan));
    expect(res.body.pagination.total).toBe(3);
    expect(res.body.data.every((r) => r.author.username === 'chanan')).toBe(true);
  });

  test('avatar upload accepts a PNG', async () => {
    const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');
    const res = await api().post('/api/profile/avatar').set(auth(chanan))
      .attach('image', PNG, { filename: 'me.png', contentType: 'image/png' });
    expect(res.status).toBe(200);
    expect(res.body.data.user.avatarUrl).toMatch(/^http:\/\/.+\/uploads\/avatars\/.+\.png$/);
  });

  test('remove avatar → avatarUrl back to null', async () => {
    const res = await api().delete('/api/profile/avatar').set(auth(chanan));
    expect(res.status).toBe(200);
    expect(res.body.data.user.avatarUrl).toBeNull();
    expect((await api().get('/api/profile').set(auth(chanan))).body.data.user.avatarUrl).toBeNull();
  });
});

describe('change password (PATCH /api/profile/password)', () => {
  const change = (token, body) => api().patch('/api/profile/password').set(auth(token)).send(body);

  test('400 when fields are invalid', async () => {
    const token = await tokenFor('pattie');
    const res = await change(token, { currentPassword: '', newPassword: 'short', confirmPassword: 'x' });
    expect(res.status).toBe(400);
    expect(Object.keys(res.body.error.details)).toEqual(
      expect.arrayContaining(['currentPassword', 'newPassword', 'confirmPassword'])
    );
  });

  test('new password must differ from the current one', async () => {
    const token = await tokenFor('pattie');
    const res = await change(token, { currentPassword: 'Password123', newPassword: 'Password123', confirmPassword: 'Password123' });
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('newPassword');
  });

  test('wrong current password is 400 (not 401, so the app does not log out)', async () => {
    const token = await tokenFor('pattie');
    const res = await change(token, { currentPassword: 'Wrong12345', newPassword: 'NewPass456', confirmPassword: 'NewPass456' });
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('currentPassword');
    expect((await api().get('/api/auth/me').set(auth(token))).status).toBe(200);
  });

  test('success: returns a new token, old tokens stop working, new password logs in', async () => {
    const oldToken = await tokenFor('pattie');
    const res = await change(oldToken, { currentPassword: 'Password123', newPassword: 'NewPass456', confirmPassword: 'NewPass456' });
    expect(res.status).toBe(200);
    expect(res.body.data.token).toEqual(expect.any(String));

    expect((await api().get('/api/auth/me').set(auth(oldToken))).status).toBe(401);
    expect((await api().get('/api/auth/me').set(auth(res.body.data.token))).status).toBe(200);

    const oldLogin = await api().post('/api/auth/login').send({ username: 'pattie', password: 'Password123' });
    expect(oldLogin.status).toBe(401);
    const newLogin = await api().post('/api/auth/login').send({ username: 'pattie', password: 'NewPass456' });
    expect(newLogin.status).toBe(200);

    const [[row]] = await pool.query("SELECT password_hash FROM users WHERE username = 'pattie'");
    expect(row.password_hash.startsWith('$argon2id$')).toBe(true);
  });

  test('requires login', async () => {
    expect((await api().patch('/api/profile/password').send({})).status).toBe(401);
  });
});
