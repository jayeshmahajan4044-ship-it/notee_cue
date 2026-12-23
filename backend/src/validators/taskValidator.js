import { z } from 'zod';
import mongoose from 'mongoose';

const dueDateSchema = z
  .union([z.string(), z.date(), z.null()])
  .optional()
  .transform((val, ctx) => {
    if (val === undefined) return undefined;
    if (val === null || val === '') return null;
    const parsed = val instanceof Date ? val : new Date(val);
    if (Number.isNaN(parsed.getTime())) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        message: 'Invalid due date format',
      });
      return z.NEVER;
    }
    return parsed;
  });

const objectIdParam = z.object({
  id: z.string().refine((val) => mongoose.Types.ObjectId.isValid(val), {
    message: 'Invalid task ID format',
  }),
});

export const createTaskSchema = z.object({
  body: z.object({
    title: z
      .string({ required_error: 'Task title is required' })
      .trim()
      .min(1, 'Task title cannot be empty')
      .max(160, 'Task title must be at most 160 characters'),
    description: z
      .string()
      .trim()
      .max(2000, 'Description must be at most 2000 characters')
      .optional()
      .default(''),
    priority: z.enum(['low', 'medium', 'high']).optional().default('medium'),
    dueDate: dueDateSchema,
  }),
});

export const updateTaskSchema = z.object({
  params: objectIdParam,
  body: z
    .object({
      title: z
        .string()
        .trim()
        .min(1, 'Task title cannot be empty')
        .max(160, 'Task title must be at most 160 characters')
        .optional(),
      description: z
        .string()
        .trim()
        .max(2000, 'Description must be at most 2000 characters')
        .optional(),
      priority: z.enum(['low', 'medium', 'high']).optional(),
      dueDate: dueDateSchema,
    })
    .refine(
      (data) =>
        data.title !== undefined ||
        data.description !== undefined ||
        data.priority !== undefined ||
        data.dueDate !== undefined,
      {
        message: 'At least one updatable field must be provided',
      }
    ),
});

export const taskIdSchema = z.object({
  params: objectIdParam,
});

export const listTasksSchema = z.object({
  query: z.object({
    page: z.coerce.number().int().min(1).default(1),
    limit: z.coerce.number().int().min(1).max(100).default(20),
    search: z.string().trim().max(120).optional(),
    status: z.enum(['all', 'pending', 'completed', 'overdue', 'upcoming']).optional().default('all'),
    priority: z.enum(['low', 'medium', 'high']).optional(),
    date: z
      .string()
      .regex(/^\d{4}-\d{2}-\d{2}$/, 'Date must be in YYYY-MM-DD format')
      .optional(),
    dateFrom: z
      .string()
      .refine((val) => !Number.isNaN(new Date(val).getTime()), 'Invalid dateFrom timestamp')
      .optional(),
    dateTo: z
      .string()
      .refine((val) => !Number.isNaN(new Date(val).getTime()), 'Invalid dateTo timestamp')
      .optional(),
    sortBy: z.enum(['createdAt', 'dueDate', 'priority', 'completedAt']).optional().default('createdAt'),
    sortOrder: z.enum(['asc', 'desc']).optional().default('desc'),
  }),
});
