const AppError = require('../utils/AppError');
const { withTransaction } = require('../config/db');
const RecipeModel = require('../models/recipeModel');
const LookupModel = require('../models/lookupModel');
const { validateRecipe } = require('../validators/recipeValidator');
const { parseId, parseIdList, parsePaging } = require('../validators/helpers');
const { publicRecipe, paginated } = require('../utils/serialize');
const { removeUploadedFile } = require('../middleware/upload');

const SORT_VALUES = ['latest', 'relevance', 'cost', 'cost_desc', 'time', 'time_desc', 'popular'];

/** Shared query-string parsing for every recipe list endpoint. */
function parseListQuery(query) {
  const q = typeof query.q === 'string' ? query.q.trim().slice(0, 80) : '';
  const num = (v) => (v === undefined || v === '' || !Number.isFinite(Number(v)) ? null : Number(v));
  const sort = SORT_VALUES.includes(query.sort) ? query.sort : (q ? 'relevance' : 'latest');
  return {
    q: q || null,
    equipmentIds: parseIdList(query.equipment),
    categoryId: num(query.category),
    maxCost: num(query.maxCost),
    maxTime: num(query.maxTime),
    easy: query.easy === 'true' || query.easy === '1' ? true : undefined,
    sort,
  };
}

/** Check that categoryId / equipmentIds actually exist (gives a 400, not a 500 FK error). */
async function assertLookupsExist(data) {
  const errors = {};
  if (!(await LookupModel.categoryExists(data.categoryId))) errors.categoryId = 'ไม่พบประเภทอาหารนี้';
  const missing = await LookupModel.missingEquipment(data.equipmentIds);
  if (missing.length) errors.equipmentIds = `ไม่พบอุปกรณ์รหัส ${missing.join(', ')}`;
  if (Object.keys(errors).length) throw AppError.badRequest('กรุณาตรวจสอบข้อมูลที่กรอก', errors);
}

const RecipeController = {
  parseListQuery,

  /** GET /api/recipes — home feed, search, filter sheet (05, 06, 07) */
  async list(req, res) {
    const paging = parsePaging(req.query);
    const filters = parseListQuery(req.query);
    let authorId = null;
    if (req.query.author === 'me') authorId = req.user.id;
    else if (req.query.author) authorId = parseIdList(req.query.author)[0] ?? -1;

    const { items, total } = await RecipeModel.search({
      viewerId: req.user.id, ...filters, authorId, ...paging,
    });
    res.json(paginated(items.map(publicRecipe), total, paging));
  },

  /** GET /api/recipes/:id — detail (08, 09) */
  async getOne(req, res) {
    const recipe = await RecipeModel.findById(parseId(req.params.id), req.user.id);
    if (!recipe) throw AppError.notFound('ไม่พบสูตรอาหารนี้');
    res.json({ data: publicRecipe(recipe) });
  },

  /** POST /api/recipes — create & publish (10 → 11 → 12 → 15) */
  async create(req, res) {
    const data = validateRecipe(req.body);
    await assertLookupsExist(data);
    const id = await withTransaction((conn) => RecipeModel.create(conn, req.user.id, data));
    const recipe = await RecipeModel.findById(id, req.user.id);
    res.status(201).json({ data: publicRecipe(recipe) });
  },

  /** PUT /api/recipes/:id — owner only, full replace (13) */
  async update(req, res) {
    const data = validateRecipe(req.body);
    await assertLookupsExist(data);
    await withTransaction((conn) => RecipeModel.update(conn, req.recipe.id, data));
    const recipe = await RecipeModel.findById(req.recipe.id, req.user.id);
    res.json({ data: publicRecipe(recipe) });
  },

  /** DELETE /api/recipes/:id — owner only (14). Favorites are removed by FK cascade. */
  async remove(req, res) {
    await RecipeModel.remove(req.recipe.id);
    removeUploadedFile(req.recipe.image_url);
    res.status(204).end();
  },

  /** POST /api/recipes/:id/image — owner only, multipart field "image" */
  async uploadImage(req, res) {
    await RecipeModel.setImage(req.recipe.id, req.savedImageUrl);
    removeUploadedFile(req.recipe.image_url);
    res.json({ data: { imageUrl: req.savedImageUrl } });
  },

  /** DELETE /api/recipes/:id/image — owner only */
  async removeImage(req, res) {
    await RecipeModel.setImage(req.recipe.id, null);
    removeUploadedFile(req.recipe.image_url);
    res.status(204).end();
  },
};

module.exports = RecipeController;
