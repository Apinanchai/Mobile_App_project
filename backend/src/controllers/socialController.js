const AppError = require('../utils/AppError');
const RecipeModel = require('../models/recipeModel');
const CommentModel = require('../models/commentModel');
const LikeModel = require('../models/likeModel');
const NotificationModel = require('../models/notificationModel');
const { parseId } = require('../validators/helpers');

const MAX_COMMENT = 500;

function validateText(body) {
  const text = typeof body?.text === 'string' ? body.text.trim() : '';
  if (!text) throw AppError.badRequest('กรุณาพิมพ์ความคิดเห็น', { text: 'กรุณาพิมพ์ความคิดเห็น' });
  if ([...text].length > MAX_COMMENT) {
    throw AppError.badRequest(`ความคิดเห็นต้องไม่เกิน ${MAX_COMMENT} ตัวอักษร`, { text: `ไม่เกิน ${MAX_COMMENT} ตัวอักษร` });
  }
  return text;
}

async function mustFindRecipe(id) {
  const recipe = await RecipeModel.findOwnership(id);
  if (!recipe) throw AppError.notFound('ไม่พบสูตรอาหารนี้');
  return recipe;
}

async function mustFindComment(id) {
  const comment = await CommentModel.findOwnership(id);
  if (!comment) throw AppError.notFound('ไม่พบความคิดเห็นนี้');
  return comment;
}

/**
 * New comment → notify the recipe owner (recipe_comment) and, for a reply,
 * the person being answered (comment_reply). Nobody is notified twice or
 * about their own comment (NotificationModel.create skips self).
 */
async function notifyNewComment({ recipe, commentId, actorId, replyToUserId, text }) {
  if (replyToUserId) {
    await NotificationModel.create({
      userId: replyToUserId,
      type: 'comment_reply',
      title: 'มีคนตอบกลับความคิดเห็นของคุณ',
      message: text,
      actorId,
      recipeId: recipe.id,
      commentId,
    });
  }
  if (recipe.author_id !== replyToUserId) {
    await NotificationModel.create({
      userId: recipe.author_id,
      type: 'recipe_comment',
      title: `มีความคิดเห็นใหม่ในสูตร "${recipe.title}"`,
      message: text,
      actorId,
      recipeId: recipe.id,
      commentId,
    });
  }
}

