const { api, pool, resetDb, tokenFor, auth, recipePayload } = require('./helpers');

let chanan, meepooh, adminTok;
beforeAll(async () => {
  await resetDb();
  [chanan, meepooh, adminTok] = await Promise.all([tokenFor('chanan'), tokenFor('meepooh'), tokenFor('admin')]);
});
afterAll(() => pool.end());

describe('GET /api/recipes (feed / search / filter)', () => {
  test('requires login', async () => {
    expect((await api().get('/api/recipes')).status).toBe(401);
  });

  test('returns a paginated list, newest first', async () => {
    const res = await api().get('/api/recipes').set(auth(chanan));
    expect(res.status).toBe(200);
    expect(res.body.pagination).toMatchObject({ page: 1, total: 6 });
    const dates = res.body.data.map((r) => new Date(r.createdAt).getTime());
    expect(dates).toEqual([...dates].sort((a, b) => b - a));
    const card = res.body.data[0];
    expect(card).toEqual(expect.objectContaining({
      id: expect.any(Number), title: expect.any(String), cookTimeMin: expect.any(Number),
      costBaht: expect.any(Number), category: expect.any(Object), equipment: expect.any(Array),
      author: expect.objectContaining({ displayName: expect.any(String) }),
      isOwner: expect.any(Boolean), isFavorite: expect.any(Boolean),
    }));
    expect(card.author.email).toBeUndefined(); // no emails for normal users
  });

  test('limit + page work', async () => {
    const res = await api().get('/api/recipes?limit=2&page=2').set(auth(chanan));
    expect(res.body.data).toHaveLength(2);
    expect(res.body.pagination).toMatchObject({ page: 2, limit: 2, total: 6, totalPages: 3 });
  });

  test('q searches titles (screen 06: "ไข่")', async () => {
    const res = await api().get('/api/recipes').query({ q: 'ไข่' }).set(auth(chanan));
    const titles = res.body.data.map((r) => r.title);
    expect(titles).toEqual(expect.arrayContaining(['ข้าวไข่ข้นไมโครเวฟ', 'ข้าวไข่ข้นนมสด', 'ข้าวไข่ดาวน้ำ', 'ไข่ตุ๋นถ้วยนม']));
  });

  test('q also matches ingredient names', async () => {
    const res = await api().get('/api/recipes').query({ q: 'นมสด' }).set(auth(chanan));
    const titles = res.body.data.map((r) => r.title);
    expect(titles).toContain('ข้าวไข่ข้นไมโครเวฟ'); // has นมสด as ingredient, not in title
  });

  test('q with LIKE wildcards is treated literally', async () => {
    const res = await api().get('/api/recipes').query({ q: '%' }).set(auth(chanan));
    expect(res.body.pagination.total).toBe(0);
  });

  test('filter by equipment (any of)', async () => {
    const res = await api().get('/api/recipes?equipment=3').set(auth(chanan));
    expect(res.body.data.map((r) => r.title).sort()).toEqual(['มาม่าต้มยำนมสด', 'เต้าหู้ซีอิ๊วง่าย ๆ'].sort());
    const both = await api().get('/api/recipes?equipment=1,3').set(auth(chanan));
    expect(both.body.pagination.total).toBe(6);
  });

  test('filter by maxCost, maxTime and category together', async () => {
    const res = await api().get('/api/recipes?maxCost=30&maxTime=10&category=1').set(auth(chanan));
    expect(res.body.data.map((r) => r.title)).toEqual(['ข้าวไข่ดาวน้ำ']);
  });

  test('sort=cost_desc / time_desc order from high to low', async () => {
    const c = (await api().get('/api/recipes?sort=cost_desc').set(auth(chanan))).body.data.map((r) => r.costBaht);
    expect(c).toEqual([...c].sort((a, b) => b - a));
    const t = (await api().get('/api/recipes?sort=time_desc').set(auth(chanan))).body.data.map((r) => r.cookTimeMin);
    expect(t).toEqual([...t].sort((a, b) => b - a));
  });

  test('easy=true shows only recipes tagged "ทำง่าย"', async () => {
    const res = await api().get('/api/recipes?easy=true').set(auth(chanan));
    expect(res.body.pagination.total).toBe(3);
    expect(res.body.data.every((r) => r.isEasy)).toBe(true);
  });

  test('sort=cost orders cheapest first', async () => {
    const res = await api().get('/api/recipes?sort=cost').set(auth(chanan));
    const costs = res.body.data.map((r) => r.costBaht);
    expect(costs).toEqual([...costs].sort((a, b) => a - b));
  });

  test('author=me lists only my recipes', async () => {
    const res = await api().get('/api/recipes?author=me').set(auth(chanan));
    expect(res.body.pagination.total).toBe(3);
    expect(res.body.data.every((r) => r.isOwner)).toBe(true);
  });

  test('empty result (screen 30B)', async () => {
    const res = await api().get('/api/recipes').query({ q: 'แซลมอน' }).set(auth(chanan));
    expect(res.status).toBe(200);
    expect(res.body.data).toEqual([]);
    expect(res.body.pagination.total).toBe(0);
  });
});

