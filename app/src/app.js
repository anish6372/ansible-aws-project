const express = require('express');
const helmet = require('helmet');

function createApp(pool) {
  const app = express();
  app.disable('x-powered-by');
  // Security headers (CSP, nosniff, frame-ancestors, etc.); flagged by the ZAP DAST scan without them.
  // The API returns JSON only, so the CSP denies everything.
  app.use(
    helmet({
      contentSecurityPolicy: {
        useDefaults: false,
        directives: { defaultSrc: ["'none'"], frameAncestors: ["'none'"], formAction: ["'none'"], baseUri: ["'none'"] },
      },
    }),
  );
  app.use((req, res, next) => {
    res.set('Cache-Control', 'no-store'); // status responses must never be cached
    res.set('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
    next();
  });

  // Liveness: process is up. No dependencies, so the LB never kills a healthy app over a DB blip.
  app.get('/health', (req, res) => res.json({ status: 'ok' }));

  // Readiness / status: verifies the DB round trip.
  app.get('/api/status', async (req, res) => {
    try {
      const result = await pool.query('SELECT NOW() AS time');
      res.json({
        status: 'success',
        databaseConnected: true,
        serverTime: result.rows[0].time,
      });
    } catch (err) {
      console.error(JSON.stringify({ level: 'error', msg: 'db check failed', err: err.message }));
      // Do not leak driver/host details to clients.
      res.status(503).json({ status: 'error', databaseConnected: false });
    }
  });

  // JSON 404. Express's default HTML 404 also replaces the CSP header with a weaker one.
  app.use((req, res) => res.status(404).json({ status: 'error', error: 'not found' }));

  return app;
}

module.exports = { createApp };
