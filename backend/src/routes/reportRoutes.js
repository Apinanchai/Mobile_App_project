const router = require('express').Router();
const a = require('../utils/asyncHandler');
const ReportController = require('../controllers/reportController');
const { requireAuth } = require('../middleware/auth');

router.use(requireAuth);

router.get('/categories', a(ReportController.categories));
router.get('/mine', a(ReportController.mine));
router.post('/', a(ReportController.create));

module.exports = router;
