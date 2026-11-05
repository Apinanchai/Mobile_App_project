/**
 * Error with an HTTP status and a stable machine-readable code.
 * The Flutter app should switch on `code`; `message` is Thai text it can show directly.
 */
class AppError extends Error {
  constructor(status, code, message, details) {
    super(message);
    this.status = status;
    this.code = code;
    this.details = details;
  }

  static badRequest(message = 'ข้อมูลไม่ถูกต้อง', details) {
    return new AppError(400, 'VALIDATION_ERROR', message, details);
  }
  static unauthorized(message = 'กรุณาเข้าสู่ระบบ', code = 'UNAUTHORIZED') {
    return new AppError(401, code, message);
  }
  static forbidden(message = 'คุณไม่มีสิทธิ์ทำรายการนี้') {
    return new AppError(403, 'FORBIDDEN', message);
  }
  static notFound(message = 'ไม่พบข้อมูล') {
    return new AppError(404, 'NOT_FOUND', message);
  }
  static conflict(message, code = 'CONFLICT', details) {
    return new AppError(409, code, message, details);
  }
}

module.exports = AppError;
