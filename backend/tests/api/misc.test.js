const { api, pool } = require('./helpers');

afterAll(() => pool.end());

test('GET /api/health', async () => {
  const res = await api().get('/api/health');
  expect(res.status).toBe(200);
  expect(res.body.data.status).toBe('ok');
});

test('GET /api/lookups returns categories and equipment', async () => {
  const res = await api().get('/api/lookups');
  expect(res.status).toBe(200);
  expect(res.body.data.categories.map((c) => c.code)).toEqual(['rice', 'noodles', 'snack', 'drink']);
  expect(res.body.data.equipment.map((e) => e.code)).toEqual(['microwave', 'rice_cooker', 'electric_pot', 'no_heat', 'pan']);
});

test('unknown route returns JSON 404', async () => {
  const res = await api().get('/api/nope');
  expect(res.status).toBe(404);
  expect(res.body.error.code).toBe('ROUTE_NOT_FOUND');
});

test('missing upload file returns 404 JSON', async () => {
  const res = await api().get('/uploads/recipes/nope.png');
  expect(res.status).toBe(404);
});
