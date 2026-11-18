// Unit tests for likes, comments and reports — models are mocked, no database.
jest.mock('../../src/models/recipeModel');
jest.mock('../../src/models/commentModel', () => {
  const actual = jest.requireActual('../../src/models/commentModel');
  return {
    buildTree: actual.buildTree,
    toComment: actual.toComment,
    listForRecipe: jest.fn(),
    findById: jest.fn(),
    findOwnership: jest.fn(),
    create: jest.fn(),
    updateText: jest.fn(),
    remove: jest.fn(),
  };
});
jest.mock('../../src/models/likeModel');
jest.mock('../../src/models/notificationModel', () => ({ create: jest.fn() }));
jest.mock('../../src/models/userModel');
jest.mock('../../src/models/reportModel', () => {
  const actual = jest.requireActual('../../src/models/reportModel');
  return {
    CATEGORIES: actual.CATEGORIES,
    CATEGORY_KEYS: actual.CATEGORY_KEYS,
    create: jest.fn(),
    findById: jest.fn(),
    listByReporter: jest.fn(),
    list: jest.fn(),
    counts: jest.fn(),
    update: jest.fn(),
    remove: jest.fn(),
  };
});

const RecipeModel = require('../../src/models/recipeModel');
const CommentModel = require('../../src/models/commentModel');
const LikeModel = require('../../src/models/likeModel');
const UserModel = require('../../src/models/userModel');
const ReportModel = require('../../src/models/reportModel');
const NotificationModel = require('../../src/models/notificationModel');
const Social = require('../../src/controllers/socialController');
const Reports = require('../../src/controllers/reportController');

function fakeRes() {
  const res = {};
  res.status = jest.fn(() => res);
  res.json = jest.fn(() => res);
  res.end = jest.fn(() => res);
  return res;
}
const user = { id: 2, role: 'user' };
const admin = { id: 1, role: 'admin' };
const fail = (p) => p.then(() => { throw new Error('expected an error'); }, (e) => e);

beforeEach(() => jest.clearAllMocks());

describe('CommentModel.buildTree', () => {
  test('nests replies under their parent at any depth, keeping order', () => {
    const flat = [
      { id: 1, parentId: null }, { id: 2, parentId: 1 }, { id: 3, parentId: 2 },
      { id: 4, parentId: null }, { id: 5, parentId: 1 },
    ];
    const tree = CommentModel.buildTree(flat);
    expect(tree.map((c) => c.id)).toEqual([1, 4]);
    expect(tree[0].replies.map((c) => c.id)).toEqual([2, 5]);
    expect(tree[0].replies[0].replies.map((c) => c.id)).toEqual([3]);
    expect(tree[1].replies).toEqual([]);
  });

  test('an orphan reply (parent missing) is shown at the top level, not lost', () => {
    expect(CommentModel.buildTree([{ id: 9, parentId: 99 }]).map((c) => c.id)).toEqual([9]);
  });
});

describe('recipe likes', () => {
  test('like: 404 when the recipe does not exist', async () => {
    RecipeModel.findOwnership.mockResolvedValue(null);
    expect(await fail(Social.likeRecipe({ user, params: { id: '9' } }, fakeRes()))).toMatchObject({ status: 404 });
    expect(LikeModel.likeRecipe).not.toHaveBeenCalled();
  });

  test('like then report the new count', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 3 });
    LikeModel.recipeLikeCount.mockResolvedValue(5);
    const res = fakeRes();
    await Social.likeRecipe({ user, params: { id: '3' } }, res);
    expect(LikeModel.likeRecipe).toHaveBeenCalledWith(2, 3);
    expect(res.json).toHaveBeenCalledWith({ data: { recipeId: 3, isLiked: true, likeCount: 5 } });
  });
});

