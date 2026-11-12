const router = require('express').Router();
const a = require('../utils/asyncHandler');
const SocialController = require('../controllers/socialController');
const { requireAuth } = require('../middleware/auth');

router.use(requireAuth);

router.patch('/:id', a(SocialController.editComment));
router.delete('/:id', a(SocialController.deleteComment));
router.put('/:id/like', a(SocialController.likeComment));
router.delete('/:id/like', a(SocialController.unlikeComment));

module.exports = router;
