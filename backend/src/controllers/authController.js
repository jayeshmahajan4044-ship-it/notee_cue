import { asyncHandler } from '../utils/asyncHandler.js';
import { sendSuccess } from '../utils/apiResponse.js';
import * as authService from '../services/authService.js';

export const register = asyncHandler(async (req, res) => {
  const result = await authService.registerUser(req.validated.body);
  return sendSuccess(res, {
    statusCode: 201,
    message: 'Account created successfully',
    data: result,
  });
});

export const verifyEmail = asyncHandler(async (req, res) => {
  const { user, token } = await authService.verifyEmailOtp(req.validated.body);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Email verified successfully',
    data: { user, token },
  });
});

export const resendVerification = asyncHandler(async (req, res) => {
  await authService.resendVerificationOtp(req.validated.body);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'If your account is pending verification, a new code has been sent',
    data: null,
  });
});

export const forgotPassword = asyncHandler(async (req, res) => {
  await authService.requestPasswordReset(req.validated.body);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'If an account with that email exists, a reset code has been sent',
    data: null,
  });
});

export const resetPassword = asyncHandler(async (req, res) => {
  await authService.resetPasswordWithOtp(req.validated.body);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Password reset successfully',
    data: null,
  });
});

export const login = asyncHandler(async (req, res) => {
  const { user, token } = await authService.loginUser(req.validated.body);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Signed in successfully',
    data: { user, token },
  });
});

export const logout = asyncHandler(async (_req, res) => {
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Signed out successfully',
    data: null,
  });
});

export const getMe = asyncHandler(async (req, res) => {
  const user = await authService.getAuthenticatedUser(req.user.id);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Authenticated user retrieved',
    data: { user },
  });
});