const SocialController = {
  validateText,

  // ───────────── recipe likes ─────────────

  /** PUT /api/recipes/:id/like — idempotent */
  async likeRecipe(req, res) {
    const id = parseId(req.params.id);
    await mustFindRecipe(id);
    await LikeModel.likeRecipe(req.user.id, id);
    res.json({ data: { recipeId: id, isLiked: true, likeCount: await LikeModel.recipeLikeCount(id) } });
  },

  /** DELETE /api/recipes/:id/like — idempotent */
  async unlikeRecipe(req, res) {
    const id = parseId(req.params.id);
    await mustFindRecipe(id);
    await LikeModel.unlikeRecipe(req.user.id, id);
    res.json({ data: { recipeId: id, isLiked: false, likeCount: await LikeModel.recipeLikeCount(id) } });
  },

  // ───────────── comments ─────────────

  /** GET /api/recipes/:id/comments — whole thread as a tree (oldest first) */
  async listComments(req, res) {
    const id = parseId(req.params.id);
    await mustFindRecipe(id);
    const { items, total } = await CommentModel.listForRecipe(id, req.user.id);
    res.json({ data: items, total });
  },

  /**
   * POST /api/recipes/:id/comments
   * Body: { text, parentId? } — parentId = the comment being answered (any depth).
   * A reply remembers whose comment it answers, shown as "ตอบกลับ @ชื่อ".
   */
  async addComment(req, res) {
    const recipeId = parseId(req.params.id);
    const text = validateText(req.body);
    const recipe = await mustFindRecipe(recipeId);

    let parentId = null;
    let replyToUserId = null;
    if (req.body.parentId !== undefined && req.body.parentId !== null) {
      const pid = Number(req.body.parentId);
      const parent = Number.isInteger(pid) && pid > 0 ? await CommentModel.findOwnership(pid) : null;
      if (!parent || parent.recipe_id !== recipeId) {
        throw AppError.badRequest('ไม่พบความคิดเห็นที่ต้องการตอบกลับ', { parentId: 'ไม่พบความคิดเห็นนี้ในสูตรนี้' });
      }
      parentId = parent.id;
      replyToUserId = parent.user_id;
    }

    const id = await CommentModel.create({ recipeId, userId: req.user.id, parentId, replyToUserId, text });
    await notifyNewComment({ recipe, commentId: id, actorId: req.user.id, replyToUserId, text });
    const comment = await CommentModel.findById(id, req.user.id);
    res.status(201).json({ data: { ...comment, replies: [] } });
  },

  /** PATCH /api/comments/:id — owner only. Body: { text } */
  async editComment(req, res) {
    const id = parseId(req.params.id);
    const text = validateText(req.body);
    const comment = await mustFindComment(id);
    if (comment.user_id !== req.user.id) throw AppError.forbidden('แก้ไขได้เฉพาะความคิดเห็นของตัวเอง');
    await CommentModel.updateText(id, text);
    res.json({ data: await CommentModel.findById(id, req.user.id) });
  },

  /** DELETE /api/comments/:id — owner or admin. Its replies are deleted too. Body (optional): { reason } */
  async deleteComment(req, res) {
    const id = parseId(req.params.id);
    const comment = await mustFindComment(id);
    if (comment.user_id !== req.user.id && req.user.role !== 'admin') {
      throw AppError.forbidden('ลบได้เฉพาะความคิดเห็นของตัวเอง');
    }
    // Optional body { reason } — admin's reason, shown to the comment's author
    const rawReason = req.body?.reason;
    if (rawReason !== undefined && rawReason !== null && typeof rawReason !== 'string') {
      throw AppError.badRequest('เหตุผลต้องเป็นข้อความ', { reason: 'เหตุผลต้องเป็นข้อความ' });
    }
    const reason = typeof rawReason === 'string' ? rawReason.trim() : '';
    if ([...reason].length > 255) {
      throw AppError.badRequest('เหตุผลต้องไม่เกิน 255 ตัวอักษร', { reason: 'ไม่เกิน 255 ตัวอักษร' });
    }
    const deletedCount = await CommentModel.remove(id);
    if (comment.user_id !== req.user.id) {
      // admin removed someone else's comment → tell the author (with the reason, if given)
      await NotificationModel.create({
        userId: comment.user_id,
        type: 'comment_deleted',
        title: 'ความคิดเห็นของคุณถูกลบโดยผู้ดูแลระบบ',
        message: reason ? `เหตุผล: ${reason} — ความคิดเห็น: "${comment.body}"` : comment.body,
        actorId: req.user.id,
        recipeId: comment.recipe_id,
        commentId: id,
      });
    }
    res.json({ data: { deletedCommentId: id, deletedCount } });
  },

  /** PUT /api/comments/:id/like — idempotent */
  async likeComment(req, res) {
    const id = parseId(req.params.id);
    await mustFindComment(id);
    await LikeModel.likeComment(req.user.id, id);
    res.json({ data: { commentId: id, isLiked: true, likeCount: await LikeModel.commentLikeCount(id) } });
  },

  /** DELETE /api/comments/:id/like — idempotent */
  async unlikeComment(req, res) {
    const id = parseId(req.params.id);
    await mustFindComment(id);
    await LikeModel.unlikeComment(req.user.id, id);
    res.json({ data: { commentId: id, isLiked: false, likeCount: await LikeModel.commentLikeCount(id) } });
  },
};

module.exports = SocialController;
