const AppError = require('../utils/AppError');
const ReportModel = require('../models/reportModel');
const RecipeModel = require('../models/recipeModel');
const CommentModel = require('../models/commentModel');
const UserModel = require('../models/userModel');
const NotificationModel = require('../models/notificationModel');
const { Checker, parseId, parsePaging } = require('../validators/helpers');
const { paginated } = require('../utils/serialize');

/** Optional positive-int id in the body -> number | null, or a field error. */
function optionalId(c, body, field) {
  const v = body[field];
  if (v === undefined || v === null || v === '') return null;
  const n = Number(v);
  if (!Number.isInteger(n) || n <= 0) { c.fail(field, 'รหัสไม่ถูกต้อง'); return null; }
  return n;
}

function validateReport(body) {
  const b = body || {};
  const c = new Checker(b)
    .oneOf('category', ReportModel.CATEGORY_KEYS, { required: true, label: 'หมวดของปัญหา' })
    .string('subject', { max: 120, label: 'หัวข้อ' })
    .string('detail', { required: true, min: 5, max: 1000, label: 'รายละเอียด' });
  const ids = {
    recipeId: optionalId(c, b, 'recipeId'),
    commentId: optionalId(c, b, 'commentId'),
    reportedUserId: optionalId(c, b, 'reportedUserId'),
  };
  return { ...c.done(), ...ids };
}

