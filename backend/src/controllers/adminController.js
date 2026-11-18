const AppError = require('../utils/AppError');
const { withTransaction } = require('../config/db');
const UserModel = require('../models/userModel');
const RecipeModel = require('../models/recipeModel');
const DeletionLogModel = require('../models/deletionLogModel');
const NotificationModel = require('../models/notificationModel');
const ReportModel = require('../models/reportModel');
const { Checker, parseId, parseIdList, parsePaging } = require('../validators/helpers');
const { adminRecipe, paginated } = require('../utils/serialize');
const { parseListQuery } = require('./recipeController');
const { removeUploadedFile } = require('../middleware/upload');

const AdminController = {
  /** GET /api/admin/overview — screen 26 */
  async overview(req, res) {
    const [totalRecipes, users, latest, reports] = await Promise.all([
      RecipeModel.count(),
      UserModel.countByRole(),
      RecipeModel.search({ viewerId: req.user.id, sort: 'latest', limit: 5, offset: 0 }),
      ReportModel.counts(),
    ]);
    res.json({
      data: {
        totalRecipes,
        users,
        reports, // { all, open, resolved } — "รอดำเนินการ X เรื่อง · ทั้งหมด Y"
        latestRecipes: latest.items.map(adminRecipe),
      },
    });
  },

  /** GET /api/admin/recipes — screen 27 (?q=&author=<userId>&sort=) */
  async listRecipes(req, res) {
    const paging = parsePaging(req.query);
    const filters = parseListQuery(req.query);
    const authorId = req.query.author ? parseIdList(req.query.author)[0] ?? -1 : null;
    const [result, totalAll] = await Promise.all([
      RecipeModel.search({ viewerId: req.user.id, ...filters, authorId, ...paging }),
      RecipeModel.count(),
    ]);
    const body = paginated(result.items.map(adminRecipe), result.total, paging);
    body.pagination.totalAll = totalAll; // "พบ 4 สูตร จากทั้งหมด 24 สูตร"
    res.json(body);
  },

  /** GET /api/admin/recipes/:id — screen 28 */
  async getRecipe(req, res) {
    const recipe = await RecipeModel.findById(parseId(req.params.id), req.user.id);
    if (!recipe) throw AppError.notFound('ไม่พบสูตรอาหารนี้');
    res.json({ data: adminRecipe(recipe) });
  },

  /**
   * DELETE /api/admin/recipes/:id — screen 28 confirm.
   * Body: { reason?: 'duplicate'|'not_food'|'inappropriate'|'other', note?: string }
   * `note` = เหตุผลที่ admin พิมพ์เอง (ช่องกรอกเหตุผล) — ส่งไปให้เจ้าของสูตรเห็นในการแจ้งเตือน
   * ต้องมีอย่างน้อย 1 อย่าง · ถ้าไม่ส่ง reason จะถือเป็น 'other' และต้องมี note
   * Deletes the recipe, writes an audit log and notifies the owner in one transaction.
   */
  async deleteRecipe(req, res) {
    const id = parseId(req.params.id);
    const body = req.body || {};
    const checked = new Checker(body)
      .oneOf('reason', DeletionLogModel.REASONS, { label: 'เหตุผลการลบ' })
      .string('note', { max: 255, label: 'เหตุผลที่ลบ' })
      .done();
    const note = typeof checked.note === 'string' && checked.note.trim() ? checked.note.trim() : null;
    const hasReason = body.reason !== undefined && body.reason !== null && body.reason !== '';
    if (!hasReason && !note) {
      throw AppError.badRequest('กรุณาระบุเหตุผลการลบ', { note: 'กรุณากรอกเหตุผลที่ลบสูตรนี้' });
    }
    const reason = hasReason ? checked.reason : 'other';

    const result = await withTransaction(async (conn) => {
      const recipe = await RecipeModel.findOwnership(id, conn);
      if (!recipe) throw AppError.notFound('ไม่พบสูตรอาหารนี้');
      const logId = await DeletionLogModel.create(conn, {
        recipeId: recipe.id,
        recipeTitle: recipe.title,
        ownerId: recipe.author_id,
        adminId: req.user.id,
        reason,
        note,
      });
      await NotificationModel.create({
        userId: recipe.author_id,
        type: 'recipe_deleted',
        title: `สูตร "${recipe.title}" ถูกลบโดยผู้ดูแลระบบ`,
        message: DeletionLogModel.reasonText(reason, note),
        actorId: req.user.id,
        recipeId: recipe.id,
      }, conn);
      await RecipeModel.remove(recipe.id, conn);
      return { logId, imageUrl: recipe.image_url, title: recipe.title };
    });

    removeUploadedFile(result.imageUrl);
    res.json({ data: { deletedRecipeId: id, recipeTitle: result.title, logId: result.logId, reason, note } });
  },

  /** GET /api/admin/deletion-logs */
  async deletionLogs(req, res) {
    const paging = parsePaging(req.query);
    const { items, total } = await DeletionLogModel.list(paging);
    res.json(paginated(items, total, paging));
  },

  /** GET /api/admin/users — screen 29 (?q=&role=user|admin) */
  async listUsers(req, res) {
    const paging = parsePaging(req.query);
    const q = typeof req.query.q === 'string' ? req.query.q.trim().slice(0, 100) : '';
    const role = ['user', 'admin'].includes(req.query.role) ? req.query.role : null;
    const [result, counts] = await Promise.all([
      UserModel.list({ q, role, ...paging }),
      UserModel.countByRole(),
    ]);
    const items = result.items.map((u) => ({ ...u, isCurrentUser: u.id === req.user.id }));
    const body = paginated(items, result.total, paging);
    body.counts = counts; // ทั้งหมด 6 / User 4 / Admin 2
    res.json(body);
  },

  /**
   * PATCH /api/admin/users/:id/role — body { role: 'user'|'admin' }
   * Rules: can't change your own role; can't remove the last admin.
   */
  async changeRole(req, res) {
    const userId = parseId(req.params.id);
    const { role } = new Checker(req.body)
      .oneOf('role', ['user', 'admin'], { required: true, label: 'บทบาท' })
      .done();

    if (userId === req.user.id) {
      throw AppError.forbidden('ไม่สามารถเปลี่ยนบทบาทของบัญชีตัวเองได้');
    }

    const result = await withTransaction((conn) => UserModel.changeRole(conn, userId, role));
    if (result.error === 'NOT_FOUND') throw AppError.notFound('ไม่พบผู้ใช้นี้');
    if (result.error === 'LAST_ADMIN') {
      throw AppError.conflict('ต้องมีผู้ดูแลระบบอย่างน้อย 1 คน', 'LAST_ADMIN');
    }

    const user = await UserModel.findById(userId);
    res.json({ data: { user } });
  },
};

module.exports = AdminController;
