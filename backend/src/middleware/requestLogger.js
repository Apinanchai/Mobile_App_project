/**
 * Prints one line per request while the server runs, e.g.
 *   10:21:05  POST   /api/auth/login              200  44ms
 * Handy when connecting the Flutter app: you can see whether a call
 * reached the server, which route it hit and what status it got.
 * Turned off during tests.
 */
function requestLogger(req, res, next) {
  if (process.env.NODE_ENV === 'test') return next();
  const start = process.hrtime.bigint();
  res.on('finish', () => {
    const ms = Number(process.hrtime.bigint() - start) / 1e6;
    const time = new Date().toLocaleTimeString('en-GB', { hour12: false });
    const status = res.statusCode;
    const color = status >= 500 ? 31 : status >= 400 ? 33 : 32; // red / yellow / green
    const path = decodeURIComponent(req.originalUrl).slice(0, 60);
    console.log(
      `${time}  ${req.method.padEnd(6)} ${path.padEnd(40)} \x1b[${color}m${status}\x1b[0m  ${ms.toFixed(0)}ms`
    );
  });
  next();
}

module.exports = requestLogger;
