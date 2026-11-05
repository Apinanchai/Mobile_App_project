const router = require('express').Router();
const a = require('../utils/asyncHandler');
const RecipeController = require('../controllers/recipeController');
const { requireAuth } = require('../middleware/auth');
const { requireRecipeOwner } = require('../middleware/ownership');
const { imageUpload } = require('../middleware/upload');

router.use(requireAuth);

router.get('/', a(RecipeController.list));
router.post('/', a(RecipeController.create));
router.get('/:id', a(RecipeController.getOne));
router.put('/:id', requireRecipeOwner, a(RecipeController.update));
router.delete('/:id', requireRecipeOwner, a(RecipeController.remove));
router.post('/:id/image', requireRecipeOwner, imageUpload('recipes'), a(RecipeController.uploadImage));
router.delete('/:id/image', requireRecipeOwner, a(RecipeController.removeImage));

module.exports = router;
