import { z } from 'zod';

const newPasswordSchema = z
  .string({ required_error: 'New password is required' })
  .min(8, 'New password must be at least 8 characters')
  .max(128, 'New password must be at most 128 characters')
  .regex(/[A-Za-z]/, 'New password must contain at least one letter')
  .regex(/[0-9]/, 'New password must contain at least one number');

export const updateProfileSchema = z.object({
  body: z
    .object({
      name: z
        .string()
        .trim()
        .min(2, 'Full name must be at least 2 characters')
        .max(80, 'Full name must be at most 80 characters')
        .optional(),
      email: z
        .string()
        .trim()
        .email('Please enter a valid email address')
        .max(160, 'Email must be at most 160 characters')
        .transform((val) => val.toLowerCase())
        .optional(),
    })
    .refine((data) => data.name !== undefined || data.email !== undefined, {
      message: 'Provide name or email to update',
    }),
});

export const changePasswordSchema = z.object({
  body: z.object({
    currentPassword: z
      .string({ required_error: 'Current password is required' })
      .min(1, 'Current password is required'),
    newPassword: newPasswordSchema,
  }),
});

export const deleteAccountSchema = z.object({
  body: z.object({
    password: z
      .string({ required_error: 'Password is required to delete account' })
      .min(1, 'Password is required to delete account'),
  }),
});
