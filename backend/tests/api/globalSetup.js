require('../setupEnv');
const { setupDatabase } = require('../../scripts/db-setup');

module.exports = async () => {
  await setupDatabase({ database: process.env.DB_NAME, quiet: true });
};
