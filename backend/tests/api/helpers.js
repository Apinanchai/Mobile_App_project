const request = require('supertest');
const app = require('../../src/app');
const { pool } = require('../../src/config/db');
const { setupDatabase } = require('../../scripts/db-setup');

const api = () => request(app);

/** Reset the test DB to the seed data (call in beforeAll of each file). */
const resetDb = () => setupDatabase({ database: process.env.DB_NAME, quiet: true });

const tokens = {};
async function tokenFor(username, password = 'Password123') {
  const res = await api().post('/api/auth/login').send({ username, password });
  if (res.status !== 200) throw new Error(`login ${username} failed: ${res.status} ${JSON.stringify(res.body)}`);
  tokens[username] = res.body.data.token;
  return tokens[username];
}

const auth = (token) => ({ Authorization: `Bearer ${token}` });

/** A valid recipe payload; override fields per test. */
const recipePayload = (over = {}) => ({
  title: 'โจ๊กหม้อหุงข้าว',
  description: 'โจ๊กร้อน ๆ ทำง่ายในหม้อหุงข้าว',
  categoryId: 1,
  equipmentIds: [2],
  otherEquipment: 'ทัพพี',
  cookTimeMin: 20,
  costBaht: 25,
  servings: 1,
  tip: 'ใส่ขิงซอยจะหอมขึ้น',
  ingredients: [
    { name: 'ข้าวสวย', amount: '1 ถ้วย' },
    { name: 'น้ำเปล่า', amount: '2 ถ้วย' },
  ],
  steps: [
    { title: 'ใส่ข้าวและน้ำ', instruction: 'ใส่ข้าวและน้ำลงหม้อหุงข้าว' },
    { title: 'กดหุง', instruction: 'กดหุงและคนเป็นระยะ 20 นาที' },
  ],
  ...over,
});

module.exports = { api, pool, resetDb, tokenFor, auth, recipePayload };
