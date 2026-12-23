import { Router } from 'express';
import * as taskController from '../controllers/taskController.js';
import { protect } from '../middleware/authMiddleware.js';
import { validate } from '../middleware/validateMiddleware.js';
import {
  createTaskSchema,
  listTasksSchema,
  taskIdSchema,
  updateTaskSchema,
} from '../validators/taskValidator.js';

const router = Router();

router.use(protect);

router.post('/', validate(createTaskSchema), taskController.createTask);
router.get('/', validate(listTasksSchema), taskController.listTasks);
router.get('/:id', validate(taskIdSchema), taskController.getTask);
router.patch('/:id', validate(updateTaskSchema), taskController.updateTask);
router.patch('/:id/complete', validate(taskIdSchema), taskController.completeTask);
router.patch('/:id/reopen', validate(taskIdSchema), taskController.reopenTask);
router.delete('/:id', validate(taskIdSchema), taskController.deleteTask);

export default router;
