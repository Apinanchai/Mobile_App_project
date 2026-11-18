// Unit tests for controller logic — models and the DB pool are mocked.
jest.mock('../../src/models/userModel');
jest.mock('../../src/models/recipeModel');
jest.mock('../../src/models/favoriteModel');
jest.mock('../../src/models/deletionLogModel', () => ({
  REASONS: ['duplicate', 'not_food', 'inappropriate', 'other'],
  reasonText: jest.requireActual('../../src/models/deletionLogModel').reasonText,
  create: jest.fn(),
  list: jest.fn(),
}));
jest.mock('../../src/models/notificationModel', () => ({ create: jest.fn() }));
jest.mock('../../src/config/db', () => ({
  pool: { query: jest.fn() },
  withTransaction: jest.fn((fn) => fn({ /* fake connection */ })),
}));

const UserModel = require('../../src/models/userModel');
const RecipeModel = require('../../src/models/recipeModel');
const FavoriteModel = require('../../src/models/favoriteModel');
const DeletionLogModel = require('../../src/models/deletionLogModel');
const NotificationModel = require('../../src/models/notificationModel');
const { withTransaction } = require('../../src/config/db');
const AuthController = require('../../src/controllers/authController');
const AdminController = require('../../src/controllers/adminController');
const FavoriteController = require('../../src/controllers/favoriteController');
const ProfileController = require('../../src/controllers/profileController');
const { hashPassword } = require('../../src/utils/password');

const realToUser = jest.requireActual('../../src/models/userModel').toUser;

function fakeRes() {
  const res = {};
  res.status = jest.fn(() => res);
  res.json = jest.fn(() => res);
  res.end = jest.fn(() => res);
  return res;
}

let HASH;
beforeAll(async () => { HASH = await hashPassword('Password123'); });
beforeEach(() => {
  jest.clearAllMocks();
  UserModel.toUser.mockImplementation(realToUser);
  withTransaction.mockImplementation((fn) => fn({}));
});

const admin = { id: 1, username: 'admin', role: 'admin' };

describe('AuthController', () => {
  test('login: correct password -> token + user (no hash in the response)', async () => {
    UserModel.findAuthByUsername.mockResolvedValue({
      id: 2, username: 'chanan', email: 'c@x.th', display_name: 'Chanan', role: 'user',
      password_hash: HASH, token_version: 0,
    });
    const res = fakeRes();
    await AuthController.login({ body: { username: 'Chanan', password: 'Password123' } }, res);
    expect(UserModel.findAuthByUsername).toHaveBeenCalledWith('chanan');
    const body = res.json.mock.calls[0][0];
    expect(body.data.token).toEqual(expect.any(String));
    expect(JSON.stringify(body)).not.toContain('argon2');
  });

  test('login: wrong password and unknown user give the same 401', async () => {
    UserModel.findAuthByUsername.mockResolvedValueOnce({ id: 2, password_hash: HASH, token_version: 0 });
    const a = await AuthController.login({ body: { username: 'chanan', password: 'Wrong12345' } }, fakeRes()).catch((e) => e);
    UserModel.findAuthByUsername.mockResolvedValueOnce(null);
    const b = await AuthController.login({ body: { username: 'ghost', password: 'Wrong12345' } }, fakeRes()).catch((e) => e);
    expect(a).toMatchObject({ status: 401, code: 'INVALID_CREDENTIALS' });
    expect(b.message).toBe(a.message);
  });

  test('register: 409 when username/email taken, never creates the user', async () => {
    UserModel.findTaken.mockResolvedValue({ username: true, email: false });
    const err = await AuthController.register({
      body: { username: 'chanan', email: 'n@x.th', displayName: 'N', password: 'abc12345', confirmPassword: 'abc12345', acceptTerms: true },
    }, fakeRes()).catch((e) => e);
    expect(err).toMatchObject({ status: 409, code: 'ACCOUNT_EXISTS', details: { username: expect.any(String) } });
    expect(UserModel.create).not.toHaveBeenCalled();
  });

  test('logout bumps the token version of the current user', async () => {
    const res = fakeRes();
    await AuthController.logout({ user: { id: 2 } }, res);
    expect(UserModel.bumpTokenVersion).toHaveBeenCalledWith(2);
    expect(res.json).toHaveBeenCalled();
  });
});

describe('ProfileController', () => {
  test('update ignores role / email / username', async () => {
    UserModel.updateProfile.mockResolvedValue({ id: 2 });
    await ProfileController.update({ user: { id: 2 }, body: { displayName: ' New ', role: 'admin', email: 'x@y.z' } }, fakeRes());
    expect(UserModel.updateProfile).toHaveBeenCalledWith(2, { displayName: 'New' });
  });

  test('changePassword: wrong current password -> 400 and nothing is saved', async () => {
    UserModel.findAuthById.mockResolvedValue({ id: 2, password_hash: HASH });
    const err = await ProfileController.changePassword({
      user: { id: 2, role: 'user' },
      body: { currentPassword: 'Wrong12345', newPassword: 'NewPass456', confirmPassword: 'NewPass456' },
    }, fakeRes()).catch((e) => e);
    expect(err).toMatchObject({ status: 400, details: { currentPassword: expect.any(String) } });
    expect(UserModel.updatePassword).not.toHaveBeenCalled();
  });

  test('changePassword: success saves an argon2id hash and returns a new token', async () => {
    UserModel.findAuthById.mockResolvedValue({ id: 2, password_hash: HASH });
    UserModel.updatePassword.mockResolvedValue(1);
    const res = fakeRes();
    await ProfileController.changePassword({
      user: { id: 2, role: 'user' },
      body: { currentPassword: 'Password123', newPassword: 'NewPass456', confirmPassword: 'NewPass456' },
    }, res);
    const [id, newHash] = UserModel.updatePassword.mock.calls[0];
    expect(id).toBe(2);
    expect(newHash.startsWith('$argon2id$')).toBe(true);
    expect(res.json.mock.calls[0][0].data.token).toEqual(expect.any(String));
  });
});

