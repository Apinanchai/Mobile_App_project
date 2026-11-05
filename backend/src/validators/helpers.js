const AppError = require('../utils/AppError');

/**
 * Tiny field-level validator. Collects every error so the app can
 * highlight all bad fields at once (screen 04 style).
 */
class Checker {
  constructor(body) {
    this.body = body && typeof body === 'object' ? body : {};
    this.errors = {};
    this.out = {};
  }

  fail(field, message) {
    if (!this.errors[field]) this.errors[field] = message;
  }

  string(field, { required = false, min = 0, max = 255, pattern, patternMsg, label = field, trim = true } = {}) {
    let v = this.body[field];
    if (v === undefined || v === null || (typeof v === 'string' && v.trim() === '')) {
      if (required) this.fail(field, `กรุณากรอก${label}`);
      else this.out[field] = null;
      return this;
    }
    if (typeof v !== 'string') {
      this.fail(field, `${label}ต้องเป็นข้อความ`);
      return this;
    }
    if (trim) v = v.trim();
    if ([...v].length < min) this.fail(field, `${label}ต้องมีอย่างน้อย ${min} ตัวอักษร`);
    else if ([...v].length > max) this.fail(field, `${label}ต้องไม่เกิน ${max} ตัวอักษร`);
    else if (pattern && !pattern.test(v)) this.fail(field, patternMsg || `${label}ไม่ถูกต้อง`);
    else this.out[field] = v;
    return this;
  }

  int(field, { required = false, min = -Infinity, max = Infinity, label = field } = {}) {
    const raw = this.body[field];
    if (raw === undefined || raw === null || raw === '') {
      if (required) this.fail(field, `กรุณากรอก${label}`);
      return this;
    }
    const v = Number(raw);
    if (!Number.isInteger(v)) this.fail(field, `${label}ต้องเป็นจำนวนเต็ม`);
    else if (v < min || v > max) this.fail(field, `${label}ต้องอยู่ระหว่าง ${min}–${max}`);
    else this.out[field] = v;
    return this;
  }

  number(field, { required = false, min = -Infinity, max = Infinity, label = field } = {}) {
    const raw = this.body[field];
    if (raw === undefined || raw === null || raw === '') {
      if (required) this.fail(field, `กรุณากรอก${label}`);
      return this;
    }
    const v = Number(raw);
    if (!Number.isFinite(v)) this.fail(field, `${label}ต้องเป็นตัวเลข`);
    else if (v < min || v > max) this.fail(field, `${label}ต้องอยู่ระหว่าง ${min}–${max}`);
    else this.out[field] = Math.round(v * 100) / 100;
    return this;
  }

  oneOf(field, values, { required = false, label = field } = {}) {
    const v = this.body[field];
    if (v === undefined || v === null || v === '') {
      if (required) this.fail(field, `กรุณาเลือก${label}`);
      return this;
    }
    if (!values.includes(v)) this.fail(field, `${label}ไม่ถูกต้อง`);
    else this.out[field] = v;
    return this;
  }

  done() {
    if (Object.keys(this.errors).length) {
      throw AppError.badRequest('กรุณาตรวจสอบข้อมูลที่กรอก', this.errors);
    }
    return this.out;
  }
}

/** Parse a positive integer route param or throw 404 (avoids leaking SQL errors). */
function parseId(value) {
  const id = Number(value);
  if (!Number.isInteger(id) || id <= 0) throw AppError.notFound();
  return id;
}

/** "1,2,3" or ["1","2"] -> [1,2,3] (invalid entries dropped) */
function parseIdList(value) {
  if (value === undefined || value === null || value === '') return [];
  const parts = Array.isArray(value) ? value : String(value).split(',');
  return [...new Set(parts.map(Number).filter((n) => Number.isInteger(n) && n > 0))];
}

function parsePaging(query, { defaultLimit = 20, maxLimit = 50 } = {}) {
  let page = Number(query.page) || 1;
  let limit = Number(query.limit) || defaultLimit;
  page = Math.max(1, Math.floor(page));
  limit = Math.min(maxLimit, Math.max(1, Math.floor(limit)));
  return { page, limit, offset: (page - 1) * limit };
}

module.exports = { Checker, parseId, parseIdList, parsePaging };
