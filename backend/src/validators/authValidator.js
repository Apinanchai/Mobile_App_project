const { Checker } = require('./helpers');
const AppError = require('../utils/AppError');

const USERNAME_RE = /^[a-z0-9_.]{3,30}$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const PASSWORD_RE = /^(?=.*[A-Za-z])(?=.*\d).{8,128}$/;

function validateRegister(body) {
  const b = { ...(body || {}) };
  if (typeof b.username === 'string') b.username = b.username.trim().toLowerCase();
  if (typeof b.email === 'string') b.email = b.email.trim().toLowerCase();

  const c = new Checker(b)
    // optional: the app may register with email only — a username is then generated
    .string('username', {
      required: false, min: 3, max: 30, label: 'ชื่อผู้ใช้',
      pattern: USERNAME_RE,
      patternMsg: 'ชื่อผู้ใช้ใช้ได้เฉพาะ a-z, 0-9, _ และ . (3–30 ตัว)',
    })
    .string('email', {
      required: true, max: 255, label: 'อีเมล',
      pattern: EMAIL_RE, patternMsg: 'กรุณากรอกอีเมลให้ครบ เช่น chanan@lamduan.mfu.ac.th',
    })
    .string('displayName', { required: true, min: 1, max: 50, label: 'ชื่อที่แสดง' })
    .string('password', {
      required: true, label: 'รหัสผ่าน', trim: false, max: 128,
      pattern: PASSWORD_RE, patternMsg: 'รหัสผ่านอย่างน้อย 8 ตัวอักษร ผสมตัวอักษรและตัวเลข',
    });

  if (b.confirmPassword !== b.password) c.fail('confirmPassword', 'รหัสผ่านทั้งสองช่องไม่ตรงกัน');
  // The Flutter register screen has no terms checkbox, so acceptTerms is optional.
  // If the app sends it, it must be true.
  if (b.acceptTerms !== undefined && b.acceptTerms !== true) {
    c.fail('acceptTerms', 'กรุณายอมรับเงื่อนไขการใช้งานและนโยบายความเป็นส่วนตัว');
  }

  return c.done();
}

/**
 * Login with username OR email. Accepts any of these body fields:
 *   { username, password } · { email, password } · { identifier, password }
 * Returns { identifier, byEmail, password }.
 */
function validateLogin(body) {
  const b = body || {};
  const errors = {};
  const raw = [b.identifier, b.email, b.username].find((v) => typeof v === 'string' && v.trim());
  const field = b.email !== undefined && b.username === undefined && b.identifier === undefined ? 'email' : 'username';
  if (!raw) errors[field] = 'กรุณากรอกชื่อผู้ใช้หรืออีเมล';
  if (typeof b.password !== 'string' || b.password.length < 8) {
    errors.password = 'กรุณากรอกรหัสผ่านอย่างน้อย 8 ตัวอักษร';
  }
  if (Object.keys(errors).length) throw AppError.badRequest('กรุณาตรวจสอบข้อมูลที่กรอก', errors);
  const identifier = raw.trim().toLowerCase();
  return { identifier, byEmail: identifier.includes('@'), password: b.password.slice(0, 128) };
}

/**
 * Build a valid username from an email ("Chanan.K@lamduan.mfu.ac.th" -> "chanan.k").
 * The caller adds a number if it is already taken.
 */
function usernameFromEmail(email) {
  let base = String(email).split('@')[0].toLowerCase().replace(/[^a-z0-9_.]/g, '');
  if (base.length < 3) base = `user${base}`;
  return base.slice(0, 24); // leave room for a numeric suffix
}

/** PATCH /api/profile/password */
function validateChangePassword(body) {
  const b = body || {};
  const errors = {};
  if (typeof b.currentPassword !== 'string' || !b.currentPassword) {
    errors.currentPassword = 'กรุณากรอกรหัสผ่านปัจจุบัน';
  }
  if (typeof b.newPassword !== 'string' || !PASSWORD_RE.test(b.newPassword)) {
    errors.newPassword = 'รหัสผ่านใหม่อย่างน้อย 8 ตัวอักษร ผสมตัวอักษรและตัวเลข';
  } else if (b.newPassword === b.currentPassword) {
    errors.newPassword = 'รหัสผ่านใหม่ต้องไม่ซ้ำกับรหัสผ่านเดิม';
  }
  if (b.confirmPassword !== b.newPassword) errors.confirmPassword = 'รหัสผ่านทั้งสองช่องไม่ตรงกัน';
  if (Object.keys(errors).length) throw AppError.badRequest('กรุณาตรวจสอบข้อมูลที่กรอก', errors);
  return { currentPassword: b.currentPassword, newPassword: b.newPassword };
}

module.exports = { validateRegister, validateLogin, validateChangePassword, usernameFromEmail, PASSWORD_RE, USERNAME_RE };
