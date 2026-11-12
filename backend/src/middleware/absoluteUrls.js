const env = require('../config/env');

const URL_KEYS = new Set(['imageUrl', 'avatarUrl']);

/** Base URL the app can reach the server on, e.g. "http://192.168.1.10:3000". */
function baseUrlFor(req) {
  if (env.publicUrl) return env.publicUrl;
  return `${req.protocol}://${req.get('host')}`;
}

/** Recursively turn "/uploads/..." values of imageUrl / avatarUrl into full URLs. */
function absolutize(value, base) {
  if (Array.isArray(value)) return value.map((v) => absolutize(v, base));
  if (value && typeof value === 'object' && !(value instanceof Date)) {
    const out = {};
    for (const [k, v] of Object.entries(value)) {
      out[k] = URL_KEYS.has(k) && typeof v === 'string' && v.startsWith('/uploads/')
        ? base + v
        : absolutize(v, base);
    }
    return out;
  }
  return value;
}

/**
 * The database stores image paths ("/uploads/recipes/abc.jpg") so they keep
 * working if the server's address changes. Before a response is sent, this
 * middleware rewrites them to full URLs so the Flutter app can load them
 * directly with Image.network(...) — on an emulator (10.0.2.2) or a real phone.
 */
function absoluteUrls(req, res, next) {
  const json = res.json.bind(res);
  res.json = (body) => json(absolutize(body, baseUrlFor(req)));
  next();
}

module.exports = { absoluteUrls, absolutize, baseUrlFor };
