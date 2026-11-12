const router = require('express').Router();
const a = require('../utils/asyncHandler');
const AdminController = require('../controllers/adminController');
const ReportController = require('../controllers/reportController');
const { requireAuth, requireRole } = require('../middleware/auth');

// Every admin route is checked on the server — hiding buttons in the app is not enough.
router.use(requireAuth, requireRole('admin'));

router.get('/overview', a(AdminController.overview));
router.get('/recipes', a(AdminController.listRecipes));
router.get('/recipes/:id', a(AdminController.getRecipe));
router.delete('/recipes/:id', a(AdminController.deleteRecipe));
router.get('/deletion-logs', a(AdminController.deletionLogs));
router.get('/users', a(AdminController.listUsers));
router.patch('/users/:id/role', a(AdminController.changeRole));

// problem reports ("เรื่องที่ผู้ใช้แจ้ง")
router.get('/reports', a(ReportController.adminList));
router.get('/reports/:id', a(ReportController.adminGet));
router.patch('/reports/:id', a(ReportController.adminUpdate));
router.delete('/reports/:id', a(ReportController.adminDelete));

module.exports = router;
