const AppError = require('../utils/AppError');
const ReportModel = require('../models/reportModel');
const RecipeModel = require('../models/recipeModel');
const CommentModel = require('../models/commentModel');
const UserModel = require('../models/userModel');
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
   * Body: { category, detail, subject?, recipeId?, commentId?, reportedUserId? }
   * The linked ids are optional; if given they must exist.
   */
  async create(req, res) {
    const data = validateReport(req.body);

    const missing = {};
    if (data.recipeId && !(await RecipeModel.findOwnership(data.recipeId))) missing.recipeId = 'ไม่พบสูตรอาหารนี้';
    if (data.commentId && !(await CommentModel.findOwnership(data.commentId))) missing.commentId = 'ไม่พบความคิดเห็นนี้';
    if (data.reportedUserId && !(await UserModel.findById(data.reportedUserId))) missing.reportedUserId = 'ไม่พบผู้ใช้นี้';
    if (Object.keys(missing).length) throw AppError.badRequest('ไม่พบรายการที่ต้องการแจ้ง', missing);

    const id = await ReportModel.create({ ...data, reporterId: req.user.id });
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
    body.counts = counts; // รอดำเนินการ (open) / จัดการแล้ว (resolved)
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
   * Body: { adminReply?, status?: 'resolved' | 'open' } — at least one of them.
   * "ทำเครื่องหมายว่าจัดการแล้ว" = status 'resolved' · "เปิดเรื่องอีกครั้ง" = status 'open'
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
    const changes = {};
    if (b.status !== undefined) changes.status = data.status;
    if (b.adminReply !== undefined) changes.adminReply = data.adminReply;

    if (!(await ReportModel.update(id, changes, req.user.id))) throw AppError.notFound('ไม่พบรายการแจ้งปัญหานี้');
    res.json({ data: await ReportModel.findById(id, { forAdmin: true }) });
  },

  /** DELETE /api/admin/reports/:id → 204 */
  async adminDelete(req, res) {
    if (!(await ReportModel.remove(parseId(req.params.id)))) throw AppError.notFound('ไม่พบรายการแจ้งปัญหานี้');
    res.status(204).end();
  },
};

module.exports = ReportController;
