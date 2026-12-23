import env from '../config/env.js';
import { ApiError } from '../utils/ApiError.js';

export function notFoundHandler(req, _res, next) {
  next(new ApiError(404, `Route ${req.method} ${req.originalUrl} not found`));
}

export function errorHandler(err, _req, res, _next) {
  let statusCode = err.statusCode || 500;
  let message = err.message || 'Internal server error';
  let details = err.details || null;

  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    statusCode = 400;
    message = 'Malformed JSON request body';
  } else if (err.name === 'CastError') {
    statusCode = 400;
    message = `Invalid ${err.path || 'identifier'} format`;
  } else if (err.name === 'ValidationError') {
    statusCode = 400;
    const errors = Object.values(err.errors || {}).map((e) => ({
      field: e.path,
      message: e.message,
    }));
    message = errors[0]?.message || 'Validation failed';
    details = errors;
  } else if (err.code === 11000) {
    statusCode = 409;
    const field = Object.keys(err.keyPattern || {})[0] || 'field';
    message = `${field.charAt(0).toUpperCase() + field.slice(1)} is already in use`;
  }

  if (statusCode >= 500) {
    console.error('[API Error]', statusCode, err.message);
  }

  if (statusCode >= 500 && env.isProd) {
    message = 'Something went wrong. Please try again later.';
    details = null;
  }

  const response = {
    success: false,
    message,
  };

  if (details) {
    response.details = details;
  }

  if (!env.isProd && !env.isTest && statusCode >= 500) {
    response.stack = err.stack;
  }

  return res.status(statusCode).json(response);
}
