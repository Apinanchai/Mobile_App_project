const { pool } = require('../config/db');

const SORTS = {
  latest: 'r.created_at DESC, r.id DESC',
  cost: 'r.cost_baht ASC, r.created_at DESC',
  cost_desc: 'r.cost_baht DESC, r.created_at DESC',
  time: 'r.cook_time_min ASC, r.created_at DESC',
  time_desc: 'r.cook_time_min DESC, r.created_at DESC',
  popular: 'like_count DESC, r.created_at DESC',
  favorited: 'f.created_at DESC', // only valid with favoritesOf
};

const escapeLike = (s) => s.replace(/[\\%_]/g, '\\$&');

function toSummary(row, equipmentByRecipe, viewerId) {
  return {
    id: row.id,
    title: row.title,
    description: row.description,
    imageUrl: row.image_url,
    cookTimeMin: row.cook_time_min,
    costBaht: Number(row.cost_baht),
    servings: row.servings,
    isEasy: Boolean(row.is_easy),
    category: { id: row.category_id, code: row.category_code, name: row.category_name },
    equipment: equipmentByRecipe.get(row.id) || [],
    author: { id: row.author_id, username: row.author_username, displayName: row.author_display_name, avatarUrl: row.author_avatar_url },
    isOwner: viewerId != null && row.author_id === viewerId,
    isFavorite: Boolean(row.is_favorite),
    likeCount: Number(row.like_count) || 0,
    isLiked: Boolean(row.is_liked),
    commentCount: Number(row.comment_count) || 0,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

async function loadEquipment(recipeIds, conn = pool) {
  const map = new Map();
  if (!recipeIds.length) return map;
  const [rows] = await conn.query(
    `SELECT re.recipe_id, e.id, e.code, e.name
       FROM recipe_equipment re JOIN equipment e ON e.id = re.equipment_id
      WHERE re.recipe_id IN (?) ORDER BY e.id`,
    [recipeIds]
  );
  rows.forEach((r) => {
    if (!map.has(r.recipe_id)) map.set(r.recipe_id, []);
    map.get(r.recipe_id).push({ id: r.id, code: r.code, name: r.name });
  });
  return map;
}

const BASE_SELECT = (viewerId) => `
  SELECT r.*, c.code AS category_code, c.name AS category_name,
         u.username AS author_username, u.display_name AS author_display_name,
         u.avatar_url AS author_avatar_url, u.email AS author_email, u.role AS author_role,
         ${viewerId != null ? 'EXISTS(SELECT 1 FROM favorites fv WHERE fv.user_id = ? AND fv.recipe_id = r.id)' : '0'} AS is_favorite,
         ${viewerId != null ? 'EXISTS(SELECT 1 FROM recipe_likes lk WHERE lk.user_id = ? AND lk.recipe_id = r.id)' : '0'} AS is_liked,
         (SELECT COUNT(*) FROM recipe_likes lc WHERE lc.recipe_id = r.id) AS like_count,
         (SELECT COUNT(*) FROM comments cc WHERE cc.recipe_id = r.id) AS comment_count`;

const RecipeModel = {
  /**
   * Search / filter / paginate (screens 05, 06, 07, 16, 17, 27).
   * Equipment filter = recipe uses ANY of the selected equipment.
   */
  async search({
    viewerId, q, equipmentIds = [], categoryId, maxCost, maxTime, easy,
    authorId, favoritesOf, sort = 'latest', limit = 20, offset = 0,
  }) {
    const joins = [];
    const where = [];
    const params = [];

    if (favoritesOf != null) {
      joins.push('JOIN favorites f ON f.recipe_id = r.id AND f.user_id = ?');
      params.push(favoritesOf);
    }
    if (q) {
      // ค้นได้ทุกสูตร: แยกคำด้วยช่องว่าง ทุกคำต้องเจอในส่วนใดส่วนหนึ่งของสูตร
      // (ชื่อ, คำอธิบาย, วัตถุดิบ, ประเภทอาหาร, อุปกรณ์, ชื่อเจ้าของสูตร)
      const tokens = q.split(/\s+/).filter(Boolean).slice(0, 5);
      tokens.forEach((token) => {
        const like = `%${escapeLike(token)}%`;
        where.push(`(r.title LIKE ? OR r.description LIKE ?
          OR c.name LIKE ? OR u.display_name LIKE ? OR u.username LIKE ?
          OR EXISTS (SELECT 1 FROM recipe_ingredients ri WHERE ri.recipe_id = r.id AND ri.name LIKE ?)
          OR EXISTS (SELECT 1 FROM recipe_equipment rq JOIN equipment eq ON eq.id = rq.equipment_id WHERE rq.recipe_id = r.id AND eq.name LIKE ?))`);
        params.push(like, like, like, like, like, like, like);
      });
    }
    if (equipmentIds.length) {
      where.push('EXISTS (SELECT 1 FROM recipe_equipment re WHERE re.recipe_id = r.id AND re.equipment_id IN (?))');
      params.push(equipmentIds);
    }
    if (categoryId) { where.push('r.category_id = ?'); params.push(categoryId); }
    if (easy === true) where.push('r.is_easy = 1');
    if (maxCost != null) { where.push('r.cost_baht <= ?'); params.push(maxCost); }
    if (maxTime != null) { where.push('r.cook_time_min <= ?'); params.push(maxTime); }
    if (authorId != null) { where.push('r.author_id = ?'); params.push(authorId); }

    const fromSql = `FROM recipes r
      JOIN users u ON u.id = r.author_id
      JOIN categories c ON c.id = r.category_id
      ${joins.join(' ')}
      ${where.length ? `WHERE ${where.join(' AND ')}` : ''}`;

    const [[{ total }]] = await pool.query(`SELECT COUNT(*) AS total ${fromSql}`, params);

    let orderSql;
    const orderParams = [];
    if (sort === 'relevance' && q) {
      // title starts with q > title contains q > ingredient match
      orderSql = `(r.title LIKE ?) DESC, (r.title LIKE ?) DESC, r.created_at DESC`;
      orderParams.push(`${escapeLike(q)}%`, `%${escapeLike(q)}%`);
    } else if (sort === 'favorited' && favoritesOf == null) {
      orderSql = SORTS.latest;
    } else {
      orderSql = SORTS[sort] || SORTS.latest;
    }

    const selectParams = viewerId != null ? [viewerId, viewerId] : [];
    const [rows] = await pool.query(
      `${BASE_SELECT(viewerId)} ${fromSql} ORDER BY ${orderSql} LIMIT ? OFFSET ?`,
      [...selectParams, ...params, ...orderParams, limit, offset]
    );
    const eq = await loadEquipment(rows.map((r) => r.id));
    return {
      total: Number(total),
      items: rows.map((r) => ({
        ...toSummary(r, eq, viewerId),
        // extra owner info only surfaces in admin responses (controller decides)
        _authorEmail: r.author_email,
        _authorRole: r.author_role,
      })),
    };
  },

  /** Full detail (screens 08, 09, 23, 28). */
  async findById(id, viewerId) {
    const selectParams = viewerId != null ? [viewerId, viewerId] : [];
    const [rows] = await pool.query(
      `${BASE_SELECT(viewerId)}
         FROM recipes r
         JOIN users u ON u.id = r.author_id
         JOIN categories c ON c.id = r.category_id
        WHERE r.id = ? LIMIT 1`,
      [...selectParams, id]
    );
    const row = rows[0];
    if (!row) return null;

    const [eq, [ingredients], [steps]] = await Promise.all([
      loadEquipment([id]),
      pool.query(`SELECT name, amount FROM recipe_ingredients WHERE recipe_id = ? ORDER BY sort_order, id`, [id]),
      pool.query(`SELECT step_no, title, instruction FROM recipe_steps WHERE recipe_id = ? ORDER BY step_no`, [id]),
    ]);

    return {
      ...toSummary(row, eq, viewerId),
      otherEquipment: row.other_equipment,
      tip: row.tip,
      ingredients: ingredients.map((i) => ({ name: i.name, amount: i.amount })),
      steps: steps.map((s) => ({ stepNo: s.step_no, title: s.title, instruction: s.instruction })),
      _authorEmail: row.author_email,
      _authorRole: row.author_role,
    };
  },

  /** Minimal row for permission checks. */
  async findOwnership(id, conn = pool) {
    const [rows] = await conn.query(
      `SELECT id, author_id, title, image_url FROM recipes WHERE id = ? LIMIT 1`,
      [id]
    );
    return rows[0] || null;
  },

  async create(conn, authorId, data) {
    const [res] = await conn.query(
      `INSERT INTO recipes
         (author_id, category_id, title, description, other_equipment, cook_time_min, cost_baht, servings, tip, is_easy)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [authorId, data.categoryId, data.title, data.description, data.otherEquipment,
        data.cookTimeMin, data.costBaht, data.servings, data.tip, data.isEasy ? 1 : 0]
    );
    await this._writeChildren(conn, res.insertId, data);
    return res.insertId;
  },

  /** Full replace (PUT) — screen 13 sends the whole form. */
  async update(conn, id, data) {
    await conn.query(
      `UPDATE recipes SET category_id = ?, title = ?, description = ?, other_equipment = ?,
              cook_time_min = ?, cost_baht = ?, servings = ?, tip = ?, is_easy = ?
        WHERE id = ?`,
      [data.categoryId, data.title, data.description, data.otherEquipment,
        data.cookTimeMin, data.costBaht, data.servings, data.tip, data.isEasy ? 1 : 0, id]
    );
    await conn.query(`DELETE FROM recipe_equipment   WHERE recipe_id = ?`, [id]);
    await conn.query(`DELETE FROM recipe_ingredients WHERE recipe_id = ?`, [id]);
    await conn.query(`DELETE FROM recipe_steps       WHERE recipe_id = ?`, [id]);
    await this._writeChildren(conn, id, data);
  },

  async _writeChildren(conn, recipeId, data) {
    await conn.query(
      `INSERT INTO recipe_equipment (recipe_id, equipment_id) VALUES ?`,
      [data.equipmentIds.map((e) => [recipeId, e])]
    );
    await conn.query(
      `INSERT INTO recipe_ingredients (recipe_id, name, amount, sort_order) VALUES ?`,
      [data.ingredients.map((i, idx) => [recipeId, i.name, i.amount, idx + 1])]
    );
    await conn.query(
      `INSERT INTO recipe_steps (recipe_id, step_no, title, instruction) VALUES ?`,
      [data.steps.map((s, idx) => [recipeId, idx + 1, s.title, s.instruction])]
    );
  },

  /** Child rows + favorites go via ON DELETE CASCADE. */
  async remove(id, conn = pool) {
    const [res] = await conn.query(`DELETE FROM recipes WHERE id = ?`, [id]);
    return res.affectedRows > 0;
  },

  async setImage(id, imageUrl) {
    await pool.query(`UPDATE recipes SET image_url = ? WHERE id = ?`, [imageUrl, id]);
  },

  async count() {
    const [[{ n }]] = await pool.query(`SELECT COUNT(*) AS n FROM recipes`);
    return Number(n);
  },
};

module.exports = RecipeModel;