describe('GET /api/recipes/:id', () => {
  test('full detail with ordered ingredients and steps', async () => {
    const res = await api().get('/api/recipes/1').set(auth(chanan));
    expect(res.status).toBe(200);
    const r = res.body.data;
    expect(r.title).toBe('ข้าวไข่ข้นไมโครเวฟ');
    expect(r.ingredients[0]).toEqual({ name: 'ข้าวสวย', amount: '1 ถ้วย' });
    expect(r.steps.map((s) => s.stepNo)).toEqual([1, 2, 3]);
    expect(r.equipment).toEqual([{ id: 1, code: 'microwave', name: 'ไมโครเวฟ' }]);
    expect(r.otherEquipment).toBe('ชามทนความร้อน, ส้อม');
    expect(r.isOwner).toBe(false);      // owned by meepooh (screen 08)
    expect(r.isFavorite).toBe(true);    // chanan saved it
  });

  test('isOwner is true for the author (screen 09)', async () => {
    const res = await api().get('/api/recipes/2').set(auth(chanan));
    expect(res.body.data.isOwner).toBe(true);
  });

  test('404 for missing or invalid ids', async () => {
    expect((await api().get('/api/recipes/9999').set(auth(chanan))).status).toBe(404);
    expect((await api().get('/api/recipes/abc').set(auth(chanan))).status).toBe(404);
  });
});