describe('comments', () => {
  test('reply remembers whose comment it answers (replyTo = parent author)', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 1 });
    CommentModel.findOwnership.mockResolvedValue({ id: 4, recipe_id: 1, user_id: 5 });
    CommentModel.create.mockResolvedValue(10);
    CommentModel.findById.mockResolvedValue({ id: 10 });
    const res = fakeRes();
    await Social.addComment({ user, params: { id: '1' }, body: { text: ' ตอบ ', parentId: 4 } }, res);
    expect(CommentModel.create).toHaveBeenCalledWith({ recipeId: 1, userId: 2, parentId: 4, replyToUserId: 5, text: 'ตอบ' });
    expect(res.status).toHaveBeenCalledWith(201);
  });

  test('cannot reply to a comment that belongs to another recipe', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 1 });
    CommentModel.findOwnership.mockResolvedValue({ id: 5, recipe_id: 2, user_id: 4 });
    const err = await fail(Social.addComment({ user, params: { id: '1' }, body: { text: 'x', parentId: 5 } }, fakeRes()));
    expect(err).toMatchObject({ status: 400, details: { parentId: expect.any(String) } });
    expect(CommentModel.create).not.toHaveBeenCalled();
  });

  test('edit: only the author', async () => {
    CommentModel.findOwnership.mockResolvedValue({ id: 1, recipe_id: 1, user_id: 3 });
    expect(await fail(Social.editComment({ user, params: { id: '1' }, body: { text: 'แก้' } }, fakeRes())))
      .toMatchObject({ status: 403 });
    expect(CommentModel.updateText).not.toHaveBeenCalled();
  });

  test('delete: someone else gets 403, but an admin may delete', async () => {
    CommentModel.findOwnership.mockResolvedValue({ id: 1, recipe_id: 1, user_id: 3 });
    expect(await fail(Social.deleteComment({ user, params: { id: '1' } }, fakeRes()))).toMatchObject({ status: 403 });

    CommentModel.remove.mockResolvedValue(3);
    const res = fakeRes();
    await Social.deleteComment({ user: admin, params: { id: '1' } }, res);
    expect(res.json).toHaveBeenCalledWith({ data: { deletedCommentId: 1, deletedCount: 3 } });
    expect(NotificationModel.create).toHaveBeenCalledWith(expect.objectContaining({ userId: 3, type: 'comment_deleted' }));
  });

  test('reply notifies the person answered and the recipe owner', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 1, author_id: 3, title: 'ข้าวไข่ข้น' });
    CommentModel.findOwnership.mockResolvedValue({ id: 4, recipe_id: 1, user_id: 5 });
    CommentModel.create.mockResolvedValue(11);
    CommentModel.findById.mockResolvedValue({ id: 11 });
    await Social.addComment({ user, params: { id: '1' }, body: { text: 'ตอบ', parentId: 4 } }, fakeRes());
    expect(NotificationModel.create).toHaveBeenCalledWith(expect.objectContaining({ userId: 5, type: 'comment_reply', commentId: 11 }));
    expect(NotificationModel.create).toHaveBeenCalledWith(expect.objectContaining({ userId: 3, type: 'recipe_comment', commentId: 11 }));
  });
});

