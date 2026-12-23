import mongoose from 'mongoose';
import Task from '../models/Task.js';
import { ApiError } from '../utils/ApiError.js';
import { escapeRegex } from '../utils/sanitize.js';

function buildTaskFilter(userId, query) {
  const now = new Date();
  const filter = { userId };

  if (query.status === 'pending') {
    filter.isCompleted = false;
  } else if (query.status === 'completed') {
    filter.isCompleted = true;
  } else if (query.status === 'overdue') {
    filter.isCompleted = false;
    filter.dueDate = { $ne: null, $lt: now };
  } else if (query.status === 'upcoming') {
    filter.isCompleted = false;
    filter.dueDate = { $ne: null, $gte: now };
  }

  if (query.priority) {
    filter.priority = query.priority;
  }

  if (query.dateFrom || query.dateTo) {
    const range = {};
    if (query.dateFrom) range.$gte = new Date(query.dateFrom);
    if (query.dateTo) range.$lte = new Date(query.dateTo);
    filter.dueDate = filter.dueDate ? { ...filter.dueDate, ...range } : range;
  } else if (query.date) {
    const dayStart = new Date(`${query.date}T00:00:00.000Z`);
    const dayEnd = new Date(`${query.date}T23:59:59.999Z`);
    const range = { $gte: dayStart, $lte: dayEnd };
    filter.dueDate = filter.dueDate ? { ...filter.dueDate, ...range } : range;
  }

  if (query.search) {
    const safePattern = escapeRegex(query.search);
    const regex = new RegExp(safePattern, 'i');
    filter.$or = [{ title: regex }, { description: regex }];
  }

  return filter;
}

export async function getTaskSummary(userId) {
  const now = new Date();
  const [total, pending, completed, overdue, upcoming] = await Promise.all([
    Task.countDocuments({ userId }),
    Task.countDocuments({ userId, isCompleted: false }),
    Task.countDocuments({ userId, isCompleted: true }),
    Task.countDocuments({ userId, isCompleted: false, dueDate: { $ne: null, $lt: now } }),
    Task.countDocuments({ userId, isCompleted: false, dueDate: { $ne: null, $gte: now } }),
  ]);

  return { total, pending, completed, overdue, upcoming };
}

export async function createTask(userId, payload) {
  const task = await Task.create({
    userId,
    title: payload.title,
    description: payload.description ?? '',
    priority: payload.priority ?? 'medium',
    dueDate: payload.dueDate ?? null,
    isCompleted: false,
    completedAt: null,
  });

  return task.toJSON();
}

export async function listTasks(userId, query) {
  const filter = buildTaskFilter(userId, query);
  const { page, limit, sortBy, sortOrder } = query;
  const skip = (page - 1) * limit;
  const sortDirection = sortOrder === 'asc' ? 1 : -1;

  let tasks;
  if (sortBy === 'priority') {
    const matchFilter = {
      ...filter,
      userId: new mongoose.Types.ObjectId(userId),
    };
    const docs = await Task.aggregate([
      { $match: matchFilter },
      {
        $addFields: {
          priorityRank: {
            $switch: {
              branches: [
                { case: { $eq: ['$priority', 'high'] }, then: 3 },
                { case: { $eq: ['$priority', 'medium'] }, then: 2 },
                { case: { $eq: ['$priority', 'low'] }, then: 1 },
              ],
              default: 0,
            },
          },
        },
      },
      { $sort: { priorityRank: sortDirection, createdAt: -1 } },
      { $skip: skip },
      { $limit: limit },
      {
        $project: {
          _id: 0,
          id: { $toString: '$_id' },
          userId: { $toString: '$userId' },
          title: 1,
          description: 1,
          priority: 1,
          dueDate: 1,
          isCompleted: 1,
          completedAt: 1,
          createdAt: 1,
          updatedAt: 1,
        },
      },
    ]);
    tasks = docs;
  } else {
    const sortSpec = { [sortBy]: sortDirection, _id: -1 };
    const docs = await Task.find(filter).sort(sortSpec).skip(skip).limit(limit);
    tasks = docs.map((doc) => doc.toJSON());
  }

  const [filteredTotal, summary] = await Promise.all([
    Task.countDocuments(filter),
    getTaskSummary(userId),
  ]);

  const totalPages = Math.max(1, Math.ceil(filteredTotal / limit));

  return {
    tasks,
    meta: {
      pagination: {
        page,
        limit,
        totalItems: filteredTotal,
        totalPages,
        hasNextPage: page < totalPages,
        hasPrevPage: page > 1,
      },
      summary,
    },
  };
}

export async function getTaskById(userId, taskId) {
  const task = await Task.findOne({ _id: taskId, userId });
  if (!task) {
    throw new ApiError(404, 'Task not found');
  }
  return task.toJSON();
}

export async function updateTask(userId, taskId, updates) {
  const safeUpdates = {};
  if (updates.title !== undefined) safeUpdates.title = updates.title;
  if (updates.description !== undefined) safeUpdates.description = updates.description;
  if (updates.priority !== undefined) safeUpdates.priority = updates.priority;
  if (updates.dueDate !== undefined) safeUpdates.dueDate = updates.dueDate;

  const task = await Task.findOneAndUpdate(
    { _id: taskId, userId },
    { $set: safeUpdates },
    { new: true, runValidators: true }
  );

  if (!task) {
    throw new ApiError(404, 'Task not found');
  }
  return task.toJSON();
}

export async function completeTask(userId, taskId) {
  const task = await Task.findOneAndUpdate(
    { _id: taskId, userId },
    {
      $set: {
        isCompleted: true,
        completedAt: new Date(),
      },
    },
    { new: true, runValidators: true }
  );

  if (!task) {
    throw new ApiError(404, 'Task not found');
  }
  return task.toJSON();
}

export async function reopenTask(userId, taskId) {
  const task = await Task.findOneAndUpdate(
    { _id: taskId, userId },
    {
      $set: {
        isCompleted: false,
        completedAt: null,
      },
    },
    { new: true, runValidators: true }
  );

  if (!task) {
    throw new ApiError(404, 'Task not found');
  }
  return task.toJSON();
}

export async function deleteTask(userId, taskId) {
  const deleted = await Task.findOneAndDelete({ _id: taskId, userId });
  if (!deleted) {
    throw new ApiError(404, 'Task not found');
  }
  return { id: deleted.id };
}
