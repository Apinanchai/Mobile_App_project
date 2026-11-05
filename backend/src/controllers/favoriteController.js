const AppError = require('../utils/AppError');
const RecipeModel = require('../models/recipeModel');
const FavoriteModel = require('../models/favoriteModel');
const { parseId, parsePaging } = require('../validators/helpers');
const { publicRecipe, paginated } = require('../utils/serialize');
const { parseListQuery } = require('./recipeController');

const FavoriteController = {
  /** GET /api/favorites — screen 16 (supports the same q / equipment filters) */
  async list(req, res) {
    const paging = parsePaging(req.query);
    const filters = parseListQuery(req.query);
    if (!req.query.sort) filters.sort = 'favorited';
    const { items, total } = await RecipeModel.search({
      viewerId: req.user.id, favoritesOf: req.user.id, ...filters, ...paging,
    });
    res.json(paginated(items.map(publicRecipe), total, paging));
  },

  /** PUT /api/favorites/:recipeId — save (idempotent) */
  async add(req, res) {
    const recipeId = parseId(req.params.recipeId);
    if (!(await RecipeModel.findOwnership(recipeId))) throw AppError.notFound('ไม่พบสูตรอาหารนี้');
    await FavoriteModel.add(req.user.id, recipeId);
    res.json({ data: { recipeId, isFavorite: true } });
  },

  /** DELETE /api/favorites/:recipeId — unsave (idempotent) */
  async remove(req, res) {
    const recipeId = parseId(req.params.recipeId);
    await FavoriteModel.remove(req.user.id, recipeId);
    res.json({ data: { recipeId, isFavorite: false } });
  },
};

module.exports = FavoriteController;
