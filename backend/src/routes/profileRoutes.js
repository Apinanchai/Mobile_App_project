const router = require('express').Router();
const a = require('../utils/asyncHandler');
const ProfileController = require('../controllers/profileController');
const { requireAuth } = require('../middleware/auth');
const { imageUpload } = require('../middleware/upload');

router.use(requireAuth);

router.get('/', a(ProfileController.get));
router.patch('/', a(ProfileController.update));
router.patch('/password', a(ProfileController.changePassword));
router.post('/avatar', imageUpload('avatars'), a(ProfileController.uploadAvatar));
router.delete('/avatar', a(ProfileController.removeAvatar));
router.get('/recipes', a(ProfileController.myRecipes));

module.exports = router;
