const { pool } = require('../config/db');

const SELECT = (viewerId) => `
  SELECT c.id, c.recipe_id, c.parent_id, c.body, c.is_edited, c.created_at, c.updated_at,
         c.user_id, u.username, u.display_name, u.avatar_url,
         c.reply_to_user_id, ru.display_name AS reply_to_display_name,
         (SELECT COUNT(*) FROM comment_likes cl WHERE cl.comment_id = c.id) AS like_count,
         ${viewerId != null ? 'EXISTS(SELECT 1 FROM comment_likes ml WHERE ml.comment_id = c.id AND ml.user_id = ?)' : '0'} AS is_liked
    FROM comments c
    JOIN users u ON u.id = c.user_id
    LEFT JOIN users ru ON ru.id = c.reply_to_user_id`;

function toComment(row, viewerId) {
  return {
    id: row.id,
    recipeId: row.recipe_id,
    parentId: row.parent_id,
    text: row.body,
    author: { id: row.user_id, username: row.username, displayName: row.display_name, avatarUrl: row.avatar_url },
    replyTo: row.reply_to_user_id ? { id: row.reply_to_user_id, displayName: row.reply_to_display_name } : null,
    likeCount: Number(row.like_count) || 0,
    isLiked: Boolean(row.is_liked),
    isMine: viewerId != null && row.user_id === viewerId,
    isEdited: Boolean(row.is_edited),
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

/** Flat rows -> tree. Oldest first at every level (new comments go to the bottom). */
function buildTree(comments) {
  const byId = new Map(comments.map((c) => [c.id, { ...c, replies: [] }]));
  const roots = [];
  for (const c of byId.values()) {
    const parent = c.parentId != null ? byId.get(c.parentId) : null;
    if (parent) parent.replies.push(c);
    else roots.push(c);
  }
  return roots;
}

const CommentModel = {
  toComment,
  buildTree,

  /** Whole thread of a recipe as a tree, plus the total number of comments. */
  async listForRecipe(recipeId, viewerId) {
    const params = viewerId != null ? [viewerId, recipeId] : [recipeId];
    const [rows] = await pool.query(
      `${SELECT(viewerId)} WHERE c.recipe_id = ? ORDER BY c.created_at ASC, c.id ASC`,
      params
    );
    const flat = rows.map((r) => toComment(r, viewerId));
    return { total: flat.length, items: buildTree(flat) };
  },

  async findById(id, viewerId) {
    const params = viewerId != null ? [viewerId, id] : [id];
    const [rows] = await pool.query(`${SELECT(viewerId)} WHERE c.id = ? LIMIT 1`, params);
    return rows[0] ? toComment(rows[0], viewerId) : null;
  },

  /** Minimal row for permission checks. */
  async findOwnership(id) {
    const [rows] = await pool.query(`SELECT id, recipe_id, user_id, body FROM comments WHERE id = ? LIMIT 1`, [id]);
    return rows[0] || null;
  },

  async create({ recipeId, userId, parentId = null, replyToUserId = null, text }) {
    const [res] = await pool.query(
      `INSERT INTO comments (recipe_id, user_id, parent_id, reply_to_user_id, body) VALUES (?, ?, ?, ?, ?)`,
      [recipeId, userId, parentId, replyToUserId, text]
    );
    return res.insertId;
  },

  async updateText(id, text) {
    await pool.query(`UPDATE comments SET body = ?, is_edited = 1 WHERE id = ?`, [text, id]);
  },

  /** Replies are removed too (ON DELETE CASCADE on parent_id). Returns how many rows went. */
  async remove(id) {
    const [[{ n }]] = await pool.query(
      `WITH RECURSIVE thread AS (
         SELECT id FROM comments WHERE id = ?
         UNION ALL
         SELECT c.id FROM comments c JOIN thread t ON c.parent_id = t.id
       ) SELECT COUNT(*) AS n FROM thread`,
      [id]
    );
    await pool.query(`DELETE FROM comments WHERE id = ?`, [id]);
    return Number(n);
  },
};

module.exports = CommentModel;
