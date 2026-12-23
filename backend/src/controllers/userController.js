import { asyncHandler } from '../utils/asyncHandler.js';
import { sendSuccess } from '../utils/apiResponse.js';
import * as userService from '../services/userService.js';

export const getProfile = asyncHandler(async (req, res) => {
  const user = await userService.getUserProfile(req.user.id);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Profile retrieved successfully',
    data: { user },
  });
});

export const updateProfile = asyncHandler(async (req, res) => {
  const user = await userService.updateUserProfile(req.user.id, req.validated.body);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Profile updated successfully',
    data: { user },
  });
});

export const changePassword = asyncHandler(async (req, res) => {
  await userService.changeUserPassword(req.user.id, req.validated.body);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Password updated successfully',
    data: null,
  });
});

export const deleteAccount = asyncHandler(async (req, res) => {
  await userService.deleteUserAccount(req.user.id, req.validated.body);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Account deleted successfully',
    data: null,
  });
});
