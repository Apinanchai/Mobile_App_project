const AppError = require('../utils/AppError');

function notFound(req, res, next) {
  next(new AppError(404, 'ROUTE_NOT_FOUND', `ไม่พบเส้นทาง ${req.method} ${req.originalUrl}`));
}

// eslint-disable-next-line no-unused-vars
function errorHandler(err, req, res, next) {
  // Malformed JSON body
  if (err.type === 'entity.parse.failed') {
    err = AppError.badRequest('รูปแบบ JSON ไม่ถูกต้อง');
  }
  if (err.type === 'entity.too.large') {
    err = new AppError(413, 'PAYLOAD_TOO_LARGE', 'ข้อมูลที่ส่งมีขนาดใหญ่เกินไป');
  }
  // Race condition on unique keys (e.g. two people registering the same username at once)
  if (err.code === 'ER_DUP_ENTRY') {
    err = AppError.conflict('ข้อมูลนี้ถูกใช้แล้ว', 'DUPLICATE');
  }
  // e.g. express.static: missing uploaded file
  if (!(err instanceof AppError) && err.status === 404) {
    err = AppError.notFound('ไม่พบไฟล์');
  }

  if (err instanceof AppError) {
    const body = { error: { code: err.code, message: err.message } };
    if (err.details) body.error.details = err.details;
    return res.status(err.status).json(body);
  }

  if (process.env.NODE_ENV !== 'test') console.error(err);
  return res.status(500).json({
    error: { code: 'INTERNAL_ERROR', message: 'เกิดข้อผิดพลาดที่เซิร์ฟเวอร์ กรุณาลองใหม่อีกครั้ง' },
  });
}

module.exports = { notFound, errorHandler };
