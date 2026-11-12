const AppError = require('../utils/AppError');
const UserModel = require('../models/userModel');
const { signToken } = require('../middleware/auth');
const { hashPassword, verifyPassword, getDummyHash } = require('../utils/password');
const { validateRegister, validateLogin, usernameFromEmail } = require('../validators/authValidator');

const AuthController = {
  /**
   * POST /api/auth/register — screen 03
   * `username` is optional: the Flutter form only asks for email, so when it is
   * missing a username is generated from the email (chanan@... -> "chanan").
   */
  async register(req, res) {
    const data = validateRegister(req.body);
    if (!data.username) data.username = await UserModel.uniqueUsername(usernameFromEmail(data.email));

    const taken = await UserModel.findTaken(data);
    if (taken.username || taken.email) {
      const details = {};
      if (taken.username) details.username = 'ชื่อผู้ใช้นี้ถูกใช้แล้ว';
      if (taken.email) details.email = 'อีเมลนี้ถูกใช้แล้ว';
      throw AppError.conflict('ชื่อผู้ใช้หรืออีเมลนี้ถูกใช้แล้ว', 'ACCOUNT_EXISTS', details);
    }

    const passwordHash = await hashPassword(data.password);
    const user = await UserModel.create({
      username: data.username,
      email: data.email,
      displayName: data.displayName,
      passwordHash,
    });

    // a brand-new account starts at token_version 0
    res.status(201).json({ data: { token: signToken(user, 0), user } });
  },

  /** POST /api/auth/login — screens 02, 04 · log in with username OR email */
  async login(req, res) {
    const { identifier, byEmail, password } = validateLogin(req.body);
    const row = byEmail
      ? await UserModel.findAuthByEmail(identifier)
      : await UserModel.findAuthByUsername(identifier);

    // verify against a dummy hash when the user doesn't exist (same timing)
    const ok = await verifyPassword(row ? row.password_hash : await getDummyHash(), password);
    if (!row || !ok) {
      // Same generic message whether the username or the password was wrong
      throw AppError.unauthorized('ชื่อผู้ใช้/อีเมล หรือรหัสผ่านไม่ถูกต้อง กรุณาลองอีกครั้ง', 'INVALID_CREDENTIALS');
    }

    const user = UserModel.toUser(row);
    res.json({ data: { token: signToken(user, row.token_version), user } });
  },

  /**
   * POST /api/auth/logout — screen 19.
   * Bumps the user's token_version, so the token used here (and any other
   * token of this account, e.g. on another phone) is rejected from now on.
   * The app should also delete its stored token.
   */
  async logout(req, res) {
    await UserModel.bumpTokenVersion(req.user.id);
    res.json({ data: { message: 'ออกจากระบบแล้ว' } });
  },

  /** GET /api/auth/me — used on app start to restore the session */
  async me(req, res) {
    res.json({ data: { user: req.user } });
  },
};

module.exports = AuthController;
