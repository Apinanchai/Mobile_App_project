const { api, pool, resetDb, tokenFor, auth } = require('./helpers');

beforeAll(resetDb);
afterAll(() => pool.end());

const validRegister = (over = {}) => ({
  username: 'newbie',
  email: 'newbie@lamduan.mfu.ac.th',
  displayName: 'น้องใหม่',
  password: 'abc12345',
  confirmPassword: 'abc12345',
  acceptTerms: true,
  ...over,
});

describe('POST /api/auth/register', () => {
  test('creates a user with role "user" and returns a token', async () => {
    const res = await api().post('/api/auth/register').send(validRegister());
    expect(res.status).toBe(201);
    expect(res.body.data.token).toEqual(expect.any(String));
    expect(res.body.data.user).toMatchObject({ username: 'newbie', role: 'user', displayName: 'น้องใหม่' });
    expect(res.body.data.user.password_hash).toBeUndefined();
  });

  test('ignores a role sent by the client (cannot self-register as admin)', async () => {
    const res = await api().post('/api/auth/register')
      .send(validRegister({ username: 'sneaky', email: 'sneaky@x.com', role: 'admin' }));
    expect(res.status).toBe(201);
    expect(res.body.data.user.role).toBe('user');
  });

  test('stores the password as an argon2id hash', async () => {
    const [[row]] = await pool.query(`SELECT password_hash FROM users WHERE username = 'newbie'`);
    expect(row.password_hash.startsWith('$argon2id$')).toBe(true);
  });

  test('normalises username/email to lowercase', async () => {
    const res = await api().post('/api/auth/register')
      .send(validRegister({ username: 'MixedCase', email: 'Mixed@X.com' }));
    expect(res.status).toBe(201);
    expect(res.body.data.user).toMatchObject({ username: 'mixedcase', email: 'mixed@x.com' });
  });

  test('409 when username or email is taken', async () => {
    const res = await api().post('/api/auth/register')
      .send(validRegister({ username: 'chanan', email: 'chanan@lamduan.mfu.ac.th' }));
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('ACCOUNT_EXISTS');
    expect(res.body.error.details).toHaveProperty('username');
    expect(res.body.error.details).toHaveProperty('email');
  });

  test('400 with per-field details for invalid input', async () => {
    const res = await api().post('/api/auth/register').send({
      username: 'a!', email: 'chanan@', displayName: '', password: 'short', confirmPassword: 'other',
    });
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
    expect(Object.keys(res.body.error.details)).toEqual(
      expect.arrayContaining(['username', 'email', 'displayName', 'password', 'confirmPassword', 'acceptTerms'])
    );
  });

  test('password must mix letters and digits', async () => {
    const res = await api().post('/api/auth/register')
      .send(validRegister({ username: 'nodigit', email: 'nd@x.com', password: 'abcdefgh', confirmPassword: 'abcdefgh' }));
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('password');
  });
});

describe('POST /api/auth/login', () => {
  test('logs in with username + password', async () => {
    const res = await api().post('/api/auth/login').send({ username: 'chanan', password: 'Password123' });
    expect(res.status).toBe(200);
    expect(res.body.data.user).toMatchObject({ username: 'chanan', role: 'user' });
  });

  test('username is case-insensitive', async () => {
    const res = await api().post('/api/auth/login').send({ username: 'CHANAN', password: 'Password123' });
    expect(res.status).toBe(200);
  });

  test('wrong password and unknown user give the same generic 401', async () => {
    const a = await api().post('/api/auth/login').send({ username: 'chanan', password: 'Wrong12345' });
    const b = await api().post('/api/auth/login').send({ username: 'nobody', password: 'Wrong12345' });
    expect(a.status).toBe(401);
    expect(b.status).toBe(401);
    expect(a.body.error).toEqual(b.body.error);
    expect(a.body.error.code).toBe('INVALID_CREDENTIALS');
  });

  test('400 when fields are missing / too short (screen 04)', async () => {
    const res = await api().post('/api/auth/login').send({ username: '', password: '123' });
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('username');
    expect(res.body.error.details).toHaveProperty('password');
  });

  test('400 on malformed JSON', async () => {
    const res = await api().post('/api/auth/login').set('Content-Type', 'application/json').send('{bad json');
    expect(res.status).toBe(400);
  });
});

describe('GET /api/auth/me & logout', () => {
  test('returns the current user with a valid token', async () => {
    const token = await tokenFor('meepooh');
    const res = await api().get('/api/auth/me').set(auth(token));
    expect(res.status).toBe(200);
    expect(res.body.data.user.username).toBe('meepooh');
  });

  test('401 without a token', async () => {
    const res = await api().get('/api/auth/me');
    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('UNAUTHORIZED');
  });

  test('401 with a tampered token', async () => {
    const token = await tokenFor('meepooh');
    const res = await api().get('/api/auth/me').set(auth(token.slice(0, -2) + 'xx'));
    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('INVALID_TOKEN');
  });

  test('401 with an expired token', async () => {
    const jwt = require('jsonwebtoken');
    const expired = jwt.sign({ sub: '3', role: 'user' }, process.env.JWT_SECRET, { expiresIn: -10 });
    const res = await api().get('/api/auth/me').set(auth(expired));
    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('TOKEN_EXPIRED');
  });

  test('logout responds 200 for a logged-in user', async () => {
    const token = await tokenFor('meepooh');
    const res = await api().post('/api/auth/logout').set(auth(token));
    expect(res.status).toBe(200);
  });
});
