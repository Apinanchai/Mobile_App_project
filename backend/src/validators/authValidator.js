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
    .string('username', {
      required: true, min: 3, max: 30, label: 'ชื่อผู้ใช้',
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
  if (b.acceptTerms !== true) c.fail('acceptTerms', 'กรุณายอมรับเงื่อนไขการใช้งานและนโยบายความเป็นส่วนตัว');

  return c.done();
}

function validateLogin(body) {
  const b = body || {};
  const errors = {};
  if (typeof b.username !== 'string' || !b.username.trim()) errors.username = 'กรุณากรอกชื่อผู้ใช้';
  if (typeof b.password !== 'string' || b.password.length < 8) {
    errors.password = 'กรุณากรอกรหัสผ่านอย่างน้อย 8 ตัวอักษร';
  }
  if (Object.keys(errors).length) throw AppError.badRequest('กรุณาตรวจสอบข้อมูลที่กรอก', errors);
  return { username: b.username.trim().toLowerCase(), password: b.password.slice(0, 128) };
}

module.exports = { validateRegister, validateLogin };