describe('POST /api/recipes (create)', () => {
  let createdId;

  test('creates a recipe owned by the caller', async () => {
    const res = await api().post('/api/recipes').set(auth(chanan)).send(recipePayload());
    expect(res.status).toBe(201);
    createdId = res.body.data.id;
    expect(res.body.data).toMatchObject({
      title: 'โจ๊กหม้อหุงข้าว', isOwner: true, costBaht: 25,
      author: expect.objectContaining({ username: 'chanan' }),
    });
    expect(res.body.data.steps.map((s) => s.stepNo)).toEqual([1, 2]);
  });

  test('new recipe shows up in the feed for others', async () => {
    const res = await api().get('/api/recipes').set(auth(meepooh));
    expect(res.body.data[0].id).toBe(createdId);
    expect(res.body.data[0].isOwner).toBe(false);
  });

  test('isEasy and the new category "เครื่องดื่ม" / equipment "กระทะ" are saved', async () => {
    const res = await api().post('/api/recipes').set(auth(chanan))
      .send(recipePayload({ title: 'ชาไทยเย็น', categoryId: 4, equipmentIds: [5], isEasy: true }));
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({
      isEasy: true, category: { code: 'drink', name: 'เครื่องดื่ม' }, equipment: [{ code: 'pan', name: 'กระทะ' }],
      likeCount: 0, isLiked: false, commentCount: 0,
    });
  });

  test('ignores authorId sent by the client', async () => {
    const res = await api().post('/api/recipes').set(auth(chanan)).send(recipePayload({ authorId: 4 }));
    expect(res.body.data.author.username).toBe('chanan');
  });

  test('400 with field details when required fields are missing', async () => {
    const res = await api().post('/api/recipes').set(auth(chanan)).send({ title: '' });
    expect(res.status).toBe(400);
    expect(Object.keys(res.body.error.details)).toEqual(expect.arrayContaining(
      ['title', 'categoryId', 'cookTimeMin', 'costBaht', 'servings', 'equipmentIds', 'ingredients', 'steps']
    ));
  });

  test('400 for bad nested ingredient / step', async () => {
    const res = await api().post('/api/recipes').set(auth(chanan)).send(recipePayload({
      ingredients: [{ name: 'ไข่', amount: '' }],
      steps: [{ title: '', instruction: 'x' }],
    }));
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty(['ingredients[0].amount']);
    expect(res.body.error.details).toHaveProperty(['steps[0].title']);
  });

  test('400 for title over 80 characters (Thai counted per character)', async () => {
    const res = await api().post('/api/recipes').set(auth(chanan)).send(recipePayload({ title: 'ก'.repeat(81) }));
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('title');
  });

  test('400 for unknown category / equipment ids', async () => {
    const res = await api().post('/api/recipes').set(auth(chanan)).send(recipePayload({ categoryId: 99, equipmentIds: [1, 77] }));
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('categoryId');
    expect(res.body.error.details).toHaveProperty('equipmentIds');
  });
});

describe('PUT /api/recipes/:id (edit own recipe — screen 13)', () => {
  test('owner can replace the whole recipe, including step order', async () => {
    const res = await api().put('/api/recipes/2').set(auth(chanan)).send(recipePayload({
      title: 'ข้าวไข่ข้นนมสด (สูตรใหม่)',
      equipmentIds: [1, 2],
      steps: [
        { title: 'ขั้น B', instruction: 'ทำ B' },
        { title: 'ขั้น A', instruction: 'ทำ A' },
        { title: 'ขั้น C', instruction: 'ทำ C' },
      ],
    }));
    expect(res.status).toBe(200);
    expect(res.body.data.title).toBe('ข้าวไข่ข้นนมสด (สูตรใหม่)');
    expect(res.body.data.steps.map((s) => s.title)).toEqual(['ขั้น B', 'ขั้น A', 'ขั้น C']);
    expect(res.body.data.equipment.map((e) => e.id)).toEqual([1, 2]);
    expect(res.body.data.ingredients).toHaveLength(2);
  });

  test('another user gets 403', async () => {
    const res = await api().put('/api/recipes/2').set(auth(meepooh)).send(recipePayload());
    expect(res.status).toBe(403);
  });

  test('admin also cannot edit someone else’s recipe (out of scope)', async () => {
    const res = await api().put('/api/recipes/2').set(auth(adminTok)).send(recipePayload());
    expect(res.status).toBe(403);
  });

  test('404 for a recipe that does not exist', async () => {
    const res = await api().put('/api/recipes/9999').set(auth(chanan)).send(recipePayload());
    expect(res.status).toBe(404);
  });

  test('invalid payload leaves the recipe unchanged', async () => {
    const before = (await api().get('/api/recipes/2').set(auth(chanan))).body.data;
    const res = await api().put('/api/recipes/2').set(auth(chanan)).send(recipePayload({ steps: [] }));
    expect(res.status).toBe(400);
    const after = (await api().get('/api/recipes/2').set(auth(chanan))).body.data;
    expect(after.steps).toEqual(before.steps);
  });
});

