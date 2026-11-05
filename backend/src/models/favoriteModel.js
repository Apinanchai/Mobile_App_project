const { pool } = require('../config/db');

const FavoriteModel = {
  /** Idempotent: saving twice is not an error. */
  async add(userId, recipeId) {
    await pool.query(`INSERT IGNORE INTO favorites (user_id, recipe_id) VALUES (?, ?)`, [userId, recipeId]);
  },

  async remove(userId, recipeId) {
    await pool.query(`DELETE FROM favorites WHERE user_id = ? AND recipe_id = ?`, [userId, recipeId]);
  },
};

module.exports = FavoriteModel;
