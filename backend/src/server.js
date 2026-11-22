const app = require('./app');
const env = require('./config/env');
const { pool } = require('./config/db');
const { describeDbError } = require('../scripts/db-setup');

/**
 * Columns added after the first release. If the local database was created
 * with an older schema.sql, stop with a clear message instead of failing
 * later with "Unknown column ..." on every login.
 */
const REQUIRED_COLUMNS = [
  ['users', 'token_version'],
  ['recipes', 'is_easy'],
  ['comments', 'body'],
  ['notifications', 'is_read'],
  ['reports', 'status'],
  ['reports', 'target_owner_id'],
];

async function checkSchema() {
  const missing = [];
  for (const [table, column] of REQUIRED_COLUMNS) {
    const [rows] = await pool.query(
      `SELECT 1 FROM information_schema.columns
        WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?`,
      [table, column]
    );
    if (!rows.length) missing.push(`${table}.${column}`);
  }
  return missing;
}

async function start() {
  try {
    await pool.query('SELECT 1');
  } catch (err) {
    console.error('✖ Cannot connect to MySQL:', describeDbError(err));
    console.error('  Check DB_* values in .env, then run: npm run db:setup');
    process.exit(1);
  }

  const missing = await checkSchema().catch(() => ['(users table)']);
  if (missing.length) {
    console.error(`✖ ฐานข้อมูลเป็นโครงสร้างเวอร์ชันเก่า — ขาด ${missing.join(', ')}`);
    console.error('  รัน: npm run db:setup   (สร้างตารางใหม่ + ข้อมูลตัวอย่าง แล้วค่อย npm run dev)');
    process.exit(1);
  }

  app.listen(env.port, () => {
    console.log(`✔ Dorm Kitchen API running at http://localhost:${env.port}/api`);
  });
}

start();
