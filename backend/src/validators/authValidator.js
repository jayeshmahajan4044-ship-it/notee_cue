import { z } from 'zod';

const passwordSchema = z
  .string({ required_error: 'Password is required' })
  .min(8, 'Password must be at least 8 characters')
  .max(128, 'Password must be at most 128 characters')
  .regex(/[A-Za-z]/, 'Password must contain at least one letter')
  .regex(/[0-9]/, 'Password must contain at least one number');

export const registerSchema = z.object({
  body: z.object({
    name: z
      .string({ required_error: 'Full name is required' })
      .trim()
      .min(2, 'Full name must be at least 2 characters')
      .max(80, 'Full name must be at most 80 characters'),
    email: z
      .string({ required_error: 'Email is required' })
      .trim()
      .email('Please enter a valid email address')
      .max(160, 'Email must be at most 160 characters')
      .transform((val) => val.toLowerCase()),
    password: passwordSchema,
  }),
});

const emailField = z
  .string({ required_error: 'Email is required' })
  .trim()
  .email('Please enter a valid email address')
  .max(160, 'Email must be at most 160 characters')
  .transform((val) => val.toLowerCase());

const otpField = z
  .string({ required_error: 'Verification code is required' })
  .trim()
  .regex(/^\d{6}$/, 'Code must be a 6-digit number');

export const loginSchema = z.object({
  body: z.object({
    email: emailField,
    password: z
      .string({ required_error: 'Password is required' })
      .min(1, 'Password is required')
      .max(128, 'Password is too long'),
  }),
});

export const verifyEmailSchema = z.object({
  body: z.object({
    email: emailField,
    otp: otpField,
  }),
});

export const resendVerificationSchema = z.object({
  body: z.object({
    email: emailField,
  }),
});

export const forgotPasswordSchema = z.object({
  body: z.object({
    email: emailField,
  }),
});

export const resetPasswordSchema = z.object({
  body: z.object({
    email: emailField,
    otp: otpField,
    newPassword: passwordSchema,
  }),
});
