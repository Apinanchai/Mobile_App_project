const { pool } = require('../config/db');

/** Likes on recipes and on comments. Adding / removing twice is not an error. */
const LikeModel = {
  async likeRecipe(userId, recipeId) {
    await pool.query(`INSERT IGNORE INTO recipe_likes (user_id, recipe_id) VALUES (?, ?)`, [userId, recipeId]);
  },

  async unlikeRecipe(userId, recipeId) {
    await pool.query(`DELETE FROM recipe_likes WHERE user_id = ? AND recipe_id = ?`, [userId, recipeId]);
  },

  async recipeLikeCount(recipeId) {
    const [[row]] = await pool.query(`SELECT COUNT(*) AS n FROM recipe_likes WHERE recipe_id = ?`, [recipeId]);
    return Number(row.n);
  },

  async likeComment(userId, commentId) {
    await pool.query(`INSERT IGNORE INTO comment_likes (user_id, comment_id) VALUES (?, ?)`, [userId, commentId]);
  },

  async unlikeComment(userId, commentId) {
    await pool.query(`DELETE FROM comment_likes WHERE user_id = ? AND comment_id = ?`, [userId, commentId]);
  },

  async commentLikeCount(commentId) {
    const [[row]] = await pool.query(`SELECT COUNT(*) AS n FROM comment_likes WHERE comment_id = ?`, [commentId]);
    return Number(row.n);
  },
};

module.exports = LikeModel;
