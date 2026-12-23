import bcrypt from 'bcrypt';
import env from '../config/env.js';
import Task from '../models/Task.js';
import User from '../models/User.js';
import { ApiError } from '../utils/ApiError.js';

export async function getUserProfile(userId) {
  const user = await User.findById(userId);
  if (!user) {
    throw new ApiError(404, 'User not found');
  }
  return user.toJSON();
}

export async function updateUserProfile(userId, updates) {
  const safeUpdates = {};
  if (updates.name !== undefined) {
    safeUpdates.name = updates.name.trim();
  }
  if (updates.email !== undefined) {
    const normalizedEmail = updates.email.trim().toLowerCase();
    const existing = await User.findOne({
      email: normalizedEmail,
      _id: { $ne: userId },
    }).lean();
    if (existing) {
      throw new ApiError(409, 'An account with this email already exists');
    }
    safeUpdates.email = normalizedEmail;
  }

  const user = await User.findByIdAndUpdate(
    userId,
    { $set: safeUpdates },
    { new: true, runValidators: true }
  );

  if (!user) {
    throw new ApiError(404, 'User not found');
  }
  return user.toJSON();
}

export async function changeUserPassword(userId, { currentPassword, newPassword }) {
  const user = await User.findById(userId).select('+passwordHash');
  if (!user) {
    throw new ApiError(404, 'User not found');
  }

  const matches = await bcrypt.compare(currentPassword, user.passwordHash);
  if (!matches) {
    throw new ApiError(401, 'Current password is incorrect');
  }

  const isSamePassword = await bcrypt.compare(newPassword, user.passwordHash);
  if (isSamePassword) {
    throw new ApiError(400, 'New password must be different from current password');
  }

  user.passwordHash = await bcrypt.hash(newPassword, env.bcryptSaltRounds);
  await user.save();
}

export async function deleteUserAccount(userId, { password }) {
  const user = await User.findById(userId).select('+passwordHash');
  if (!user) {
    throw new ApiError(404, 'User not found');
  }

  const matches = await bcrypt.compare(password, user.passwordHash);
  if (!matches) {
    throw new ApiError(401, 'Password is incorrect');
  }

  await Task.deleteMany({ userId });
  await User.findByIdAndDelete(userId);
}
