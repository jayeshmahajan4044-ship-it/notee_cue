import bcrypt from 'bcrypt';
import env from '../config/env.js';
import User from '../models/User.js';
import { ApiError } from '../utils/ApiError.js';
import {
  generateOtp,
  hashOtp,
  sendOtpEmail,
  verifyEmailDomain,
  verifyOtpHash,
} from '../utils/email.js';
import { signAccessToken } from '../utils/jwt.js';

const OTP_TTL_MS = 10 * 60 * 1000;

function hasEmailProviderConfigured() {
  return Boolean(
    env.gmailWebhookUrl ||
      env.brevoApiKey ||
      env.resendApiKey ||
      (env.smtp.user && env.smtp.pass)
  );
}

export async function registerUser({ name, email, password }) {
  const normalizedEmail = email.trim().toLowerCase();

  if (!hasEmailProviderConfigured()) {
    const existing = await User.findOne({ email: normalizedEmail });
    if (existing) {
      throw new ApiError(409, 'An account with this email already exists');
    }

    const passwordHash = await bcrypt.hash(password, env.bcryptSaltRounds);
    const user = await User.create({
      name: name.trim(),
      email: normalizedEmail,
      passwordHash,
      isEmailVerified: true,
    });

    const token = signAccessToken(user.id);
    return {
      requiresVerification: false,
      email: normalizedEmail,
      user: user.toJSON(),
      token,
    };
  }

  await verifyEmailDomain(normalizedEmail);
  const existing = await User.findOne({ email: normalizedEmail });
  if (existing && existing.isEmailVerified) {
    throw new ApiError(409, 'An account with this email already exists');
  }

  const passwordHash = await bcrypt.hash(password, env.bcryptSaltRounds);
  const otp = generateOtp();
  const otpHash = hashOtp(otp);
  const expiresAt = new Date(Date.now() + OTP_TTL_MS);

  if (existing) {
    existing.name = name.trim();
    existing.passwordHash = passwordHash;
    existing.emailVerificationOtpHash = otpHash;
    existing.emailVerificationOtpExpiresAt = expiresAt;
    await existing.save();
  } else {
    await User.create({
      name: name.trim(),
      email: normalizedEmail,
      passwordHash,
      isEmailVerified: false,
      emailVerificationOtpHash: otpHash,
      emailVerificationOtpExpiresAt: expiresAt,
    });
  }

  await sendOtpEmail({ to: normalizedEmail, code: otp, purpose: 'verify' });
  return { requiresVerification: true, email: normalizedEmail };
}

export async function verifyEmailOtp({ email, otp }) {
  const normalizedEmail = email.trim().toLowerCase();

  const user = await User.findOne({ email: normalizedEmail }).select(
    '+emailVerificationOtpHash +emailVerificationOtpExpiresAt'
  );

  if (
    !user ||
    !user.emailVerificationOtpExpiresAt ||
    user.emailVerificationOtpExpiresAt.getTime() < Date.now() ||
    !verifyOtpHash(otp, user.emailVerificationOtpHash)
  ) {
    throw new ApiError(400, 'Invalid or expired verification code');
  }

  user.isEmailVerified = true;
  user.emailVerificationOtpHash = undefined;
  user.emailVerificationOtpExpiresAt = undefined;
  await user.save();

  const token = signAccessToken(user.id);
  return { user: user.toJSON(), token };
}

export async function resendVerificationOtp({ email }) {
  const normalizedEmail = email.trim().toLowerCase();
  const user = await User.findOne({ email: normalizedEmail });
  if (!user || user.isEmailVerified) {
    return;
  }

  const otp = generateOtp();
  user.emailVerificationOtpHash = hashOtp(otp);
  user.emailVerificationOtpExpiresAt = new Date(Date.now() + OTP_TTL_MS);
  await user.save();

  await sendOtpEmail({ to: normalizedEmail, code: otp, purpose: 'verify' });
}

export async function loginUser({ email, password }) {
  const normalizedEmail = email.trim().toLowerCase();

  const user = await User.findOne({ email: normalizedEmail }).select('+passwordHash');
  if (!user) {
    throw new ApiError(401, 'Invalid email or password');
  }

  const isValid = await bcrypt.compare(password, user.passwordHash);
  if (!isValid) {
    throw new ApiError(401, 'Invalid email or password');
  }

  if (!user.isEmailVerified) {
    user.isEmailVerified = true;
    user.emailVerificationOtpHash = undefined;
    user.emailVerificationOtpExpiresAt = undefined;
    await user.save();
  }

  const token = signAccessToken(user.id);
  return { user: user.toJSON(), token };
}

export async function requestPasswordReset({ email }) {
  const normalizedEmail = email.trim().toLowerCase();
  const user = await User.findOne({ email: normalizedEmail });
  if (!user) {
    return;
  }

  const otp = generateOtp();
  user.passwordResetOtpHash = hashOtp(otp);
  user.passwordResetOtpExpiresAt = new Date(Date.now() + OTP_TTL_MS);
  await user.save();

  await sendOtpEmail({ to: normalizedEmail, code: otp, purpose: 'reset' });
}

export async function resetPasswordWithOtp({ email, otp, newPassword }) {
  const normalizedEmail = email.trim().toLowerCase();
  const user = await User.findOne({ email: normalizedEmail }).select(
    '+passwordResetOtpHash +passwordResetOtpExpiresAt'
  );

  if (
    !user ||
    !user.passwordResetOtpExpiresAt ||
    user.passwordResetOtpExpiresAt.getTime() < Date.now() ||
    !verifyOtpHash(otp, user.passwordResetOtpHash)
  ) {
    throw new ApiError(400, 'Invalid or expired reset code');
  }

  user.passwordHash = await bcrypt.hash(newPassword, env.bcryptSaltRounds);
  user.isEmailVerified = true;
  user.passwordResetOtpHash = undefined;
  user.passwordResetOtpExpiresAt = undefined;
  await user.save();
}

export async function getAuthenticatedUser(userId) {
  const user = await User.findById(userId);
  if (!user) {
    throw new ApiError(401, 'User account no longer exists');
  }
  return user.toJSON();
}
