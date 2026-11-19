const { api, pool, resetDb, tokenFor, auth } = require('./helpers');

// seed: report #1 (flim, recipe 6, open) · report #2 (benz, bug, resolved with a reply)
let chanan, flim, admin;
beforeAll(async () => {
  await resetDb();
  [chanan, flim, admin] = await Promise.all(['chanan', 'flim', 'admin'].map((u) => tokenFor(u)));
});
afterAll(() => pool.end());

describe('user side', () => {
  test('categories for the form', async () => {
    const res = await api().get('/api/reports/categories').set(auth(chanan));
    expect(res.body.data.map((c) => c.key)).toEqual(['recipe', 'comment', 'user', 'bug', 'other']);
  });

  let reportId;
  test('send a report about a recipe', async () => {
    const res = await api().post('/api/reports').set(auth(chanan))
      .send({ category: 'recipe', subject: 'ไข่ตุ๋นถ้วยนม', detail: 'ใช้ไฟ 300 วัตต์ไม่สุกครับ', recipeId: 5 });
    expect(res.status).toBe(201);
    reportId = res.body.data.id;
    expect(res.body.data).toMatchObject({
      category: 'recipe', categoryLabel: 'สูตรอาหารไม่เหมาะสม', status: 'open', resolved: false,
      recipe: { id: 5, title: 'ไข่ตุ๋นถ้วยนม' }, reporter: { username: 'chanan' }, adminReply: null,
    });
    expect(res.body.data.reporter).not.toHaveProperty('email');
  });

  test('report about a comment and about a user', async () => {
    expect((await api().post('/api/reports').set(auth(chanan)).send({ category: 'comment', detail: 'คำไม่สุภาพ', commentId: 5 })).status).toBe(201);
    expect((await api().post('/api/reports').set(auth(chanan)).send({ category: 'user', detail: 'โพสต์สแปม', reportedUserId: 6 })).status).toBe(201);
  });

  test('validation: category, detail ≥ 5 chars, linked item must exist', async () => {
    const a = await api().post('/api/reports').set(auth(chanan)).send({ category: 'x', detail: 'abc' });
    expect(a.status).toBe(400);
    expect(Object.keys(a.body.error.details)).toEqual(expect.arrayContaining(['category', 'detail']));
    const b = await api().post('/api/reports').set(auth(chanan)).send({ category: 'recipe', detail: 'abcdef', recipeId: 999 });
    expect(b.status).toBe(400);
    expect(b.body.error.details).toHaveProperty('recipeId');
  });

  test('"my reports" shows only my own, newest first', async () => {
    const res = await api().get('/api/reports/mine').set(auth(chanan));
    expect(res.body.pagination.total).toBe(3);
    expect(res.body.data[0].category).toBe('user');
    expect(res.body.data.every((r) => r.reporter.username === 'chanan')).toBe(true);
    const flims = await api().get('/api/reports/mine').set(auth(flim));
    expect(flims.body.pagination.total).toBe(1);
  });

  test('normal users cannot open the admin report screens', async () => {
    expect((await api().get('/api/admin/reports').set(auth(chanan))).status).toBe(403);
    expect((await api().patch(`/api/admin/reports/${reportId}`).set(auth(chanan)).send({ status: 'resolved' })).status).toBe(403);
  });
});

