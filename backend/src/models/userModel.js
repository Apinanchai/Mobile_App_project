const { pool } = require('../config/db');

const PUBLIC_COLS = `u.id, u.username, u.email, u.display_name, u.bio, u.avatar_url, u.role, u.created_at`;

function toUser(row) {
  if (!row) return null;
  return {
    id: row.id,
    username: row.username,
    email: row.email,
    displayName: row.display_name,
    bio: row.bio,
    avatarUrl: row.avatar_url,
    role: row.role,
    createdAt: row.created_at,
  };
}

const UserModel = {
  toUser,

  /** Includes password_hash + token_version — only for login. */
  async findAuthByUsername(username) {
    const [rows] = await pool.query(
      `SELECT ${PUBLIC_COLS}, u.password_hash, u.token_version FROM users u WHERE u.username = ? LIMIT 1`,
      [username]
    );
    return rows[0] || null;
  },

  /** Login lookup by email instead of username. */
  async findAuthByEmail(email) {
    const [rows] = await pool.query(
      `SELECT ${PUBLIC_COLS}, u.password_hash, u.token_version FROM users u WHERE u.email = ? LIMIT 1`,
      [email]
    );
    return rows[0] || null;
  },

  /** First free username: base, base2, base3, ... */
  async uniqueUsername(base) {
    const [rows] = await pool.query(`SELECT username FROM users WHERE username = ? OR username LIKE ?`,
      [base, `${base.replace(/[\\%_]/g, '\\$&')}%`]);
    const taken = new Set(rows.map((r) => r.username));
    if (!taken.has(base)) return base;
    for (let i = 2; ; i += 1) {
      if (!taken.has(`${base}${i}`)) return `${base}${i}`;
    }
  },

  /** Includes password_hash + token_version — for requireAuth and change-password. */
  async findAuthById(id) {
    const [rows] = await pool.query(
      `SELECT ${PUBLIC_COLS}, u.password_hash, u.token_version FROM users u WHERE u.id = ? LIMIT 1`,
      [id]
    );
    return rows[0] || null;
  },

  /** Invalidate every token issued so far (logout). Returns the new version. */
  async bumpTokenVersion(id) {
    await pool.query(`UPDATE users SET token_version = token_version + 1 WHERE id = ?`, [id]);
    const [[row]] = await pool.query(`SELECT token_version FROM users WHERE id = ?`, [id]);
    return row ? row.token_version : null;
  },

  /** New password hash + invalidate old tokens. Returns the new token version. */
  async updatePassword(id, passwordHash) {
    await pool.query(
      `UPDATE users SET password_hash = ?, token_version = token_version + 1 WHERE id = ?`,
      [passwordHash, id]
    );
    const [[row]] = await pool.query(`SELECT token_version FROM users WHERE id = ?`, [id]);
    return row ? row.token_version : null;
  },

  async findById(id) {
    const [rows] = await pool.query(`SELECT ${PUBLIC_COLS} FROM users u WHERE u.id = ? LIMIT 1`, [id]);
    return toUser(rows[0]);
  },

  /** Returns which of username/email are already taken. */
  async findTaken({ username, email }) {
    const [rows] = await pool.query(
      `SELECT username, email FROM users WHERE username = ? OR email = ?`,
      [username, email]
    );
    return {
      username: rows.some((r) => r.username === username),
      email: rows.some((r) => r.email === email),
    };
  },

  /** role is never accepted from the client: always 'user'. */
  async create({ username, email, passwordHash, displayName }) {
    const [res] = await pool.query(
      `INSERT INTO users (username, email, password_hash, display_name, role) VALUES (?, ?, ?, ?, 'user')`,
      [username, email, passwordHash, displayName]
    );
    return this.findById(res.insertId);
  },

  async updateProfile(id, { displayName, bio }) {
    const sets = [];
    const params = [];
    if (displayName !== undefined) { sets.push('display_name = ?'); params.push(displayName); }
    if (bio !== undefined) { sets.push('bio = ?'); params.push(bio); }
    if (sets.length) {
      params.push(id);
      await pool.query(`UPDATE users SET ${sets.join(', ')} WHERE id = ?`, params);
    }
    return this.findById(id);
  },

  async setAvatar(id, avatarUrl) {
    await pool.query(`UPDATE users SET avatar_url = ? WHERE id = ?`, [avatarUrl, id]);
    return this.findById(id);
  },

  async getStats(id) {
    const [[row]] = await pool.query(
      `SELECT
         (SELECT COUNT(*) FROM recipes   WHERE author_id = ?) AS recipe_count,
         (SELECT COUNT(*) FROM favorites WHERE user_id  = ?) AS favorite_count`,
      [id, id]
    );
    return { recipeCount: Number(row.recipe_count), favoriteCount: Number(row.favorite_count) };
  },

  // ---------------- admin ----------------

  async countByRole() {
    const [rows] = await pool.query(`SELECT role, COUNT(*) AS n FROM users GROUP BY role`);
    const out = { all: 0, user: 0, admin: 0 };
    rows.forEach((r) => { out[r.role] = Number(r.n); out.all += Number(r.n); });
    return out;
  },

  async list({ q, role, limit, offset }) {
    const where = [];
    const params = [];
    if (q) {
      const like = `%${q.replace(/[\\%_]/g, '\\$&')}%`;
      where.push('(u.username LIKE ? OR u.email LIKE ? OR u.display_name LIKE ?)');
      params.push(like, like, like);
    }
    if (role) { where.push('u.role = ?'); params.push(role); }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';

    const [[{ total }]] = await pool.query(`SELECT COUNT(*) AS total FROM users u ${whereSql}`, params);
    const [rows] = await pool.query(
      `SELECT ${PUBLIC_COLS}, (SELECT COUNT(*) FROM recipes r WHERE r.author_id = u.id) AS recipe_count
         FROM users u ${whereSql}
        ORDER BY (u.role = 'admin') DESC, u.created_at ASC, u.id ASC
        LIMIT ? OFFSET ?`,
      [...params, limit, offset]
    );
    return {
      total: Number(total),
      items: rows.map((r) => ({ ...toUser(r), recipeCount: Number(r.recipe_count) })),
    };
  },

  /**
   * Change a role inside a transaction. Locks admin rows so two admins
   * can't demote each other at the same moment and leave zero admins.
   * Returns { user } or { error: 'NOT_FOUND' | 'LAST_ADMIN' }.
   */
  async changeRole(conn, userId, newRole) {
    const [admins] = await conn.query(`SELECT id FROM users WHERE role = 'admin' FOR UPDATE`);
    const [[target]] = await conn.query(`SELECT id, role FROM users WHERE id = ? FOR UPDATE`, [userId]);
    if (!target) return { error: 'NOT_FOUND' };
    if (target.role === newRole) return { unchanged: true };
    if (target.role === 'admin' && newRole !== 'admin' && admins.length <= 1) return { error: 'LAST_ADMIN' };
    await conn.query(`UPDATE users SET role = ? WHERE id = ?`, [newRole, userId]);
    return { changed: true };
  },
};

module.exports = UserModel;
