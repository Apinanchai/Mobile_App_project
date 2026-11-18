const AppError = require('../utils/AppError');
const NotificationModel = require('../models/notificationModel');
const { parseId, parsePaging } = require('../validators/helpers');
const { paginated } = require('../utils/serialize');

const NotificationController = {
  /**
   * GET /api/notifications?unread=true&page=&limit=
   * Newest first. `unreadCount` is included so the bell badge can update
   * from the same call.
   */
  async list(req, res) {
    const paging = parsePaging(req.query);
    const unreadOnly = ['1', 'true'].includes(String(req.query.unread));
    const [result, unreadCount] = await Promise.all([
      NotificationModel.listForUser(req.user.id, { unreadOnly, ...paging }),
      NotificationModel.unreadCount(req.user.id),
    ]);
    const body = paginated(result.items, result.total, paging);
    body.unreadCount = unreadCount;
    res.json(body);
  },

  /** GET /api/notifications/unread-count — number on the bell badge */
  async unreadCount(req, res) {
    res.json({ data: { count: await NotificationModel.unreadCount(req.user.id) } });
  },

  /** PATCH /api/notifications/:id/read — open one notification */
  async markRead(req, res) {
    const id = parseId(req.params.id);
    if (!(await NotificationModel.markRead(id, req.user.id))) throw AppError.notFound('ไม่พบการแจ้งเตือนนี้');
    res.json({ data: await NotificationModel.findForUser(id, req.user.id) });
  },

  /** PATCH /api/notifications/read-all — "อ่านทั้งหมด" */
  async markAllRead(req, res) {
    const updated = await NotificationModel.markAllRead(req.user.id);
    res.json({ data: { updated, unreadCount: 0 } });
  },

  /** DELETE /api/notifications/:id → 204 */
  async remove(req, res) {
    if (!(await NotificationModel.remove(parseId(req.params.id), req.user.id))) {
      throw AppError.notFound('ไม่พบการแจ้งเตือนนี้');
    }
    res.status(204).end();
  },
};

module.exports = NotificationController;
