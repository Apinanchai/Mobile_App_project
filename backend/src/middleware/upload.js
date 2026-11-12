const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const multer = require('multer');
const AppError = require('../utils/AppError');

const MAX_BYTES = 5 * 1024 * 1024; // 5 MB (screens 10, 18)
const UPLOAD_ROOT = path.join(__dirname, '..', '..', 'uploads');

// Keep the file in memory first so we can check its real bytes before saving.
const memory = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: MAX_BYTES, files: 1 },
});

/** Detect JPG/PNG from magic bytes — don't trust the filename or Content-Type. */
function detectImageType(buf) {
  if (buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'jpg';
  if (buf.length >= 8 && buf.slice(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) return 'png';
  return null;
}

/**
 * Middleware factory: accepts a single "image" field, validates it, writes it to
 * uploads/<folder>/ and sets req.savedImageUrl (e.g. "/uploads/recipes/abc.jpg").
 */
function imageUpload(folder) {
  const single = memory.single('image');
  return (req, res, next) => {
    single(req, res, (err) => {
      if (err) {
        if (err.code === 'LIMIT_FILE_SIZE') return next(AppError.badRequest('ไฟล์รูปต้องไม่เกิน 5 MB', { image: 'ไฟล์รูปต้องไม่เกิน 5 MB' }));
        return next(AppError.badRequest('อัปโหลดรูปไม่สำเร็จ', { image: err.message }));
      }
      if (!req.file) return next(AppError.badRequest('กรุณาเลือกไฟล์รูป', { image: 'กรุณาแนบไฟล์ในฟิลด์ "image"' }));

      const type = detectImageType(req.file.buffer);
      if (!type) return next(AppError.badRequest('รองรับเฉพาะไฟล์ JPG หรือ PNG', { image: 'รองรับเฉพาะไฟล์ JPG หรือ PNG' }));

      const dir = path.join(UPLOAD_ROOT, folder);
      fs.mkdirSync(dir, { recursive: true });
      const name = `${crypto.randomUUID()}.${type}`;
      fs.writeFile(path.join(dir, name), req.file.buffer, (writeErr) => {
        if (writeErr) return next(writeErr);
        req.savedImageUrl = `/uploads/${folder}/${name}`;
        next();
      });
    });
  };
}

/** Best-effort removal of an old image when it's replaced or its recipe is deleted. */
function removeUploadedFile(url) {
  if (!url || !url.startsWith('/uploads/')) return;
  const target = path.normalize(path.join(UPLOAD_ROOT, url.slice('/uploads/'.length)));
  if (!target.startsWith(UPLOAD_ROOT)) return; // path traversal guard
  fs.unlink(target, () => {});
}

module.exports = { imageUpload, removeUploadedFile, detectImageType, UPLOAD_ROOT };
