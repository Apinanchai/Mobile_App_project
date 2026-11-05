const router = require('express').Router();
const a = require('../utils/asyncHandler');
const FavoriteController = require('../controllers/favoriteController');
const { requireAuth } = require('../middleware/auth');

router.use(requireAuth);

router.get('/', a(FavoriteController.list));
router.put('/:recipeId', a(FavoriteController.add));
router.delete('/:recipeId', a(FavoriteController.remove));

module.exports = router;
