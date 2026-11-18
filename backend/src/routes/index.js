const router = require('express').Router();
const a = require('../utils/asyncHandler');
const LookupController = require('../controllers/lookupController');

router.get('/health', (req, res) => res.json({ data: { status: 'ok' } }));
router.get('/lookups', a(LookupController.all));

router.use('/auth', require('./authRoutes'));
router.use('/recipes', require('./recipeRoutes'));
router.use('/favorites', require('./favoriteRoutes'));
router.use('/comments', require('./commentRoutes'));
router.use('/reports', require('./reportRoutes'));
router.use('/notifications', require('./notificationRoutes'));
router.use('/profile', require('./profileRoutes'));
router.use('/admin', require('./adminRoutes'));

module.exports = router;
