const app = require('./app');
const env = require('./config/env');
const { pool } = require('./config/db');
const { describeDbError } = require('../scripts/db-setup');

async function start() {
  try {
    await pool.query('SELECT 1');
  } catch (err) {
    console.error('✖ Cannot connect to MySQL:', describeDbError(err));
    console.error('  Check DB_* values in .env, then run: npm run db:setup');
    process.exit(1);
  }
  app.listen(env.port, () => {
    console.log(`✔ Dorm Kitchen API running at http://localhost:${env.port}/api`);
  });
}

start();
