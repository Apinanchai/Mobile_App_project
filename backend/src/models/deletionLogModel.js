const { pool } = require('../config/db');

const REASONS = ['duplicate', 'not_food', 'inappropriate', 'other'];

const DeletionLogModel = {
  REASONS,

  async create(conn, { recipeId, recipeTitle, ownerId, adminId, reason, note }) {
    const [res] = await conn.query(
      `INSERT INTO recipe_deletion_logs (recipe_id, recipe_title, owner_id, admin_id, reason, note)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [recipeId, recipeTitle, ownerId, adminId, reason, note]
    );
    return res.insertId;
  },

  async list({ limit, offset }) {
    const [[{ total }]] = await pool.query(`SELECT COUNT(*) AS total FROM recipe_deletion_logs`);
    const [rows] = await pool.query(
      `SELECT l.*, o.username AS owner_username, o.display_name AS owner_display_name,
              a.username AS admin_username, a.display_name AS admin_display_name
         FROM recipe_deletion_logs l
         LEFT JOIN users o ON o.id = l.owner_id
         LEFT JOIN users a ON a.id = l.admin_id
        ORDER BY l.deleted_at DESC, l.id DESC
        LIMIT ? OFFSET ?`,
      [limit, offset]
    );
    return {
      total: Number(total),
      items: rows.map((r) => ({
        id: r.id,
        recipeId: r.recipe_id,
        recipeTitle: r.recipe_title,
        owner: r.owner_id ? { id: r.owner_id, username: r.owner_username, displayName: r.owner_display_name } : null,
        admin: r.admin_id ? { id: r.admin_id, username: r.admin_username, displayName: r.admin_display_name } : null,
        reason: r.reason,
        note: r.note,
        deletedAt: r.deleted_at,
      })),
    };
  },
};

module.exports = DeletionLogModel;