const ReportController = {
  validateReport,

  /** GET /api/reports/categories — the 5 choices on the report form */
  async categories(req, res) {
    res.json({ data: ReportModel.CATEGORIES });
  },

  /**
   * POST /api/reports — "แจ้งปัญหาถึง Admin"
   * Body: { category, detail, recipeId?, commentId?, reportedUserId? }
   * The linked ids are optional; if given they must exist. `subject` is still
   * accepted from older app versions but ignored — the backend stores its own
   * copy of the reported item (target_snapshot) and its owner (target_owner_id).
   */
  async create(req, res) {
    const data = validateReport(req.body);

    // backend หาเองว่า "รายงานอะไร" และ "ของใคร" จาก id ที่ส่งมา (ไม่เชื่อชื่อ/ข้อความจากแอป)
    // ลำดับ: ความคิดเห็น > สูตร > ผู้ใช้ > ไม่ผูก (ปัญหาของแอป)
    const target = { targetType: 'app', recipeId: null, commentId: null, targetSnapshot: null, targetOwnerId: null };
    const missing = {};
    const own = {};
    if (data.commentId) {
      const comment = await CommentModel.findOwnership(data.commentId);
      if (!comment) missing.commentId = 'ไม่พบความคิดเห็นนี้';
      else if (comment.user_id === req.user.id) own.commentId = 'ไม่สามารถรายงานความคิดเห็นของตัวเองได้';
      else Object.assign(target, {
        targetType: 'comment', commentId: comment.id, recipeId: comment.recipe_id,
        targetSnapshot: comment.body, targetOwnerId: comment.user_id,
      });
    }
    if (data.recipeId && !data.commentId) {
      const recipe = await RecipeModel.findOwnership(data.recipeId);
      if (!recipe) missing.recipeId = 'ไม่พบสูตรอาหารนี้';
      else if (recipe.author_id === req.user.id) own.recipeId = 'ไม่สามารถรายงานสูตรของตัวเองได้';
      else Object.assign(target, {
        targetType: 'recipe', recipeId: recipe.id, targetSnapshot: recipe.title, targetOwnerId: recipe.author_id,
      });
    }
    if (data.reportedUserId) {
      const user = await UserModel.findById(data.reportedUserId);
      if (!user) missing.reportedUserId = 'ไม่พบผู้ใช้นี้';
      else if (data.reportedUserId === req.user.id) own.reportedUserId = 'ไม่สามารถรายงานตัวเองได้';
      else if (target.targetType === 'app') {
        Object.assign(target, { targetType: 'user', targetSnapshot: user.displayName, targetOwnerId: user.id });
      }
    }
    if (Object.keys(missing).length) throw AppError.badRequest('ไม่พบรายการที่ต้องการแจ้ง', missing);
    if (Object.keys(own).length) throw AppError.badRequest('ไม่สามารถรายงานรายการของตัวเองได้', own);

    const id = await ReportModel.create({
      reporterId: req.user.id, // ใครรายงาน
      ...target, // รายงานอะไร + ของใคร
      category: data.category, // เรื่องอะไร
      detail: data.detail,
    });
    res.status(201).json({ data: await ReportModel.findById(id) });
  },

  /** GET /api/reports/mine — my reports with status and admin reply, newest first */
  async mine(req, res) {
    const paging = parsePaging(req.query);
    const { items, total } = await ReportModel.listByReporter(req.user.id, paging);
    res.json(paginated(items, total, paging));
  },

  // ───────────── admin ─────────────

  /** GET /api/admin/reports?status=open|resolved&category= */
  async adminList(req, res) {
    const paging = parsePaging(req.query);
    const status = ['open', 'resolved'].includes(req.query.status) ? req.query.status : null;
    const category = ReportModel.CATEGORY_KEYS.includes(req.query.category) ? req.query.category : null;
    const [result, counts] = await Promise.all([
      ReportModel.list({ status, category, ...paging }),
      ReportModel.counts(),
    ]);
    const body = paginated(result.items, result.total, paging);
    body.counts = counts; // { all, open, resolved, byCategory: { recipe: {all,open,resolved}, ... } }
    res.json(body);
  },

  /** GET /api/admin/reports/:id */
  async adminGet(req, res) {
    const report = await ReportModel.findById(parseId(req.params.id), { forAdmin: true });
    if (!report) throw AppError.notFound('ไม่พบรายการแจ้งปัญหานี้');
    res.json({ data: report });
  },

  /**
   * PATCH /api/admin/reports/:id
   * Body: { adminReply?, status?: 'resolved' } — at least one of them.
   * "ทำเครื่องหมายว่าจัดการแล้ว" = status 'resolved'.
   * A resolved report is final: changing it again → 409 REPORT_RESOLVED
   * (ปุ่ม Complete กดแล้วกดกลับไม่ได้). Resolving notifies the reporter.
   */
  async adminUpdate(req, res) {
    const id = parseId(req.params.id);
    const b = req.body || {};
    const c = new Checker(b)
      .oneOf('status', ['open', 'resolved'], { label: 'สถานะ' })
      .string('adminReply', { max: 500, label: 'ข้อความตอบกลับ' });
    const data = c.done();
    if (b.status === undefined && b.adminReply === undefined) {
      throw AppError.badRequest('กรุณาส่ง status หรือ adminReply', { status: 'ต้องมีอย่างน้อย 1 อย่าง' });
    }

    const current = await ReportModel.findById(id, { forAdmin: true });
    if (!current) throw AppError.notFound('ไม่พบรายการแจ้งปัญหานี้');
    if (current.status === 'resolved') {
      throw AppError.conflict('รายการนี้จัดการเสร็จแล้ว ไม่สามารถแก้ไขหรือเปิดใหม่ได้', 'REPORT_RESOLVED');
    }

    const changes = {};
    if (b.status !== undefined) changes.status = data.status;
    if (b.adminReply !== undefined) changes.adminReply = data.adminReply;
    await ReportModel.update(id, changes, req.user.id);
    const updated = await ReportModel.findById(id, { forAdmin: true });

    if (updated.status === 'resolved' && updated.reporter) {
      const snap = (updated.target && updated.target.snapshot) || updated.subject;
      const about = snap ? (snap.length > 60 ? `${snap.slice(0, 57)}...` : snap) : updated.categoryLabel;
      await NotificationModel.create({
        userId: updated.reporter.id,
        type: 'report_resolved',
        title: `Admin จัดการเรื่องที่คุณแจ้งแล้ว: ${about}`,
        message: updated.adminReply || 'ผู้ดูแลระบบได้ตรวจสอบและจัดการเรื่องนี้แล้ว',
        actorId: req.user.id,
        reportId: id,
        recipeId: updated.recipe ? updated.recipe.id : null,
      });
    }
    res.json({ data: updated });
  },

  /** DELETE /api/admin/reports/:id → 204 */
  async adminDelete(req, res) {
    if (!(await ReportModel.remove(parseId(req.params.id)))) throw AppError.notFound('ไม่พบรายการแจ้งปัญหานี้');
    res.status(204).end();
  },
};

module.exports = ReportController;
