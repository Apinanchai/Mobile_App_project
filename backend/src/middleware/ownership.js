const AppError = require('../utils/AppError');
const asyncHandler = require('../utils/asyncHandler');
const RecipeModel = require('../models/recipeModel');
const { parseId } = require('../validators/helpers');

/**
 * Only the recipe's author may continue (edit / delete own / upload image).
 * Admins delete other people's recipes through /api/admin/recipes/:id instead,
 * which requires a reason and writes an audit log.
 * Loads the recipe into req.recipe.
 */
const requireRecipeOwner = asyncHandler(async (req, res, next) => {
  const id = parseId(req.params.id);
  const recipe = await RecipeModel.findOwnership(id);
  if (!recipe) throw AppError.notFound('ไม่พบสูตรอาหารนี้');
  if (recipe.author_id !== req.user.id) {
    throw AppError.forbidden('เฉพาะเจ้าของสูตรเท่านั้นที่แก้ไขหรือลบได้');
  }
  req.recipe = recipe;
  next();
});

module.exports = { requireRecipeOwner };
