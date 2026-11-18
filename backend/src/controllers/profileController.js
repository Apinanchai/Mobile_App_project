const AppError = require('../utils/AppError');
const UserModel = require('../models/userModel');
const RecipeModel = require('../models/recipeModel');
const { parsePaging } = require('../validators/helpers');
const { publicRecipe, paginated } = require('../utils/serialize');
const { removeUploadedFile } = require('../middleware/upload');
const { signToken } = require('../middleware/auth');
const { hashPassword, verifyPassword } = require('../utils/password');
const { validateChangePassword } = require('../validators/authValidator');

const ProfileController = {
  /** GET /api/profile — screen 17 header */
  async get(req, res) {
    const stats = await UserModel.getStats(req.user.id);
    res.json({ data: { user: req.user, stats } });
  },

  /**
   * PATCH /api/profile — screen 18.
   * Only displayName and bio can change. username, email and role are ignored
   * on purpose (role is changed by admins only).
   */
  async update(req, res) {
    const b = req.body || {};
    const errors = {};
    const changes = {};

    if (b.displayName !== undefined) {
      const v = typeof b.displayName === 'string' ? b.displayName.trim() : '';
      if (!v) errors.displayName = 'กรุณากรอกชื่อที่แสดง';
      else if ([...v].length > 50) errors.displayName = 'ชื่อที่แสดงต้องไม่เกิน 50 ตัวอักษร';
      else changes.displayName = v;
    }
    if (b.bio !== undefined) {
      if (b.bio === null || b.bio === '') changes.bio = null;
      else if (typeof b.bio !== 'string') errors.bio = 'เกี่ยวกับฉันต้องเป็นข้อความ';
      else if ([...b.bio.trim()].length > 160) errors.bio = 'เกี่ยวกับฉันต้องไม่เกิน 160 ตัวอักษร';
      else changes.bio = b.bio.trim() || null;
    }
    if (Object.keys(errors).length) throw AppError.badRequest('กรุณาตรวจสอบข้อมูลที่กรอก', errors);

    const user = await UserModel.updateProfile(req.user.id, changes);
    res.json({ data: { user } });
  },

  /**
   * PATCH /api/profile/password
   * Body: { currentPassword, newPassword, confirmPassword }
   * Wrong current password -> 400 (not 401, so the app doesn't log the user out).
   * On success every old token stops working (token_version + 1) and a fresh
   * token is returned so this device stays logged in.
   */
  async changePassword(req, res) {
    const { currentPassword, newPassword } = validateChangePassword(req.body);
    const row = await UserModel.findAuthById(req.user.id);
    if (!(await verifyPassword(row.password_hash, currentPassword))) {
      throw AppError.badRequest('รหัสผ่านปัจจุบันไม่ถูกต้อง', { currentPassword: 'รหัสผ่านปัจจุบันไม่ถูกต้อง' });
    }
    const version = await UserModel.updatePassword(req.user.id, await hashPassword(newPassword));
    res.json({ data: { message: 'เปลี่ยนรหัสผ่านแล้ว', token: signToken(req.user, version), user: req.user } });
  },

  /** POST /api/profile/avatar — multipart field "image" */
  async uploadAvatar(req, res) {
    const old = req.user.avatarUrl;
    const user = await UserModel.setAvatar(req.user.id, req.savedImageUrl);
    removeUploadedFile(old);
    res.json({ data: { user } });
  },

  /** DELETE /api/profile/avatar — back to the letter avatar */
  async removeAvatar(req, res) {
    const old = req.user.avatarUrl;
    const user = await UserModel.setAvatar(req.user.id, null);
    removeUploadedFile(old);
    res.json({ data: { user } });
  },

  /** GET /api/profile/recipes — "สูตรของฉัน" tab */
  async myRecipes(req, res) {
    const paging = parsePaging(req.query);
    const { items, total } = await RecipeModel.search({
      viewerId: req.user.id, authorId: req.user.id, sort: 'latest', ...paging,
    });
    res.json(paginated(items.map(publicRecipe), total, paging));
  },
};

module.exports = ProfileController;
