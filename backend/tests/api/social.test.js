const { api, pool, resetDb, tokenFor, auth } = require('./helpers');

// seed: recipe 1 has 4 likes (chanan, meepooh, not, flim) and 4 comments:
//   #1 chanan -> #2 meepooh (reply to chanan) -> #3 chanan (reply to meepooh) ; #4 flim
let chanan, meepooh, benz, admin;
beforeAll(async () => {
  await resetDb();
  [chanan, meepooh, benz, admin] = await Promise.all(['chanan', 'meepooh', 'benz', 'admin'].map((u) => tokenFor(u)));
});
afterAll(() => pool.end());

describe('recipe likes', () => {
  test('cards and detail show likeCount / isLiked / commentCount', async () => {
    const list = await api().get('/api/recipes').set(auth(chanan));
    const r1 = list.body.data.find((r) => r.id === 1);
    expect(r1).toMatchObject({ likeCount: 4, isLiked: true, commentCount: 4 });
    const detail = await api().get('/api/recipes/1').set(auth(benz));
    expect(detail.body.data).toMatchObject({ likeCount: 4, isLiked: false });
  });

  test('like is idempotent and returns the new count', async () => {
    const a = await api().put('/api/recipes/1/like').set(auth(benz));
    const b = await api().put('/api/recipes/1/like').set(auth(benz));
    expect(a.body.data).toEqual({ recipeId: 1, isLiked: true, likeCount: 5 });
    expect(b.body.data.likeCount).toBe(5);
  });

  test('unlike', async () => {
    const res = await api().delete('/api/recipes/1/like').set(auth(benz));
    expect(res.body.data).toEqual({ recipeId: 1, isLiked: false, likeCount: 4 });
  });

  test('404 for a missing recipe, 401 without login', async () => {
    expect((await api().put('/api/recipes/999/like').set(auth(benz))).status).toBe(404);
    expect((await api().put('/api/recipes/1/like')).status).toBe(401);
  });

  test('sort=popular puts the most-liked recipe first', async () => {
    const res = await api().get('/api/recipes?sort=popular').set(auth(benz));
    const counts = res.body.data.map((r) => r.likeCount);
    expect(counts).toEqual([...counts].sort((x, y) => y - x));
    expect(res.body.data[0].id).toBe(1);
  });
});

describe('comments', () => {
  test('thread comes back as a tree, oldest first, with replyTo', async () => {
    const res = await api().get('/api/recipes/1/comments').set(auth(chanan));
    expect(res.status).toBe(200);
    expect(res.body.total).toBe(4);
    const [c1, c4] = res.body.data;
    expect([c1.id, c4.id]).toEqual([1, 4]);
    expect(c1).toMatchObject({ text: 'ทำตามแล้วอร่อยมาก ไข่นุ่มจริง ๆ', isMine: true, likeCount: 2, replyTo: null });
    expect(c1.replies[0]).toMatchObject({ id: 2, replyTo: { displayName: 'Chanan' }, isMine: false });
    expect(c1.replies[0].replies[0]).toMatchObject({ id: 3, replyTo: { displayName: 'Meepooh' } });
    expect(c1.author).not.toHaveProperty('email');
  });

  let newId;
  test('add a top-level comment (goes to the bottom)', async () => {
    const res = await api().post('/api/recipes/1/comments').set(auth(benz)).send({ text: '  เพิ่งลองทำ อร่อยค่ะ  ' });
    expect(res.status).toBe(201);
    newId = res.body.data.id;
    expect(res.body.data).toMatchObject({ text: 'เพิ่งลองทำ อร่อยค่ะ', parentId: null, isMine: true, replies: [] });
    const list = await api().get('/api/recipes/1/comments').set(auth(benz));
    expect(list.body.data.at(-1).id).toBe(newId);
  });

  test('reply to a reply (nested) — replyTo is that comment\'s author', async () => {
    const res = await api().post('/api/recipes/1/comments').set(auth(meepooh)).send({ text: 'ขอบคุณที่ลองนะ', parentId: newId });
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ parentId: newId, replyTo: { displayName: 'Benz' } });
  });

  test('cannot reply to a comment of another recipe / missing parent', async () => {
    const res = await api().post('/api/recipes/1/comments').set(auth(benz)).send({ text: 'x', parentId: 5 }); // #5 is on recipe 2
    expect(res.status).toBe(400);
    expect((await api().post('/api/recipes/1/comments').set(auth(benz)).send({ text: 'x', parentId: 9999 })).status).toBe(400);
  });

  test('empty / too long text is rejected', async () => {
    expect((await api().post('/api/recipes/1/comments').set(auth(benz)).send({ text: '  ' })).status).toBe(400);
    expect((await api().post('/api/recipes/1/comments').set(auth(benz)).send({ text: 'ก'.repeat(501) })).status).toBe(400);
  });

  test('edit own comment marks it as edited; others get 403', async () => {
    const res = await api().patch(`/api/comments/${newId}`).set(auth(benz)).send({ text: 'แก้แล้ว' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ text: 'แก้แล้ว', isEdited: true });
    expect((await api().patch(`/api/comments/${newId}`).set(auth(chanan)).send({ text: 'x' })).status).toBe(403);
  });

  test('like / unlike a comment', async () => {
    const a = await api().put('/api/comments/4/like').set(auth(benz));
    expect(a.body.data).toEqual({ commentId: 4, isLiked: true, likeCount: 2 });
    const b = await api().delete('/api/comments/4/like').set(auth(benz));
    expect(b.body.data).toEqual({ commentId: 4, isLiked: false, likeCount: 1 });
  });

  test('deleting a comment also deletes its replies', async () => {
    expect((await api().delete(`/api/comments/${newId}`).set(auth(chanan))).status).toBe(403);
    const res = await api().delete(`/api/comments/${newId}`).set(auth(benz));
    expect(res.body.data).toEqual({ deletedCommentId: newId, deletedCount: 2 });
    const list = await api().get('/api/recipes/1/comments').set(auth(benz));
    expect(list.body.total).toBe(4);
  });

  test('admin can delete someone else\'s comment', async () => {
    const res = await api().delete('/api/comments/4').set(auth(admin));
    expect(res.status).toBe(200);
    expect((await api().get('/api/recipes/1/comments').set(auth(admin))).body.total).toBe(3);
  });

  test('deleting a recipe removes its likes and comments', async () => {
    // recipe 2 (owner chanan) has 1 comment and 2 likes in the seed
    expect((await api().delete('/api/recipes/2').set(auth(chanan))).status).toBe(204);
    const [[c]] = await pool.query('SELECT COUNT(*) AS n FROM comments WHERE recipe_id = 2');
    const [[l]] = await pool.query('SELECT COUNT(*) AS n FROM recipe_likes WHERE recipe_id = 2');
    expect([Number(c.n), Number(l.n)]).toEqual([0, 0]);
  });
});
