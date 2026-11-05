const router = require('express').Router();
const rateLimit = require('express-rate-limit');
const a = require('../utils/asyncHandler');
const AuthController = require('../controllers/authController');
const { requireAuth } = require('../middleware/auth');

// Slow down password guessing: 20 attempts / 15 min per IP (off during tests)
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 20,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  skip: () => process.env.NODE_ENV === 'test',
  message: { error: { code: 'TOO_MANY_REQUESTS', message: 'ลองหลายครั้งเกินไป กรุณารอสักครู่แล้วลองใหม่' } },
});

router.post('/register', authLimiter, a(AuthController.register));
router.post('/login', authLimiter, a(AuthController.login));
router.post('/logout', requireAuth, a(AuthController.logout));
router.get('/me', requireAuth, a(AuthController.me));

module.exports = router;
