import { after, before, describe, it } from 'node:test';
import assert from 'node:assert/strict';
import jwt from 'jsonwebtoken';
import request from 'supertest';

process.env.NODE_ENV = 'test';
process.env.MONGODB_TEST_URI =
  process.env.MONGODB_TEST_URI || 'mongodb://127.0.0.1:27017/notee_test';
process.env.JWT_SECRET =
  process.env.JWT_SECRET || 'notee-test-secret-key-at-least-32-chars-long';

const { default: app } = await import('../src/app.js');
const { connectDatabase, disconnectDatabase } = await import('../src/config/database.js');
const { default: User } = await import('../src/models/User.js');
const { default: Task } = await import('../src/models/Task.js');
const { testOtpOutbox } = await import('../src/utils/email.js');

describe('Notee API — Authentication, User Isolation, and Task Management', () => {
  let userA;
  let tokenA;
  let userB;
  let tokenB;
  let taskA;
  let taskB;

  before(async () => {
    await connectDatabase(process.env.MONGODB_TEST_URI);
    await Promise.all([User.deleteMany({}), Task.deleteMany({})]);
  });

  after(async () => {
    await Promise.all([User.deleteMany({}), Task.deleteMany({})]);
    await disconnectDatabase();
  });

  describe('Authentication & Validation', () => {
    it('rejects invalid and disposable emails during registration', async () => {
      const invalidRes = await request(app).post('/api/v1/auth/register').send({
        name: 'Bad Email',
        email: 'not-an-email',
        password: 'Password123',
      });

      assert.equal(invalidRes.status, 400);
      assert.equal(invalidRes.body.success, false);

      const disposableRes = await request(app).post('/api/v1/auth/register').send({
        name: 'Disposable User',
        email: 'temp@mailinator.com',
        password: 'Password123',
      });

      assert.equal(disposableRes.status, 400);
      assert.equal(disposableRes.body.success, false);
    });

    it('1. registers User A, verifies email OTP, and never exposes passwordHash', async () => {
      const res = await request(app).post('/api/v1/auth/register').send({
        name: 'Aarav Mehta',
        email: 'Aarav@Example.com',
        password: 'Password123',
      });

      assert.equal(res.status, 201);
      assert.equal(res.body.success, true);
      assert.equal(res.body.data.requiresVerification, true);
      assert.equal(res.body.data.email, 'aarav@example.com');

      const unverifiedLogin = await request(app).post('/api/v1/auth/login').send({
        email: 'aarav@example.com',
        password: 'Password123',
      });
      assert.equal(unverifiedLogin.status, 403);

      const otp = testOtpOutbox.get('verify:aarav@example.com');
      assert.match(otp, /^\d{6}$/);

      const verifyRes = await request(app).post('/api/v1/auth/verify-email').send({
        email: 'aarav@example.com',
        otp,
      });

      assert.equal(verifyRes.status, 200);
      assert.ok(verifyRes.body.data.token);
      assert.equal(verifyRes.body.data.user.email, 'aarav@example.com');
      assert.equal(verifyRes.body.data.user.isEmailVerified, true);
      assert.equal(verifyRes.body.data.user.passwordHash, undefined);

      userA = verifyRes.body.data.user;
      tokenA = verifyRes.body.data.token;
    });

    it('rejects duplicate registration with normalized email', async () => {
      const res = await request(app).post('/api/v1/auth/register').send({
        name: 'Aarav Duplicate',
        email: 'aarav@example.com',
        password: 'Password123',
      });

      assert.equal(res.status, 409);
      assert.equal(res.body.success, false);
    });

    it('2. registers and verifies User B', async () => {
      const res = await request(app).post('/api/v1/auth/register').send({
        name: 'Maya Kapoor',
        email: 'maya@example.com',
        password: 'Password456',
      });

      assert.equal(res.status, 201);
      assert.equal(res.body.data.requiresVerification, true);

      const otp = testOtpOutbox.get('verify:maya@example.com');
      const verifyRes = await request(app).post('/api/v1/auth/verify-email').send({
        email: 'maya@example.com',
        otp,
      });

      assert.equal(verifyRes.status, 200);
      assert.ok(verifyRes.body.data.token);
      assert.equal(verifyRes.body.data.user.passwordHash, undefined);

      userB = verifyRes.body.data.user;
      tokenB = verifyRes.body.data.token;
    });

    it('supports forgot-password and reset-password with OTP', async () => {
      const forgotRes = await request(app).post('/api/v1/auth/forgot-password').send({
        email: 'maya@example.com',
      });
      assert.equal(forgotRes.status, 200);

      const resetOtp = testOtpOutbox.get('reset:maya@example.com');
      assert.match(resetOtp, /^\d{6}$/);

      const badReset = await request(app).post('/api/v1/auth/reset-password').send({
        email: 'maya@example.com',
        otp: '000000',
        newPassword: 'MayaNewPassword1',
      });
      assert.equal(badReset.status, 400);

      const goodReset = await request(app).post('/api/v1/auth/reset-password').send({
        email: 'maya@example.com',
        otp: resetOtp,
        newPassword: 'MayaNewPassword1',
      });
      assert.equal(goodReset.status, 200);

      const loginNew = await request(app).post('/api/v1/auth/login').send({
        email: 'maya@example.com',
        password: 'MayaNewPassword1',
      });
      assert.equal(loginNew.status, 200);
    });

    it('rejects login with incorrect password', async () => {
      const res = await request(app).post('/api/v1/auth/login').send({
        email: 'aarav@example.com',
        password: 'WrongPassword1',
      });

      assert.equal(res.status, 401);
      assert.equal(res.body.success, false);
    });

    it('rejects expired JWT tokens', async () => {
      const expiredToken = jwt.sign({ sub: userA.id }, process.env.JWT_SECRET, {
        expiresIn: '-10s',
        issuer: 'notee-api',
        audience: 'notee-mobile',
      });

      const res = await request(app)
        .get('/api/v1/auth/me')
        .set('Authorization', `Bearer ${expiredToken}`);

      assert.equal(res.status, 401);
      assert.equal(res.body.success, false);
    });

    it('12. denies unauthenticated requests to all protected endpoints', async () => {
      const endpoints = [
        ['get', '/api/v1/auth/me'],
        ['post', '/api/v1/auth/logout'],
        ['get', '/api/v1/tasks'],
        ['post', '/api/v1/tasks'],
        ['get', '/api/v1/users/profile'],
        ['patch', '/api/v1/users/profile'],
        ['patch', '/api/v1/users/change-password'],
      ];

      for (const [method, path] of endpoints) {
        const res = await request(app)[method](path);
        assert.equal(res.status, 401, `Expected 401 for ${method.toUpperCase()} ${path}`);
      }
    });
  });

  describe('User Isolation & Ownership Enforcement', () => {
    it('3. User A creates Task A', async () => {
      const res = await request(app)
        .post('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({
          title: 'Finalize quarterly reading list',
          description: 'Select 3 design and engineering books',
          priority: 'high',
          dueDate: new Date(Date.now() + 2 * 24 * 60 * 60 * 1000).toISOString(),
        });

      assert.equal(res.status, 201);
      assert.equal(res.body.data.task.userId, userA.id);
      taskA = res.body.data.task;
    });

    it('4. User B creates Task B', async () => {
      const res = await request(app)
        .post('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenB}`)
        .send({
          title: 'Book dental checkup',
          description: 'Call clinic before Friday',
          priority: 'medium',
          dueDate: new Date(Date.now() + 3 * 24 * 60 * 60 * 1000).toISOString(),
        });

      assert.equal(res.status, 201);
      assert.equal(res.body.data.task.userId, userB.id);
      taskB = res.body.data.task;
    });

    it('5. User A sees only Task A', async () => {
      const res = await request(app)
        .get('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenA}`);

      assert.equal(res.status, 200);
      assert.equal(res.body.data.tasks.length, 1);
      assert.equal(res.body.data.tasks[0].id, taskA.id);
      assert.equal(res.body.meta.summary.total, 1);
    });

    it('6. User B sees only Task B', async () => {
      const res = await request(app)
        .get('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenB}`);

      assert.equal(res.status, 200);
      assert.equal(res.body.data.tasks.length, 1);
      assert.equal(res.body.data.tasks[0].id, taskB.id);
      assert.equal(res.body.meta.summary.total, 1);
    });

    it('7. User A cannot read Task B', async () => {
      const res = await request(app)
        .get(`/api/v1/tasks/${taskB.id}`)
        .set('Authorization', `Bearer ${tokenA}`);

      assert.equal(res.status, 404);
    });

    it('8. User A cannot edit Task B', async () => {
      const res = await request(app)
        .patch(`/api/v1/tasks/${taskB.id}`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ title: 'Tampered title' });

      assert.equal(res.status, 404);

      const verifyRes = await request(app)
        .get(`/api/v1/tasks/${taskB.id}`)
        .set('Authorization', `Bearer ${tokenB}`);
      assert.equal(verifyRes.body.data.task.title, 'Book dental checkup');
    });

    it('9. User A cannot delete Task B', async () => {
      const res = await request(app)
        .delete(`/api/v1/tasks/${taskB.id}`)
        .set('Authorization', `Bearer ${tokenA}`);

      assert.equal(res.status, 404);

      const verifyRes = await request(app)
        .get(`/api/v1/tasks/${taskB.id}`)
        .set('Authorization', `Bearer ${tokenB}`);
      assert.equal(verifyRes.status, 200);
    });

    it('10. User A cannot complete or reopen Task B', async () => {
      const completeRes = await request(app)
        .patch(`/api/v1/tasks/${taskB.id}/complete`)
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(completeRes.status, 404);

      const reopenRes = await request(app)
        .patch(`/api/v1/tasks/${taskB.id}/reopen`)
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(reopenRes.status, 404);

      const verifyRes = await request(app)
        .get(`/api/v1/tasks/${taskB.id}`)
        .set('Authorization', `Bearer ${tokenB}`);
      assert.equal(verifyRes.body.data.task.isCompleted, false);
    });

    it('11. ownership cannot be manipulated through request bodies', async () => {
      const createSpoofRes = await request(app)
        .post('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({
          title: 'Spoof attempt on create',
          userId: userB.id,
        });

      assert.equal(createSpoofRes.status, 201);
      assert.equal(createSpoofRes.body.data.task.userId, userA.id);

      const createdId = createSpoofRes.body.data.task.id;

      const updateSpoofRes = await request(app)
        .patch(`/api/v1/tasks/${createdId}`)
        .set('Authorization', `Bearer ${tokenA}`)
        .send({
          title: 'Spoof attempt on update',
          userId: userB.id,
        });

      assert.equal(updateSpoofRes.status, 200);
      assert.equal(updateSpoofRes.body.data.task.userId, userA.id);

      // Verify User B still cannot see or touch this task
      const crossRead = await request(app)
        .get(`/api/v1/tasks/${createdId}`)
        .set('Authorization', `Bearer ${tokenB}`);
      assert.equal(crossRead.status, 404);

      // Clean up extra task
      await request(app)
        .delete(`/api/v1/tasks/${createdId}`)
        .set('Authorization', `Bearer ${tokenA}`);
    });
  });

  describe('Task Validation, Filtering, Search & Pagination', () => {
    it('rejects invalid task ID, invalid priority, missing title, and invalid due date', async () => {
      const invalidId = await request(app)
        .get('/api/v1/tasks/not-an-object-id')
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(invalidId.status, 400);

      const missingTitle = await request(app)
        .post('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ description: 'Missing title' });
      assert.equal(missingTitle.status, 400);

      const invalidPriority = await request(app)
        .post('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ title: 'Valid title', priority: 'urgent' });
      assert.equal(invalidPriority.status, 400);

      const invalidDueDate = await request(app)
        .post('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ title: 'Valid title', dueDate: 'not-a-date' });
      assert.equal(invalidDueDate.status, 400);
    });

    it('supports overdue, upcoming, completed, reopened, search, priority filter, and pagination', async () => {
      const overdueDue = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
      const upcomingDue = new Date(Date.now() + 5 * 24 * 60 * 60 * 1000).toISOString();

      const overdueRes = await request(app)
        .post('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({
          title: 'Submit tax receipt [2026]',
          priority: 'low',
          dueDate: overdueDue,
        });
      assert.equal(overdueRes.status, 201);
      const overdueTaskId = overdueRes.body.data.task.id;

      const upcomingRes = await request(app)
        .post('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({
          title: 'Plan weekend hike',
          priority: 'medium',
          dueDate: upcomingDue,
        });
      assert.equal(upcomingRes.status, 201);
      const upcomingTaskId = upcomingRes.body.data.task.id;

      // Filter overdue
      const filterOverdue = await request(app)
        .get('/api/v1/tasks?status=overdue')
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(filterOverdue.status, 200);
      assert.equal(filterOverdue.body.data.tasks.length, 1);
      assert.equal(filterOverdue.body.data.tasks[0].id, overdueTaskId);

      // Filter upcoming
      const filterUpcoming = await request(app)
        .get('/api/v1/tasks?status=upcoming')
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(filterUpcoming.status, 200);
      assert.equal(filterUpcoming.body.data.tasks.length, 2);

      // Complete and reopen
      const completeRes = await request(app)
        .patch(`/api/v1/tasks/${upcomingTaskId}/complete`)
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(completeRes.status, 200);
      assert.equal(completeRes.body.data.task.isCompleted, true);
      assert.ok(completeRes.body.data.task.completedAt);

      const completedFilter = await request(app)
        .get('/api/v1/tasks?status=completed')
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(completedFilter.body.data.tasks.length, 1);

      const reopenRes = await request(app)
        .patch(`/api/v1/tasks/${upcomingTaskId}/reopen`)
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(reopenRes.status, 200);
      assert.equal(reopenRes.body.data.task.isCompleted, false);
      assert.equal(reopenRes.body.data.task.completedAt, null);

      // Search with regex special characters
      const searchRes = await request(app)
        .get('/api/v1/tasks?search=' + encodeURIComponent('[2026]'))
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(searchRes.status, 200);
      assert.equal(searchRes.body.data.tasks.length, 1);
      assert.equal(searchRes.body.data.tasks[0].id, overdueTaskId);

      // Priority filter + pagination
      const pageRes = await request(app)
        .get('/api/v1/tasks?page=1&limit=2&sortBy=priority&sortOrder=desc')
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(pageRes.status, 200);
      assert.equal(pageRes.body.data.tasks.length, 2);
      assert.equal(pageRes.body.data.tasks[0].priority, 'high');
      assert.equal(pageRes.body.meta.pagination.totalItems, 3);
      assert.equal(pageRes.body.meta.pagination.totalPages, 2);
      assert.equal(pageRes.body.meta.pagination.hasNextPage, true);
    });
  });

  describe('Profile & Password Management', () => {
    it('updates user profile and prevents duplicate email conflict', async () => {
      const updateRes = await request(app)
        .patch('/api/v1/users/profile')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ name: 'Aarav K. Mehta' });
      assert.equal(updateRes.status, 200);
      assert.equal(updateRes.body.data.user.name, 'Aarav K. Mehta');

      const conflictRes = await request(app)
        .patch('/api/v1/users/profile')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ email: 'maya@example.com' });
      assert.equal(conflictRes.status, 409);
    });

    it('changes password securely and rejects old password afterwards', async () => {
      const wrongCurrent = await request(app)
        .patch('/api/v1/users/change-password')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({
          currentPassword: 'NotCurrentPassword1',
          newPassword: 'NewPassword789',
        });
      assert.equal(wrongCurrent.status, 401);

      const changeRes = await request(app)
        .patch('/api/v1/users/change-password')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({
          currentPassword: 'Password123',
          newPassword: 'NewPassword789',
        });
      assert.equal(changeRes.status, 200);

      const oldLogin = await request(app).post('/api/v1/auth/login').send({
        email: 'aarav@example.com',
        password: 'Password123',
      });
      assert.equal(oldLogin.status, 401);

      const newLogin = await request(app).post('/api/v1/auth/login').send({
        email: 'aarav@example.com',
        password: 'NewPassword789',
      });
      assert.equal(newLogin.status, 200);
      assert.ok(newLogin.body.data.token);
    });

    it('deletes account and associated tasks after verifying password', async () => {
      const wrongPassword = await request(app)
        .delete('/api/v1/users/profile')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ password: 'WrongPassword1' });
      assert.equal(wrongPassword.status, 401);

      const deleteRes = await request(app)
        .delete('/api/v1/users/profile')
        .set('Authorization', `Bearer ${tokenA}`)
        .send({ password: 'NewPassword789' });
      assert.equal(deleteRes.status, 200);

      const meAfterDelete = await request(app)
        .get('/api/v1/auth/me')
        .set('Authorization', `Bearer ${tokenA}`);
      assert.equal(meAfterDelete.status, 401);

      const remainingTasksA = await Task.countDocuments({ userId: userA.id });
      assert.equal(remainingTasksA, 0);

      const userBTasks = await request(app)
        .get('/api/v1/tasks')
        .set('Authorization', `Bearer ${tokenB}`);
      assert.equal(userBTasks.status, 200);
      assert.equal(userBTasks.body.data.tasks.length, 1);
    });
  });
});
