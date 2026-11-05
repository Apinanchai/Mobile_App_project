/**
 * Creates the database (if needed), then runs schema.sql and seed.sql.
 * WARNING: drops and recreates all Dorm Kitchen tables.
 *
 *   npm run db:setup            -> schema + seed
 *   npm run db:setup -- --no-seed -> schema only
 */
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');
require('dotenv').config({ quiet: true });

async function setupDatabase({ database, seed = true, quiet = false } = {}) {
  const dbName = database || process.env.DB_NAME || 'dorm_kitchen';
  if (!/^[A-Za-z0-9_]+$/.test(dbName)) throw new Error(`Invalid DB name: ${dbName}`);

  const conn = await mysql.createConnection({
    host: process.env.DB_HOST || 'localhost',
    port: Number(process.env.DB_PORT) || 3306,
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || '',
    multipleStatements: true,
    charset: 'utf8mb4',
  });

  try {
    await conn.query(
      `CREATE DATABASE IF NOT EXISTS \`${dbName}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`
    );
    await conn.query(`USE \`${dbName}\``);

    const dir = path.join(__dirname, '..', 'database');
    await conn.query(fs.readFileSync(path.join(dir, 'schema.sql'), 'utf8'));
    if (seed) await conn.query(fs.readFileSync(path.join(dir, 'seed.sql'), 'utf8'));

    if (!quiet) console.log(`✔ Database "${dbName}" ready${seed ? ' (with sample data)' : ''}`);
  } finally {
    await conn.end();
  }
}

if (require.main === module) {
  setupDatabase({ seed: !process.argv.includes('--no-seed') }).catch((err) => {
    console.error('✖ DB setup failed:', describeDbError(err));
    process.exit(1);
  });
}

/** Turn mysql2 / network errors into a readable hint (some have an empty message). */
function describeDbError(err) {
  const code = err.code || (err.errors && err.errors[0] && err.errors[0].code);
  const host = `${process.env.DB_HOST || 'localhost'}:${process.env.DB_PORT || 3306}`;
  const hints = {
    ECONNREFUSED: `เชื่อมต่อ MySQL ที่ ${host} ไม่ได้ — เปิด XAMPP แล้วกด Start ที่ MySQL หรือยัง?`,
    ER_ACCESS_DENIED_ERROR: 'DB_USER / DB_PASSWORD ใน .env ไม่ถูกต้อง',
    ENOTFOUND: `ไม่พบเครื่อง ${host} — ตรวจ DB_HOST ใน .env`,
    ETIMEDOUT: `เชื่อมต่อ ${host} หมดเวลา — ตรวจ DB_HOST / DB_PORT ใน .env`,
  };
  return `${code || ''} ${hints[code] || err.message || String(err)}`.trim();
}

module.exports = { setupDatabase, describeDbError };
