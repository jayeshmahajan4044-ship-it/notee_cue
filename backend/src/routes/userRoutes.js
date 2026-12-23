import { Router } from 'express';
import * as userController from '../controllers/userController.js';
import { protect } from '../middleware/authMiddleware.js';
import { validate } from '../middleware/validateMiddleware.js';
import { changePasswordSchema, deleteAccountSchema, updateProfileSchema } from '../validators/userValidator.js';

const router = Router();

router.use(protect);

router.get('/profile', userController.getProfile);
router.patch('/profile', validate(updateProfileSchema), userController.updateProfile);
router.patch('/change-password', validate(changePasswordSchema), userController.changePassword);
router.delete('/profile', validate(deleteAccountSchema), userController.deleteAccount);

export default router;
