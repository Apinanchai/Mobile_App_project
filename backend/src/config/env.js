require('dotenv').config({ quiet: true });

const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  port: Number(process.env.PORT) || 3000,
  db: {
    host: process.env.DB_HOST || 'localhost',
    port: Number(process.env.DB_PORT) || 3306,
    user: process.env.DB_USER || 'root',
    password: process.env.DB_PASSWORD || '',
    database: process.env.DB_NAME || 'dorm_kitchen',
  },
  jwt: {
    secret: process.env.JWT_SECRET,
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  },
  corsOrigin: process.env.CORS_ORIGIN || '*',
  // Optional: fixed address the app uses to reach this server (no trailing slash),
  // e.g. http://192.168.1.10:3000. If empty, image URLs use the request's own host.
  publicUrl: (process.env.PUBLIC_URL || '').replace(/\/+$/, ''),
};

if (!env.jwt.secret || env.jwt.secret.length < 16) {
  throw new Error('JWT_SECRET is missing or too short (min 16 chars). Set it in .env');
}

module.exports = env;