describe('DELETE /api/recipes/:id (delete own recipe — screen 14)', () => {
  test('another user gets 403', async () => {
    expect((await api().delete('/api/recipes/1').set(auth(chanan))).status).toBe(403);
  });

  test('owner deletes; children and everyone’s favorites are removed', async () => {
    // meepooh (id 4) has favorited recipe 2 in the seed
    const res = await api().delete('/api/recipes/2').set(auth(chanan));
    expect(res.status).toBe(204);
    expect((await api().get('/api/recipes/2').set(auth(chanan))).status).toBe(404);

    const [[fav]] = await pool.query('SELECT COUNT(*) AS n FROM favorites WHERE recipe_id = 2');
    const [[ing]] = await pool.query('SELECT COUNT(*) AS n FROM recipe_ingredients WHERE recipe_id = 2');
    const [[st]] = await pool.query('SELECT COUNT(*) AS n FROM recipe_steps WHERE recipe_id = 2');
    expect([fav.n, ing.n, st.n].map(Number)).toEqual([0, 0, 0]);
  });

  test('deleting again gives 404', async () => {
    expect((await api().delete('/api/recipes/2').set(auth(chanan))).status).toBe(404);
  });
});

describe('POST /api/recipes/:id/image', () => {
  const PNG = Buffer.from(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    'base64'
  );

  test('owner can upload a PNG and then fetch it', async () => {
    const res = await api().post('/api/recipes/3/image').set(auth(chanan))
      .attach('image', PNG, { filename: 'food.png', contentType: 'image/png' });
    expect(res.status).toBe(200);
    // full URL so the app can use Image.network() directly
    expect(res.body.data.imageUrl).toMatch(/^http:\/\/127\.0\.0\.1:\d+\/uploads\/recipes\/.+\.png$/);
    const file = await api().get(new URL(res.body.data.imageUrl).pathname);
    expect(file.status).toBe(200);
    expect(file.headers['content-type']).toBe('image/png');
    const detail = await api().get('/api/recipes/3').set(auth(chanan));
    expect(new URL(detail.body.data.imageUrl).pathname).toBe(new URL(res.body.data.imageUrl).pathname);
    // the database keeps only the path
    const [[row]] = await pool.query('SELECT image_url FROM recipes WHERE id = 3');
    expect(row.image_url).toMatch(/^\/uploads\/recipes\/.+\.png$/);
  });

  test('rejects a non-image even if it claims to be a JPG', async () => {
    const res = await api().post('/api/recipes/3/image').set(auth(chanan))
      .attach('image', Buffer.from('not really an image'), { filename: 'x.jpg', contentType: 'image/jpeg' });
    expect(res.status).toBe(400);
    expect(res.body.error.details).toHaveProperty('image');
  });

  test('rejects files over 5 MB', async () => {
    const big = Buffer.concat([PNG, Buffer.alloc(5 * 1024 * 1024 + 1)]);
    const res = await api().post('/api/recipes/3/image').set(auth(chanan))
      .attach('image', big, { filename: 'big.png', contentType: 'image/png' });
    expect(res.status).toBe(400);
  });

  test('non-owner cannot upload', async () => {
    const res = await api().post('/api/recipes/3/image').set(auth(meepooh))
      .attach('image', PNG, { filename: 'food.png', contentType: 'image/png' });
    expect(res.status).toBe(403);
  });

  test('image URL follows the address the app used (emulator / phone)', async () => {
    const res = await api().get('/api/recipes/3').set(auth(chanan)).set('Host', '10.0.2.2:3000');
    expect(res.body.data.imageUrl).toMatch(/^http:\/\/10\.0\.2\.2:3000\/uploads\/recipes\//);
  });

  test('owner can remove the image', async () => {
    expect((await api().delete('/api/recipes/3/image').set(auth(chanan))).status).toBe(204);
    const detail = await api().get('/api/recipes/3').set(auth(chanan));
    expect(detail.body.data.imageUrl).toBeNull();
  });
});
