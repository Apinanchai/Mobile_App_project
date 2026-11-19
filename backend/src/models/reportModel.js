const { pool } = require('../config/db');

const CATEGORIES = [
  { key: 'recipe', label: 'สูตรอาหารไม่เหมาะสม' },
  { key: 'comment', label: 'ความคิดเห็นไม่เหมาะสม' },
  { key: 'user', label: 'ผู้ใช้งานมีพฤติกรรมไม่เหมาะสม' },
  { key: 'bug', label: 'แอปมีปัญหา / ใช้งานไม่ได้' },
  { key: 'other', label: 'อื่น ๆ' },
];
const CATEGORY_KEYS = CATEGORIES.map((c) => c.key);
const labelOf = (key) => (CATEGORIES.find((c) => c.key === key) || CATEGORIES[CATEGORIES.length - 1]).label;

const SELECT = `
  SELECT r.*,
         rp.username AS reporter_username, rp.display_name AS reporter_display_name, rp.email AS reporter_email,
         hb.display_name AS handler_display_name,
         rc.title AS recipe_title,
         cm.body AS comment_body, cm.recipe_id AS comment_recipe_id, cm.parent_id AS comment_parent_id,
         cm.created_at AS comment_created_at, cr.title AS comment_recipe_title,
         ca.id AS comment_author_id, ca.username AS comment_author_username,
         ca.display_name AS comment_author_display_name, ca.avatar_url AS comment_author_avatar_url,
         ru.username AS reported_username, ru.display_name AS reported_display_name
    FROM reports r
    LEFT JOIN users rp ON rp.id = r.reporter_id
    LEFT JOIN users hb ON hb.id = r.handled_by
    LEFT JOIN recipes rc ON rc.id = r.recipe_id
    LEFT JOIN comments cm ON cm.id = r.comment_id
    LEFT JOIN recipes cr ON cr.id = cm.recipe_id
    LEFT JOIN users ca ON ca.id = cm.user_id
    LEFT JOIN users ru ON ru.id = r.reported_user_id`;

/** `forAdmin` adds the reporter's email (admins need it to follow up). */
function toReport(row, { forAdmin = false } = {}) {
  const reporter = row.reporter_id
    ? { id: row.reporter_id, username: row.reporter_username, displayName: row.reporter_display_name }
    : null;
  if (reporter && forAdmin) reporter.email = row.reporter_email;
  return {
    id: row.id,
    category: row.category,
    categoryLabel: labelOf(row.category),
    subject: row.subject,
    detail: row.detail,
    recipe: row.recipe_id ? { id: row.recipe_id, title: row.recipe_title } : null,
    // the reported comment + where it lives, so admins can open it (null once deleted)
    comment: row.comment_id
      ? {
          id: row.comment_id,
          text: row.comment_body,
          recipeId: row.comment_recipe_id,
          recipeTitle: row.comment_recipe_title,
          parentId: row.comment_parent_id,
          createdAt: row.comment_created_at,
          author: row.comment_author_id
            ? {
                id: row.comment_author_id,
                username: row.comment_author_username,
                displayName: row.comment_author_display_name,
                avatarUrl: row.comment_author_avatar_url,
              }
            : null,
        }
      : null,
    reportedUser: row.reported_user_id
      ? { id: row.reported_user_id, username: row.reported_username, displayName: row.reported_display_name }
      : null,
    status: row.status,
    resolved: row.status === 'resolved',
    adminReply: row.admin_reply,
    handledBy: row.handled_by ? { id: row.handled_by, displayName: row.handler_display_name } : null,
    resolvedAt: row.resolved_at,
    reporter,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

const ReportModel = {
  CATEGORIES,
  CATEGORY_KEYS,
  toReport,

  async create({ reporterId, category, subject, detail, recipeId, commentId, reportedUserId }) {
    const [res] = await pool.query(
      `INSERT INTO reports (reporter_id, category, subject, detail, recipe_id, comment_id, reported_user_id)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
      [reporterId, category, subject, detail, recipeId, commentId, reportedUserId]
    );
    return res.insertId;
  },

  async findById(id, opts) {
    const [rows] = await pool.query(`${SELECT} WHERE r.id = ? LIMIT 1`, [id]);
    return rows[0] ? toReport(rows[0], opts) : null;
  },

  async listByReporter(userId, { limit, offset }) {
    const [[{ total }]] = await pool.query(`SELECT COUNT(*) AS total FROM reports WHERE reporter_id = ?`, [userId]);
    const [rows] = await pool.query(
      `${SELECT} WHERE r.reporter_id = ? ORDER BY r.created_at DESC, r.id DESC LIMIT ? OFFSET ?`,
      [userId, limit, offset]
    );
    return { total: Number(total), items: rows.map((r) => toReport(r)) };
  },

  /** Admin list. status: 'open' | 'resolved' | null (all). Open ones first, newest first. */
  async list({ status, category, limit, offset }) {
    const where = [];
    const params = [];
    if (status) { where.push('r.status = ?'); params.push(status); }
    if (category) { where.push('r.category = ?'); params.push(category); }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const [[{ total }]] = await pool.query(`SELECT COUNT(*) AS total FROM reports r ${whereSql}`, params);
    const [rows] = await pool.query(
      `${SELECT} ${whereSql} ORDER BY (r.status = 'open') DESC, r.created_at DESC, r.id DESC LIMIT ? OFFSET ?`,
      [...params, limit, offset]
    );
    return { total: Number(total), items: rows.map((r) => toReport(r, { forAdmin: true })) };
  },

  /** Totals for the admin tabs, overall and per category (แยกประเภท report). */
  async counts() {
    const [rows] = await pool.query(`SELECT category, status, COUNT(*) AS n FROM reports GROUP BY category, status`);
    const blank = () => ({ all: 0, open: 0, resolved: 0 });
    const out = { ...blank(), byCategory: {} };
    CATEGORY_KEYS.forEach((k) => { out.byCategory[k] = blank(); });
    rows.forEach((r) => {
      const n = Number(r.n);
      out[r.status] += n; out.all += n;
      const cat = out.byCategory[r.category] || (out.byCategory[r.category] = blank());
      cat[r.status] += n; cat.all += n;
    });
    return out;
  },

  /** Admin update: reply text and/or status. Resolving records who handled it and when. */
  async update(id, { status, adminReply }, adminId) {
    const sets = ['handled_by = ?'];
    const params = [adminId];
    if (adminReply !== undefined) { sets.push('admin_reply = ?'); params.push(adminReply); }
    if (status === 'resolved') sets.push("status = 'resolved'", 'resolved_at = CURRENT_TIMESTAMP');
    if (status === 'open') sets.push("status = 'open'", 'resolved_at = NULL');
    params.push(id);
    const [res] = await pool.query(`UPDATE reports SET ${sets.join(', ')} WHERE id = ?`, params);
    return res.affectedRows > 0;
  },

  async remove(id) {
    const [res] = await pool.query(`DELETE FROM reports WHERE id = ?`, [id]);
    return res.affectedRows > 0;
  },
};

module.exports = ReportModel;
