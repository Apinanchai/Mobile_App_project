const { api, pool, resetDb, tokenFor, auth } = require('./helpers');

// seed notifications: meepooh (3) has 3 (2 unread) · chanan (2) has 2 (1 unread) · benz (6) has 1 unread
let chanan, meepooh, benz, flim, admin;
beforeAll(async () => {
  await resetDb();
  [chanan, meepooh, benz, flim, admin] = await Promise.all(
    ['chanan', 'meepooh', 'benz', 'flim', 'admin'].map((u) => tokenFor(u))
  );
});
afterAll(() => pool.end());

const unread = async (tok) => (await api().get('/api/notifications/unread-count').set(auth(tok))).body.data.count;

describe('list + badge', () => {
  test('needs login', async () => {
    expect((await api().get('/api/notifications')).status).toBe(401);
  });

  test('my notifications, newest first, with unreadCount for the bell', async () => {
    const res = await api().get('/api/notifications').set(auth(meepooh));
    expect(res.status).toBe(200);
    expect(res.body.pagination.total).toBe(3);
    expect(res.body.unreadCount).toBe(2);
    const first = res.body.data[0];
    expect(first).toMatchObject({ type: 'recipe_comment', recipeId: 1, commentId: 4, isRead: false, actor: { username: 'flim' } });
    expect(Object.keys(first).sort()).toEqual(
      ['actor', 'commentId', 'createdAt', 'id', 'isRead', 'message', 'recipeId', 'reportId', 'title', 'type'].sort()
    );
  });

  test('?unread=true shows only unread', async () => {
    const res = await api().get('/api/notifications?unread=true').set(auth(meepooh));
    expect(res.body.data.every((n) => n.isRead === false)).toBe(true);
    expect(res.body.pagination.total).toBe(2);
  });

  test('unread-count', async () => {
    expect(await unread(chanan)).toBe(1);
    expect(await unread(benz)).toBe(1);
  });
});

describe('read / read-all / delete', () => {
  test('mark one as read', async () => {
    const list = await api().get('/api/notifications?unread=true').set(auth(chanan));
    const id = list.body.data[0].id;
    const res = await api().patch(`/api/notifications/${id}/read`).set(auth(chanan));
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ id, isRead: true });
    expect(await unread(chanan)).toBe(0);
  });

  test("cannot touch someone else's notification (404)", async () => {
    const list = await api().get('/api/notifications').set(auth(meepooh));
    const id = list.body.data[0].id;
    expect((await api().patch(`/api/notifications/${id}/read`).set(auth(chanan))).status).toBe(404);
    expect((await api().delete(`/api/notifications/${id}`).set(auth(chanan))).status).toBe(404);
  });

  test('read-all', async () => {
    const res = await api().patch('/api/notifications/read-all').set(auth(meepooh));
    expect(res.body.data).toEqual({ updated: 2, unreadCount: 0 });
    expect(await unread(meepooh)).toBe(0);
  });

  test('delete one → 204', async () => {
    const list = await api().get('/api/notifications').set(auth(benz));
    const id = list.body.data[0].id;
    expect((await api().delete(`/api/notifications/${id}`).set(auth(benz))).status).toBe(204);
    expect((await api().get('/api/notifications').set(auth(benz))).body.pagination.total).toBe(0);
  });
});

describe('created automatically', () => {
  test('admin deletes a recipe → the owner is told why', async () => {
    // recipe 3 belongs to chanan
    const del = await api().delete('/api/admin/recipes/3').set(auth(admin)).send({ note: 'รูปภาพไม่ตรงกับสูตร' });
    expect(del.status).toBe(200);
    expect(del.body.data).toMatchObject({ reason: 'other', note: 'รูปภาพไม่ตรงกับสูตร' });
    const res = await api().get('/api/notifications').set(auth(chanan));
    expect(res.body.data[0]).toMatchObject({
      type: 'recipe_deleted', recipeId: 3, isRead: false,
      title: expect.stringContaining('มาม่าต้มยำนมสด'),
      message: 'เหตุผล: รูปภาพไม่ตรงกับสูตร',
      actor: { username: 'admin' },
    });
  });

  test('a chosen reason + note are both shown', async () => {
    await api().delete('/api/admin/recipes/4').set(auth(admin)).send({ reason: 'duplicate', note: 'ซ้ำกับสูตร #2' });
    const res = await api().get('/api/notifications').set(auth(chanan));
    expect(res.body.data[0].message).toBe('เหตุผล: สูตรซ้ำกับที่มีอยู่แล้ว — ซ้ำกับสูตร #2');
  });

  test('admin resolves a report → the reporter gets the reply', async () => {
    await api().patch('/api/admin/reports/1').set(auth(admin)).send({ status: 'resolved', adminReply: 'แจ้งเจ้าของสูตรแล้ว' });
    const res = await api().get('/api/notifications').set(auth(flim));
    expect(res.body.data[0]).toMatchObject({ type: 'report_resolved', reportId: 1, message: 'แจ้งเจ้าของสูตรแล้ว' });
  });

  test('comment on my recipe / reply to my comment', async () => {
    // flim comments on meepooh's recipe 1 → meepooh notified
    const c = await api().post('/api/recipes/1/comments').set(auth(flim)).send({ text: 'น่ากินมาก' });
    let res = await api().get('/api/notifications').set(auth(meepooh));
    expect(res.body.data[0]).toMatchObject({ type: 'recipe_comment', commentId: c.body.data.id, message: 'น่ากินมาก' });

    // meepooh replies to flim → flim notified (comment_reply), meepooh not notified about herself
    const before = res.body.pagination.total;
    await api().post('/api/recipes/1/comments').set(auth(meepooh)).send({ text: 'ขอบคุณจ้า', parentId: c.body.data.id });
    res = await api().get('/api/notifications').set(auth(flim));
    expect(res.body.data[0]).toMatchObject({ type: 'comment_reply', message: 'ขอบคุณจ้า' });
    expect((await api().get('/api/notifications').set(auth(meepooh))).body.pagination.total).toBe(before);
  });

  test('admin deletes a comment with a reason → the author sees the reason', async () => {
    const c = await api().post('/api/recipes/2/comments').set(auth(flim)).send({ text: 'สแปม ๆ' });
    const del = await api().delete(`/api/comments/${c.body.data.id}`).set(auth(admin)).send({ reason: 'คำไม่สุภาพ' });
    expect(del.status).toBe(200);
    const res = await api().get('/api/notifications').set(auth(flim));
    expect(res.body.data[0]).toMatchObject({
      type: 'comment_deleted',
      message: 'เหตุผล: คำไม่สุภาพ — ความคิดเห็น: "สแปม ๆ"',
    });
  });

  test('comment delete reason must be text ≤ 255', async () => {
    const c = await api().post('/api/recipes/2/comments').set(auth(flim)).send({ text: 'ทดสอบ' });
    expect((await api().delete(`/api/comments/${c.body.data.id}`).set(auth(admin)).send({ reason: 123 })).status).toBe(400);
    expect((await api().delete(`/api/comments/${c.body.data.id}`).set(auth(admin)).send({ reason: 'ก'.repeat(256) })).status).toBe(400);
  });

  test('admin deletes my comment → I am told', async () => {
    await api().delete('/api/comments/5').set(auth(admin)); // comment 5 is not's
    const notTok = await tokenFor('not');
    const res = await api().get('/api/notifications').set(auth(notTok));
    expect(res.body.data[0]).toMatchObject({ type: 'comment_deleted', commentId: 5 });
  });
});
