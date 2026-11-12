// Unit tests for middleware — the models are replaced with mocks, no database.
jest.mock('../../src/models/userModel');
jest.mock('../../src/models/recipeModel');

const jwt = require('jsonwebtoken');
const UserModel = require('../../src/models/userModel');
const RecipeModel = require('../../src/models/recipeModel');
const { signToken, requireAuth, requireRole } = require('../../src/middleware/auth');
const { requireRecipeOwner } = require('../../src/middleware/ownership');
const { notFound, errorHandler } = require('../../src/middleware/errorHandler');
const AppError = require('../../src/utils/AppError');

const realToUser = jest.requireActual('../../src/models/userModel').toUser;

/** Call an Express middleware and resolve with whatever it passed to next(). */
function run(mw, req = {}, res = {}) {
  return new Promise((resolve) => mw(req, res, (err) => resolve(err)));
}

const dbUser = (over = {}) => ({
  id: 2, username: 'chanan', email: 'chanan@lamduan.mfu.ac.th', display_name: 'Chanan',
  bio: null, avatar_url: null, role: 'user', created_at: new Date(), password_hash: 'x', token_version: 0, ...over,
});

beforeEach(() => {
  jest.resetAllMocks();
  UserModel.toUser.mockImplementation(realToUser);
});

describe('signToken', () => {
  test('puts user id, role and token version in the JWT', () => {
    const payload = jwt.verify(signToken({ id: 5, role: 'admin' }, 3), process.env.JWT_SECRET);
    expect(payload).toMatchObject({ sub: '5', role: 'admin', ver: 3 });
    expect(payload.exp - payload.iat).toBe(7 * 24 * 3600); // 7 days
  });
});

describe('requireAuth', () => {
  const withToken = (t) => ({ headers: { authorization: `Bearer ${t}` } });

  test('401 UNAUTHORIZED when there is no Bearer token', async () => {
    const err = await run(requireAuth, { headers: {} });
    expect(err).toMatchObject({ status: 401, code: 'UNAUTHORIZED' });
    const err2 = await run(requireAuth, { headers: { authorization: 'Basic abc' } });
    expect(err2).toMatchObject({ status: 401, code: 'UNAUTHORIZED' });
  });

  test('401 INVALID_TOKEN for a token signed with another secret', async () => {
    const forged = jwt.sign({ sub: '2', ver: 0 }, 'some-other-secret-1234567890');
    expect(await run(requireAuth, withToken(forged))).toMatchObject({ code: 'INVALID_TOKEN' });
    expect(UserModel.findAuthById).not.toHaveBeenCalled();
  });

  test('401 TOKEN_EXPIRED for an expired token', async () => {
    const old = jwt.sign({ sub: '2', ver: 0 }, process.env.JWT_SECRET, { expiresIn: -1 });
    expect(await run(requireAuth, withToken(old))).toMatchObject({ code: 'TOKEN_EXPIRED' });
  });

  test('401 when the account no longer exists', async () => {
    UserModel.findAuthById.mockResolvedValue(null);
    expect(await run(requireAuth, withToken(signToken({ id: 2, role: 'user' }, 0))))
      .toMatchObject({ status: 401, code: 'INVALID_TOKEN' });
  });

  test('401 TOKEN_REVOKED after logout (token version is behind)', async () => {
    UserModel.findAuthById.mockResolvedValue(dbUser({ token_version: 1 }));
    expect(await run(requireAuth, withToken(signToken({ id: 2, role: 'user' }, 0))))
      .toMatchObject({ status: 401, code: 'TOKEN_REVOKED' });
  });

  test('valid token: loads the user from the DB and hides the hash', async () => {
    UserModel.findAuthById.mockResolvedValue(dbUser({ token_version: 4 }));
    const req = withToken(signToken({ id: 2, role: 'user' }, 4));
    expect(await run(requireAuth, req)).toBeUndefined();
    expect(UserModel.findAuthById).toHaveBeenCalledWith(2);
    expect(req.user).toMatchObject({ id: 2, username: 'chanan', role: 'user' });
    expect(req.user).not.toHaveProperty('password_hash');
    expect(req.user).not.toHaveProperty('token_version');
  });

  test('uses the role from the DB, not the one inside the token', async () => {
    UserModel.findAuthById.mockResolvedValue(dbUser({ role: 'user' }));
    const req = withToken(signToken({ id: 2, role: 'admin' }, 0)); // stale "admin" token
    await run(requireAuth, req);
    expect(req.user.role).toBe('user');
  });
});

