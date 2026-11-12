const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const env = require('./config/env');
const routes = require('./routes');
const { notFound, errorHandler } = require('./middleware/errorHandler');
const { UPLOAD_ROOT } = require('./middleware/upload');
const requestLogger = require('./middleware/requestLogger');
const { absoluteUrls } = require('./middleware/absoluteUrls');

const app = express();

app.disable('x-powered-by');
app.use(requestLogger);
app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
app.use(cors({ origin: env.corsOrigin === '*' ? '*' : env.corsOrigin.split(',').map((s) => s.trim()) }));
app.use(express.json({ limit: '200kb' }));

// Uploaded images (recipe photos, avatars)
app.use('/uploads', express.static(UPLOAD_ROOT, { fallthrough: false, index: false }));

app.use('/api', absoluteUrls, routes);

app.use(notFound);
app.use(errorHandler);

module.exports = app;