describe('reports', () => {
  test('create: 400 when the linked recipe does not exist, nothing saved', async () => {
    RecipeModel.findOwnership.mockResolvedValue(null);
    const err = await fail(Reports.create({ user, body: { category: 'recipe', detail: 'abcdef', recipeId: 99 } }, fakeRes()));
    expect(err).toMatchObject({ status: 400, details: { recipeId: expect.any(String) } });
    expect(ReportModel.create).not.toHaveBeenCalled();
  });

  test('create: the reporter is always the logged-in user', async () => {
    ReportModel.create.mockResolvedValue(7);
    ReportModel.findById.mockResolvedValue({ id: 7 });
    const res = fakeRes();
    await Reports.create({ user, body: { category: 'bug', detail: 'แอปเด้งออก', reporterId: 1 } }, res);
    expect(ReportModel.create).toHaveBeenCalledWith(expect.objectContaining({ reporterId: 2, category: 'bug' }));
    expect(res.status).toHaveBeenCalledWith(201);
  });

  test('admin update needs status or adminReply', async () => {
    expect(await fail(Reports.adminUpdate({ user: admin, params: { id: '1' }, body: {} }, fakeRes())))
      .toMatchObject({ status: 400 });
    expect(await fail(Reports.adminUpdate({ user: admin, params: { id: '1' }, body: { status: 'closed' } }, fakeRes())))
      .toMatchObject({ status: 400 });
  });

  test('admin resolve records who handled it and notifies the reporter', async () => {
    ReportModel.update.mockResolvedValue(true);
    ReportModel.findById
      .mockResolvedValueOnce({ id: 1, status: 'open' })
      .mockResolvedValueOnce({ id: 1, status: 'resolved', subject: 'สูตรผิด', adminReply: 'ลบแล้ว', reporter: { id: 5 }, recipe: null });
    await Reports.adminUpdate({ user: admin, params: { id: '1' }, body: { status: 'resolved', adminReply: 'ลบแล้ว' } }, fakeRes());
    expect(ReportModel.update).toHaveBeenCalledWith(1, { status: 'resolved', adminReply: 'ลบแล้ว' }, 1);
    expect(NotificationModel.create).toHaveBeenCalledWith(expect.objectContaining({
      userId: 5, type: 'report_resolved', reportId: 1, message: 'ลบแล้ว',
    }));
  });

  test('a resolved report cannot be changed or reopened (409)', async () => {
    ReportModel.findById.mockResolvedValue({ id: 1, status: 'resolved' });
    const err = await fail(Reports.adminUpdate({ user: admin, params: { id: '1' }, body: { status: 'open' } }, fakeRes()));
    expect(err).toMatchObject({ status: 409, code: 'REPORT_RESOLVED' });
    expect(ReportModel.update).not.toHaveBeenCalled();
  });

  test('create: cannot report your own recipe', async () => {
    RecipeModel.findOwnership.mockResolvedValue({ id: 3, author_id: user.id });
    const err = await fail(Reports.create({ user, body: { category: 'recipe', detail: 'abcdef', recipeId: 3 } }, fakeRes()));
    expect(err).toMatchObject({ status: 400, details: { recipeId: expect.any(String) } });
    expect(ReportModel.create).not.toHaveBeenCalled();
  });

  test('admin delete: 404 when it does not exist, 204 when it does', async () => {
    ReportModel.remove.mockResolvedValueOnce(false);
    expect(await fail(Reports.adminDelete({ params: { id: '5' } }, fakeRes()))).toMatchObject({ status: 404 });
    ReportModel.remove.mockResolvedValueOnce(true);
    const res = fakeRes();
    await Reports.adminDelete({ params: { id: '5' } }, res);
    expect(res.status).toHaveBeenCalledWith(204);
  });
});

describe('register without username', () => {
  test('generates one from the email', async () => {
    const Auth = require('../../src/controllers/authController');
    UserModel.uniqueUsername.mockResolvedValue('chanan2');
    UserModel.findTaken.mockResolvedValue({ username: false, email: false });
    UserModel.create.mockResolvedValue({ id: 9, username: 'chanan2', role: 'user' });
    const res = fakeRes();
    await Auth.register({ body: {
      email: 'chanan@gmail.com', displayName: 'C', password: 'abc12345', confirmPassword: 'abc12345', acceptTerms: true,
    } }, res);
    expect(UserModel.uniqueUsername).toHaveBeenCalledWith('chanan');
    expect(UserModel.create).toHaveBeenCalledWith(expect.objectContaining({ username: 'chanan2', email: 'chanan@gmail.com' }));
    expect(res.status).toHaveBeenCalledWith(201);
  });
});