describe('requireRole', () => {
  test('lets an admin through', async () => {
    expect(await run(requireRole('admin'), { user: { role: 'admin' } })).toBeUndefined();
  });
  test('403 for a normal user', async () => {
    expect(await run(requireRole('admin'), { user: { role: 'user' } })).toMatchObject({ status: 403 });
  });
  test('401 when no user is attached', async () => {
    expect(await run(requireRole('admin'), {})).toMatchObject({ status: 401 });
  });
});

describe('requireRecipeOwner', () => {
  test('owner passes and the recipe is attached to req', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 3, author_id: 2, title: 'x', image_url: null });
    const req = { params: { id: '3' }, user: { id: 2 } };
    expect(await run(requireRecipeOwner, req)).toBeUndefined();
    expect(req.recipe).toMatchObject({ id: 3 });
  });

  test('403 for someone else (even an admin)', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 3, author_id: 2 });
    expect(await run(requireRecipeOwner, { params: { id: '3' }, user: { id: 1, role: 'admin' } }))
      .toMatchObject({ status: 403 });
  });

  test('404 when the recipe does not exist', async () => {
    RecipeModel.findOwnership.mockResolvedValue(null);
    expect(await run(requireRecipeOwner, { params: { id: '99' }, user: { id: 2 } })).toMatchObject({ status: 404 });
  });

  test('404 for a non-numeric id without touching the DB', async () => {
    expect(await run(requireRecipeOwner, { params: { id: 'abc' }, user: { id: 2 } })).toMatchObject({ status: 404 });
    expect(RecipeModel.findOwnership).not.toHaveBeenCalled();
  });
});

describe('errorHandler', () => {
  const fakeRes = () => {
    const res = {};
    res.status = jest.fn(() => res);
    res.json = jest.fn(() => res);
    return res;
  };

  test('AppError -> its status and { error: { code, message, details } }', () => {
    const res = fakeRes();
    errorHandler(AppError.badRequest('bad', { title: 'x' }), {}, res, () => {});
    expect(res.status).toHaveBeenCalledWith(400);
    expect(res.json).toHaveBeenCalledWith({ error: { code: 'VALIDATION_ERROR', message: 'bad', details: { title: 'x' } } });
  });

  test('MySQL duplicate key -> 409', () => {
    const res = fakeRes();
    errorHandler(Object.assign(new Error('dup'), { code: 'ER_DUP_ENTRY' }), {}, res, () => {});
    expect(res.status).toHaveBeenCalledWith(409);
  });

  test('broken JSON body -> 400', () => {
    const res = fakeRes();
    errorHandler(Object.assign(new Error('x'), { type: 'entity.parse.failed' }), {}, res, () => {});
    expect(res.status).toHaveBeenCalledWith(400);
  });

  test('unexpected errors -> 500 without leaking details', () => {
    const res = fakeRes();
    errorHandler(new Error('SELECT * FROM secret_table failed'), {}, res, () => {});
    expect(res.status).toHaveBeenCalledWith(500);
    expect(JSON.stringify(res.json.mock.calls[0][0])).not.toContain('secret_table');
  });

  test('notFound builds a ROUTE_NOT_FOUND error', async () => {
    const err = await run(notFound, { method: 'GET', originalUrl: '/api/nope' });
    expect(err).toMatchObject({ status: 404, code: 'ROUTE_NOT_FOUND' });
  });
});
