import { asyncHandler } from '../utils/asyncHandler.js';
import { sendSuccess } from '../utils/apiResponse.js';
import * as taskService from '../services/taskService.js';

export const createTask = asyncHandler(async (req, res) => {
  const task = await taskService.createTask(req.user.id, req.validated.body);
  return sendSuccess(res, {
    statusCode: 201,
    message: 'Task created successfully',
    data: { task },
  });
});

export const listTasks = asyncHandler(async (req, res) => {
  const { tasks, meta } = await taskService.listTasks(req.user.id, req.validated.query);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Tasks retrieved successfully',
    data: { tasks },
    meta,
  });
});

export const getTask = asyncHandler(async (req, res) => {
  const task = await taskService.getTaskById(req.user.id, req.validated.params.id);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Task retrieved successfully',
    data: { task },
  });
});

export const updateTask = asyncHandler(async (req, res) => {
  const task = await taskService.updateTask(
    req.user.id,
    req.validated.params.id,
    req.validated.body
  );
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Task updated successfully',
    data: { task },
  });
});

export const completeTask = asyncHandler(async (req, res) => {
  const task = await taskService.completeTask(req.user.id, req.validated.params.id);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Task marked as completed',
    data: { task },
  });
});

export const reopenTask = asyncHandler(async (req, res) => {
  const task = await taskService.reopenTask(req.user.id, req.validated.params.id);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Task reopened',
    data: { task },
  });
});

export const deleteTask = asyncHandler(async (req, res) => {
  const result = await taskService.deleteTask(req.user.id, req.validated.params.id);
  return sendSuccess(res, {
    statusCode: 200,
    message: 'Task deleted successfully',
    data: result,
  });
});
