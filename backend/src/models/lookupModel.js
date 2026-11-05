const { pool } = require('../config/db');

const LookupModel = {
  async categories() {
    const [rows] = await pool.query(`SELECT id, code, name FROM categories ORDER BY id`);
    return rows;
  },

  async equipment() {
    const [rows] = await pool.query(`SELECT id, code, name FROM equipment ORDER BY id`);
    return rows;
  },

  async categoryExists(id) {
    const [rows] = await pool.query(`SELECT 1 FROM categories WHERE id = ?`, [id]);
    return rows.length > 0;
  },

  /** Returns the subset of ids that do NOT exist. */
  async missingEquipment(ids) {
    if (!ids.length) return [];
    const [rows] = await pool.query(`SELECT id FROM equipment WHERE id IN (?)`, [ids]);
    const found = new Set(rows.map((r) => r.id));
    return ids.filter((id) => !found.has(id));
  },
};

module.exports = LookupModel;
