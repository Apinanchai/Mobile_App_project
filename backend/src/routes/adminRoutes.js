const router = require('express').Router();
const a = require('../utils/asyncHandler');
const AdminController = require('../controllers/adminController');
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

module.exports = router;