describe('FavoriteController', () => {
  test('add: 404 when the recipe does not exist', async () => {
    RecipeModel.findOwnership.mockResolvedValue(null);
    const err = await FavoriteController.add({ user: { id: 2 }, params: { recipeId: '99' } }, fakeRes()).catch((e) => e);
    expect(err).toMatchObject({ status: 404 });
    expect(FavoriteModel.add).not.toHaveBeenCalled();
  });

  test('add: saves and reports isFavorite = true', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 3 });
    const res = fakeRes();
    await FavoriteController.add({ user: { id: 2 }, params: { recipeId: '3' } }, res);
    expect(FavoriteModel.add).toHaveBeenCalledWith(2, 3);
    expect(res.json).toHaveBeenCalledWith({ data: { recipeId: 3, isFavorite: true } });
  });
});

describe('AdminController', () => {
  test('deleteRecipe: a reason or a typed note is required (no DB work happens)', async () => {
    const err = await AdminController.deleteRecipe({ user: admin, params: { id: '1' }, body: { note: '   ' } }, fakeRes()).catch((e) => e);
    expect(err).toMatchObject({ status: 400, details: { note: expect.any(String) } });
    expect(withTransaction).not.toHaveBeenCalled();
  });

  test('deleteRecipe: writes the log and deletes in one transaction', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 5, author_id: 4, title: 'ไข่ตุ๋นถ้วยนม', image_url: null });
    DeletionLogModel.create.mockResolvedValue(10);
    const res = fakeRes();
    await AdminController.deleteRecipe({ user: admin, params: { id: '5' }, body: { reason: 'duplicate', note: 'ซ้ำ' } }, res);
    expect(withTransaction).toHaveBeenCalledTimes(1);
    expect(DeletionLogModel.create).toHaveBeenCalledWith(expect.anything(), expect.objectContaining({
      recipeId: 5, ownerId: 4, adminId: 1, reason: 'duplicate', note: 'ซ้ำ',
    }));
    expect(RecipeModel.remove).toHaveBeenCalledWith(5, expect.anything());
    expect(res.json).toHaveBeenCalledWith({ data: { deletedRecipeId: 5, recipeTitle: 'ไข่ตุ๋นถ้วยนม', logId: 10, reason: 'duplicate', note: 'ซ้ำ' } });
  });

  test('deleteRecipe: typed note only → reason "other" and the owner is notified', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 5, author_id: 4, title: 'ไข่ตุ๋นถ้วยนม', image_url: null });
    DeletionLogModel.create.mockResolvedValue(11);
    await AdminController.deleteRecipe({ user: admin, params: { id: '5' }, body: { note: 'รูปไม่ตรงกับสูตร' } }, fakeRes());
    expect(DeletionLogModel.create).toHaveBeenCalledWith(expect.anything(), expect.objectContaining({ reason: 'other', note: 'รูปไม่ตรงกับสูตร' }));
    expect(NotificationModel.create).toHaveBeenCalledWith(expect.objectContaining({
      userId: 4, type: 'recipe_deleted', actorId: 1, recipeId: 5, message: 'เหตุผล: รูปไม่ตรงกับสูตร',
    }), expect.anything());
  });

  test('deleteRecipe: 404 and no log when the recipe is gone', async () => {
    RecipeModel.findOwnership.mockResolvedValue(null);
    const err = await AdminController.deleteRecipe({ user: admin, params: { id: '5' }, body: { reason: 'other' } }, fakeRes()).catch((e) => e);
    expect(err).toMatchObject({ status: 404 });
    expect(DeletionLogModel.create).not.toHaveBeenCalled();
  });

  test('changeRole: cannot change your own role', async () => {
    const err = await AdminController.changeRole({ user: admin, params: { id: '1' }, body: { role: 'user' } }, fakeRes()).catch((e) => e);
    expect(err).toMatchObject({ status: 403 });
    expect(UserModel.changeRole).not.toHaveBeenCalled();
  });

  test('changeRole: last admin -> 409 LAST_ADMIN', async () => {
    UserModel.changeRole.mockResolvedValue({ error: 'LAST_ADMIN' });
    const err = await AdminController.changeRole({ user: admin, params: { id: '2' }, body: { role: 'user' } }, fakeRes()).catch((e) => e);
    expect(err).toMatchObject({ status: 409, code: 'LAST_ADMIN' });
  });

  test('changeRole: unknown user -> 404, bad role -> 400', async () => {
    UserModel.changeRole.mockResolvedValue({ error: 'NOT_FOUND' });
    expect(await AdminController.changeRole({ user: admin, params: { id: '99' }, body: { role: 'admin' } }, fakeRes()).catch((e) => e))
      .toMatchObject({ status: 404 });
    expect(await AdminController.changeRole({ user: admin, params: { id: '2' }, body: { role: 'root' } }, fakeRes()).catch((e) => e))
      .toMatchObject({ status: 400 });
  });

  test('changeRole: success returns the updated user', async () => {
    UserModel.changeRole.mockResolvedValue({ changed: true });
    UserModel.findById.mockResolvedValue({ id: 5, role: 'admin' });
    const res = fakeRes();
    await AdminController.changeRole({ user: admin, params: { id: '5' }, body: { role: 'admin' } }, res);
    expect(UserModel.changeRole).toHaveBeenCalledWith(expect.anything(), 5, 'admin');
    expect(res.json).toHaveBeenCalledWith({ data: { user: { id: 5, role: 'admin' } } });
  });
});
