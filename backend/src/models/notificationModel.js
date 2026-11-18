const { pool } = require('../config/db');

const TYPES = ['recipe_deleted', 'report_resolved', 'recipe_comment', 'comment_reply', 'comment_deleted'];

const SELECT = `
  SELECT n.*, a.username AS actor_username, a.display_name AS actor_display_name, a.avatar_url AS actor_avatar_url
    FROM notifications n
    LEFT JOIN users a ON a.id = n.actor_id`;

function toNotification(row) {
  return {
    id: row.id,
    type: row.type,
    title: row.title,
    message: row.message,
    actor: row.actor_id
      ? { id: row.actor_id, username: row.actor_username, displayName: row.actor_display_name, avatarUrl: row.actor_avatar_url }
      : null,
    recipeId: row.recipe_id,
    commentId: row.comment_id,
    reportId: row.report_id,
    isRead: Boolean(row.is_read),
    createdAt: row.created_at,
  };
}

const cut = (text, max) => (text == null ? null : String(text).slice(0, max));

const NotificationModel = {
  TYPES,
  toNotification,

  /**
   * Create one notification. `conn` lets callers write it inside their own
   * transaction (e.g. admin deleting a recipe). Nothing is sent to yourself.
   */
  async create({ userId, type, title, message = null, actorId = null, recipeId = null, commentId = null, reportId = null }, conn = pool) {
    if (!userId || userId === actorId) return null;
    const [res] = await conn.query(
      `INSERT INTO notifications (user_id, type, title, message, actor_id, recipe_id, comment_id, report_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [userId, type, cut(title, 120), cut(message, 500), actorId, recipeId, commentId, reportId]
    );
    return res.insertId;
  },

  async listForUser(userId, { unreadOnly = false, limit, offset }) {
    const where = unreadOnly ? 'n.user_id = ? AND n.is_read = 0' : 'n.user_id = ?';
    const [[{ total }]] = await pool.query(`SELECT COUNT(*) AS total FROM notifications n WHERE ${where}`, [userId]);
    const [rows] = await pool.query(
      `${SELECT} WHERE ${where} ORDER BY n.created_at DESC, n.id DESC LIMIT ? OFFSET ?`,
      [userId, limit, offset]
    );
    return { total: Number(total), items: rows.map(toNotification) };
  },

  async unreadCount(userId) {
    const [[{ n }]] = await pool.query(
      `SELECT COUNT(*) AS n FROM notifications WHERE user_id = ? AND is_read = 0`,
      [userId]
    );
    return Number(n);
  },

  async findForUser(id, userId) {
    const [rows] = await pool.query(`${SELECT} WHERE n.id = ? AND n.user_id = ? LIMIT 1`, [id, userId]);
    return rows[0] ? toNotification(rows[0]) : null;
  },

  /** Returns true if the notification exists and belongs to the user. */
  async markRead(id, userId) {
    const [res] = await pool.query(`UPDATE notifications SET is_read = 1 WHERE id = ? AND user_id = ?`, [id, userId]);
    return res.affectedRows > 0;
  },

  /** Returns how many were changed from unread to read. */
  async markAllRead(userId) {
    const [res] = await pool.query(`UPDATE notifications SET is_read = 1 WHERE user_id = ? AND is_read = 0`, [userId]);
    return res.affectedRows;
  },

  async remove(id, userId) {
    const [res] = await pool.query(`DELETE FROM notifications WHERE id = ? AND user_id = ?`, [id, userId]);
    return res.affectedRows > 0;
  },
};

module.exports = NotificationModel;
