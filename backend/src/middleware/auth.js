const jwt = require('jsonwebtoken');
const env = require('../config/env');
const AppError = require('../utils/AppError');
const asyncHandler = require('../utils/asyncHandler');
const UserModel = require('../models/userModel');

/**
 * `ver` = the user's token_version at login time. Logout / password change bump
 * the number in the DB, so every token carrying the old number stops working.
 */
function signToken(user, tokenVersion = 0) {
  return jwt.sign({ sub: String(user.id), role: user.role, ver: tokenVersion }, env.jwt.secret, {
    algorithm: 'HS256',
    expiresIn: env.jwt.expiresIn,
  });
}

/**
 * Verifies the Bearer token, then re-loads the user from the DB so that
 * role changes / deleted accounts / logouts take effect immediately
 * (we never trust the role inside an old token on its own).
 */
const requireAuth = asyncHandler(async (req, res, next) => {
  const header = req.headers.authorization || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) throw AppError.unauthorized();

  let payload;
  try {
    payload = jwt.verify(token, env.jwt.secret, { algorithms: ['HS256'] });
  } catch (err) {
    if (err.name === 'TokenExpiredError') {
      throw AppError.unauthorized('เซสชันหมดอายุ กรุณาเข้าสู่ระบบอีกครั้ง', 'TOKEN_EXPIRED');
    }
    throw AppError.unauthorized('โทเค็นไม่ถูกต้อง กรุณาเข้าสู่ระบบอีกครั้ง', 'INVALID_TOKEN');
  }

  const row = await UserModel.findAuthById(Number(payload.sub));
  if (!row) throw AppError.unauthorized('ไม่พบบัญชีผู้ใช้ กรุณาเข้าสู่ระบบอีกครั้ง', 'INVALID_TOKEN');
  if (payload.ver !== row.token_version) {
    throw AppError.unauthorized('ออกจากระบบแล้ว กรุณาเข้าสู่ระบบอีกครั้ง', 'TOKEN_REVOKED');
  }

  req.user = UserModel.toUser(row);
  next();
});

/** Usage: router.use(requireAuth, requireRole('admin')) */
const requireRole = (...roles) => (req, res, next) => {
  if (!req.user) return next(AppError.unauthorized());
  if (!roles.includes(req.user.role)) return next(AppError.forbidden('เฉพาะผู้ดูแลระบบเท่านั้น'));
  next();
};

module.exports = { signToken, requireAuth, requireRole };
