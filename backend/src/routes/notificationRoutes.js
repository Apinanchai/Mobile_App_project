const router = require('express').Router();
const a = require('../utils/asyncHandler');
const NotificationController = require('../controllers/notificationController');
const { requireAuth } = require('../middleware/auth');

router.use(requireAuth);

router.get('/', a(NotificationController.list));
router.get('/unread-count', a(NotificationController.unreadCount));
router.patch('/read-all', a(NotificationController.markAllRead));
router.patch('/:id/read', a(NotificationController.markRead));
router.delete('/:id', a(NotificationController.remove));

module.exports = router;
