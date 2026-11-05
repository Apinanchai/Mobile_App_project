const argon2 = require('argon2');
const AppError = require('../utils/AppError');
const UserModel = require('../models/userModel');
const { signToken } = require('../middleware/auth');
const { validateRegister, validateLogin } = require('../validators/authValidator');

// OWASP-recommended argon2id baseline
const ARGON_OPTS = { type: argon2.argon2id, memoryCost: 19456, timeCost: 2, parallelism: 1 };

// Used when the username doesn't exist, so a failed login takes about the
// same time either way (prevents guessing which usernames exist).
let dummyHashPromise;
const getDummyHash = () => (dummyHashPromise ||= argon2.hash('dummy-password-0', ARGON_OPTS));

const AuthController = {
  /** POST /api/auth/register — screen 03 */
  async register(req, res) {
    const data = validateRegister(req.body);

    const taken = await UserModel.findTaken(data);
    if (taken.username || taken.email) {
      const details = {};
      if (taken.username) details.username = 'ชื่อผู้ใช้นี้ถูกใช้แล้ว';
      if (taken.email) details.email = 'อีเมลนี้ถูกใช้แล้ว';
      throw AppError.conflict('ชื่อผู้ใช้หรืออีเมลนี้ถูกใช้แล้ว', 'ACCOUNT_EXISTS', details);
    }

    const passwordHash = await argon2.hash(data.password, ARGON_OPTS);
    const user = await UserModel.create({
      username: data.username,
      email: data.email,
      displayName: data.displayName,
      passwordHash,
    });

    res.status(201).json({ data: { token: signToken(user), user } });
  },

  /** POST /api/auth/login — screens 02, 04 */
  async login(req, res) {
    const { username, password } = validateLogin(req.body);
    const row = await UserModel.findAuthByUsername(username);

    const hash = row ? row.password_hash : await getDummyHash();
    let ok = false;
    try {
      ok = await argon2.verify(hash, password);
    } catch {
      ok = false;
    }
    if (!row || !ok) {
      // Same generic message whether the username or the password was wrong
      throw AppError.unauthorized('ชื่อผู้ใช้หรือรหัสผ่านไม่ถูกต้อง กรุณาลองอีกครั้ง', 'INVALID_CREDENTIALS');
    }

    const user = UserModel.toUser(row);
    res.json({ data: { token: signToken(user), user } });
  },

  /**
   * POST /api/auth/logout — JWT is stateless, so the app just deletes its stored token.
   * The endpoint exists so the flow is explicit and can be extended later (token blacklist).
   */
  async logout(req, res) {
    res.json({ data: { message: 'ออกจากระบบแล้ว' } });
  },

  /** GET /api/auth/me — used on app start to restore the session */
  async me(req, res) {
    res.json({ data: { user: req.user } });
  },
};

module.exports = AuthController;
