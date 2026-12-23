import express from 'express';
import helmet from 'helmet';
import cors from 'cors';
import env from './config/env.js';
import apiRoutes from './routes/index.js';
import mlRoutes from './routes/mlRoutes.js';
import { apiRateLimiter } from './middleware/rateLimitMiddleware.js';
import { errorHandler, notFoundHandler } from './middleware/errorMiddleware.js';
import { stripMongoOperators } from './utils/sanitize.js';

const app = express();

app.disable('x-powered-by');
app.set('trust proxy', 1);

app.use(helmet());

const allowedOrigins = env.corsOrigin
  .split(',')
  .map((origin) => origin.trim())
  .filter(Boolean);

app.use(
  cors({
    origin(origin, callback) {
      // Allow native mobile clients / server-to-server requests with no Origin header
      if (!origin) {
        return callback(null, true);
      }
      if (allowedOrigins.includes(origin) || (!env.isProd && /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin))) {
        return callback(null, true);
      }
      return callback(new Error('Origin not allowed by CORS'));
    },
    methods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization'],
    credentials: false,
    maxAge: 600,
  })
);

// Allow up to 6MB PDF/text payloads for local ML extraction before the strict 16kb global parser
app.use('/api/v1/ml', apiRateLimiter, express.json({ limit: '6mb' }), mlRoutes);

app.use(express.json({ limit: '16kb' }));
app.use(express.urlencoded({ extended: false, limit: '16kb' }));

app.use((req, _res, next) => {
  if (req.body && typeof req.body === 'object') {
    req.body = stripMongoOperators(req.body);
  }
  if (req.params && typeof req.params === 'object') {
    req.params = stripMongoOperators(req.params);
  }
  next();
});

app.use('/api/v1', apiRateLimiter, apiRoutes);

app.use(notFoundHandler);
app.use(errorHandler);

export default app;