describe('admin side', () => {
  test('list with counts; open ones first; reporter email visible to admin', async () => {
    const res = await api().get('/api/admin/reports').set(auth(admin));
    expect(res.body.counts).toMatchObject({ all: 5, open: 4, resolved: 1 });
    // แยกประเภท: recipe = seed #1 + chanan's · bug = seed #2 (resolved)
    expect(res.body.counts.byCategory.recipe).toEqual({ all: 2, open: 2, resolved: 0 });
    expect(res.body.counts.byCategory.bug).toEqual({ all: 1, open: 0, resolved: 1 });
    expect(Object.keys(res.body.counts.byCategory)).toEqual(['recipe', 'comment', 'user', 'bug', 'other']);
    expect(res.body.data[0].status).toBe('open');
    expect(res.body.data.at(-1).status).toBe('resolved');
    expect(res.body.data[0].reporter).toHaveProperty('email');
  });

  test('filter by status', async () => {
    const open = await api().get('/api/admin/reports?status=open').set(auth(admin));
    expect(open.body.data.every((r) => r.status === 'open')).toBe(true);
    const done = await api().get('/api/admin/reports?status=resolved').set(auth(admin));
    expect(done.body.data[0].adminReply).toMatch(/แก้ไขแล้ว/);
  });

  test('overview shows the open-report count', async () => {
    const res = await api().get('/api/admin/overview').set(auth(admin));
    expect(res.body.data.reports).toMatchObject({ all: 5, open: 4, resolved: 1 });
  });

  test('reply + mark resolved, then the reporter sees it', async () => {
    const res = await api().patch('/api/admin/reports/1').set(auth(admin))
      .send({ status: 'resolved', adminReply: 'ตรวจสอบแล้ว แจ้งเจ้าของสูตรให้เพิ่มเวลาต้มแล้ว' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ status: 'resolved', resolved: true, handledBy: { id: 1 } });
    expect(res.body.data.resolvedAt).not.toBeNull();
    const mine = await api().get('/api/reports/mine').set(auth(flim));
    expect(mine.body.data[0]).toMatchObject({ status: 'resolved', adminReply: expect.stringContaining('ตรวจสอบแล้ว') });
  });

  test('a resolved report is final: cannot reopen or change it (409)', async () => {
    const reopen = await api().patch('/api/admin/reports/1').set(auth(admin)).send({ status: 'open' });
    expect(reopen.status).toBe(409);
    expect(reopen.body.error.code).toBe('REPORT_RESOLVED');
    const reply = await api().patch('/api/admin/reports/1').set(auth(admin)).send({ adminReply: 'แก้ข้อความ' });
    expect(reply.status).toBe(409);
    const still = await api().get('/api/admin/reports/1').set(auth(admin));
    expect(still.body.data).toMatchObject({ status: 'resolved', adminReply: expect.stringContaining('ตรวจสอบแล้ว') });
  });

  test('cannot report your own recipe / comment / yourself', async () => {
    const chananToken = chanan; // chanan (id 2) owns recipe 2 and comment 1
    const a = await api().post('/api/reports').set(auth(chananToken)).send({ category: 'recipe', detail: 'ทดสอบรายงาน', recipeId: 2 });
    const b = await api().post('/api/reports').set(auth(chananToken)).send({ category: 'comment', detail: 'ทดสอบรายงาน', commentId: 1 });
    const c = await api().post('/api/reports').set(auth(chananToken)).send({ category: 'user', detail: 'ทดสอบรายงาน', reportedUserId: 2 });
    expect([a.status, b.status, c.status]).toEqual([400, 400, 400]);
    expect(a.body.error.details).toHaveProperty('recipeId');
    expect(b.body.error.details).toHaveProperty('commentId');
    expect(c.body.error.details).toHaveProperty('reportedUserId');
  });

  test('update needs status or adminReply; unknown id is 404', async () => {
    expect((await api().patch('/api/admin/reports/1').set(auth(admin)).send({})).status).toBe(400);
    expect((await api().patch('/api/admin/reports/999').set(auth(admin)).send({ status: 'resolved' })).status).toBe(404);
  });

  test('report keeps its history when the reported recipe is deleted', async () => {
    await api().delete('/api/admin/recipes/5').set(auth(admin)).send({ reason: 'inappropriate' });
    const list = await api().get('/api/admin/reports?category=recipe').set(auth(admin));
    const r = list.body.data.find((x) => x.subject === 'ไข่ตุ๋นถ้วยนม');
    expect(r).toBeDefined();
    expect(r.recipe).toBeNull();
  });

  test('delete a report', async () => {
    expect((await api().delete('/api/admin/reports/2').set(auth(admin))).status).toBe(204);
    expect((await api().get('/api/admin/reports/2').set(auth(admin))).status).toBe(404);
  });
});

describe('reported comment details (admin)', () => {
  test('a comment report tells the admin where the comment is and who wrote it', async () => {
    const sent = await api().post('/api/reports').set(auth(chanan)).send({ category: 'comment', detail: 'คำไม่สุภาพมาก', commentId: 4 });
    expect(sent.status).toBe(201);
    const res = await api().get(`/api/admin/reports/${sent.body.data.id}`).set(auth(admin));
    expect(res.body.data.comment).toMatchObject({
      id: 4, recipeId: 1, recipeTitle: 'ข้าวไข่ข้นไมโครเวฟ', parentId: null,
      author: { id: 5, username: 'flim' },
    });
    // once the comment is deleted the report keeps its history but comment becomes null
    await api().delete('/api/comments/4').set(auth(admin)).send({ reason: 'ไม่สุภาพ' });
    const after = await api().get(`/api/admin/reports/${sent.body.data.id}`).set(auth(admin));
    expect(after.body.data.comment).toBeNull();
  });
});
