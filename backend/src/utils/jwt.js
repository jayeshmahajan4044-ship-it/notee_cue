import jwt from 'jsonwebtoken';
import env from '../config/env.js';

export function signAccessToken(userId) {
  return jwt.sign({ sub: userId.toString() }, env.jwtSecret, {
    expiresIn: env.jwtExpiresIn,
    issuer: 'notee-api',
    audience: 'notee-mobile',
  });
}

export function verifyAccessToken(token) {
  return jwt.verify(token, env.jwtSecret, {
    issuer: 'notee-api',
    audience: 'notee-mobile',
  });
}
