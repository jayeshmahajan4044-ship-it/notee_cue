# Notee Cue — Personal Task & OLED Companion App

Notee Cue is a calm, private personal task management application built with **Flutter**, **Node.js / Express**, **MongoDB**, and **ESP32-C3 OLED firmware**. Alongside full task and calendar management, it includes **Notee Glance** (time- and priority-aware smart summaries), **Cue Deck** (quick checklists synced to the device), and local document extraction for travel tickets and notes.

---

## Features

- **Notee Glance (USB Web Serial Sync)**: Ranks active tasks by time urgency and priority, shortens key details to fit a static 128×64 SH1106 OLED, and syncs live over USB at 115200 baud (`CARD1|CARD2|CARD3\n`).
- **Cue Deck**: Quick home-screen checklists and step lists persisted locally and synced to the hardware display.
- **Local Document Extraction**: Upload `.txt`, `.pdf`, `.eml`, `.html`, `.ics`, or `.md` tickets/notes during task creation to auto-extract flight, train, bus, meeting, or Wi-Fi details offline.
- **ESP32-C3 Firmware (`firmware/notee_cue_esp32/`)**: Boots with the Notee Cue logo animation into expressive pet faces, supports clock, stopwatch, Pomodoro, breathing coach, tally counter, mini torch, and NVS-backed Notee Glance / Cue Deck views.

- **Private User Accounts**: Registration, login, logout, profile editing, and password changes with persistent secure token storage (`flutter_secure_storage`).
- **Dual-Theme Design System**: Purpose-built Light and Dark modes (not inverted colors) plus System default mode, with instant switching and local persistence.
- **Dashboard Overview**: Contextual greeting, quick task creation, real-time task counts (All, Pending, Completed, Overdue), horizontal date selector, today's tasks, and upcoming tasks.
- **Full Task Management**: Create, view details, edit, delete (with confirmation), mark complete, and reopen tasks with priority (`Low`, `Medium`, `High`) and due date/time scheduling.
- **Search, Filtering & Sorting**: Search by title or notes, filter by status (`All`, `Pending`, `Completed`, `Overdue`) and priority, sort by newest, due date, or priority, and browse a dedicated Completed Tasks archive.
- **Task-Oriented Calendar**: Month grid highlighting days with scheduled tasks and displaying tasks for any selected date.
- **Security-First Backend**: Strict server-side ownership enforcement (`userId` derived exclusively from verified JWT), bcrypt password hashing, Zod validation, Helmet headers, restrictive CORS, rate limiting, and NoSQL injection sanitization.

---

## Technology Stack

### Mobile Frontend (`mobile/`)
- **Flutter** & **Dart** (Material 3)
- **Provider** — state management
- **GoRouter** — declarative navigation and authentication guards
- **Dio** — HTTP client with JWT interceptor and typed error handling
- **Flutter Secure Storage** — encrypted credential/JWT storage
- **Shared Preferences** — theme mode and remembered-email persistence
- **Google Fonts (`Inter`)** & **Lucide Icons (`lucide_icons_flutter`)**

### Backend API (`backend/`)
- **Node.js** (ES Modules) & **Express.js**
- **MongoDB** & **Mongoose**
- **JWT (`jsonwebtoken`)** & **bcrypt**
- **Zod** — schema validation for body, params, and query
- **Helmet**, **CORS**, **express-rate-limit**

---

## Architecture

### Backend (Modular MVC)
- **Routes** map HTTP endpoints and apply middleware (`protect`, `validate`, rate limiters).
- **Controllers** unwrap validated input and format uniform JSON responses.
- **Services** enforce business logic, UTC timestamp handling, and strict `{ _id, userId }` ownership filters.
- **Models** define Mongoose schemas, transforms (stripping `passwordHash` and `__v`), and compound indexes.

### Mobile (Feature-First Clean Structure)
- **`core/`**: Centralized `AppTheme` & `NoteeColors` (`ThemeExtension`), typography (`Inter`), 8-point spacing tokens, `ApiClient`, `TokenStorage`, `AppRouter`, validators, and shared UI primitives.
- **`features/`**: Self-contained modules (`authentication`, `dashboard`, `tasks`, `calendar`, `profile`, `settings`) separating data models/repositories from Provider state and UI screens.

---

## Repository Structure

```text
notee-personal-todo-app/
├── backend/
│   ├── src/
│   │   ├── config/          # Environment & MongoDB connection
│   │   ├── controllers/     # Auth, Task, and User route handlers
│   │   ├── middleware/      # JWT auth, Zod validation, rate limiting, error handler
│   │   ├── models/          # Mongoose User and Task models
│   │   ├── routes/          # Express v1 routers
│   │   ├── services/        # Business logic & strict ownership queries
│   │   ├── utils/           # ApiError, response helper, JWT, sanitization
│   │   ├── validators/      # Zod request schemas
│   │   ├── app.js           # Express app configuration
│   │   └── server.js        # Server entrypoint & graceful shutdown
│   ├── tests/               # Automated security & isolation integration tests
│   ├── .env.example
│   └── package.json
├── mobile/
│   ├── lib/
│   │   ├── core/            # Theme, routing, network, errors, utils, shared widgets
│   │   ├── features/        # authentication, dashboard, tasks, calendar, profile, settings
│   │   └── main.dart
│   ├── test/                # Widget, theme, and validator tests
│   └── pubspec.yaml
├── screenshots/             # App screenshots (Light & Dark themes)
├── .gitignore
└── README.md
```

---

## Setup & Installation

### Prerequisites
- **Node.js** 20+ and **npm**
- **MongoDB** (local Community Server 7+/8+ or MongoDB Atlas connection string)
- **Flutter SDK** 3.19+ (tested on Flutter 3.41.6 / Dart 3.11.4)

### 1. MongoDB Configuration
Ensure MongoDB is running locally on `mongodb://127.0.0.1:27017`, or use a MongoDB Atlas connection string.

### 2. Backend Setup
```bash
cd backend
npm install
cp .env.example .env
```

Configure your local environment variables in `backend/.env` using `backend/.env.example` as a reference. Keep `.env` out of version control and use a strong, unique `JWT_SECRET` for each environment.

Start the backend server:
```bash
npm run dev
```

Verify health endpoint:
```bash
curl http://127.0.0.1:5000/api/v1/health
```

### 3. Flutter Mobile Setup
```bash
cd mobile
flutter pub get
```

Run the app (defaults to `http://10.0.2.2:5000/api/v1` on Android emulator and `http://127.0.0.1:5000/api/v1` on desktop/web):
```bash
# Android emulator / desktop / web
flutter run

# Physical Android device over USB (run `adb reverse tcp:5000 tcp:5000` first)
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:5000/api/v1

# Physical Android device on the same LAN
flutter run --dart-define=API_BASE_URL=http://<YOUR_LAN_IP>:5000/api/v1

# Standalone release APK against a deployed backend
flutter build apk --release --dart-define=API_BASE_URL=https://<your-backend-domain>/api/v1
```

---

## Environment Variables (`backend/.env.example`)

| Variable | Description | Default |
|---|---|---|
| `PORT` | Express HTTP port | `5000` |
| `NODE_ENV` | `development`, `test`, or `production` | `development` |
| `MONGODB_URI` | MongoDB connection URI for development/production | `mongodb://127.0.0.1:27017/notee_dev` |
| `MONGODB_TEST_URI` | Isolated MongoDB URI for automated tests | `mongodb://127.0.0.1:27017/notee_test` |
| `JWT_SECRET` | Secret key (32+ chars required in production) | — |
| `JWT_EXPIRES_IN` | JWT expiration window | `7d` |
| `CORS_ORIGIN` | Comma-separated allowed browser origins | `http://localhost:3000` |
| `BCRYPT_SALT_ROUNDS` | bcrypt cost factor | `12` |
| `GMAIL_WEBHOOK_URL` | Google Apps Script Web App URL for OTP emails | — |
| `GMAIL_WEBHOOK_SECRET` | Shared secret for Apps Script webhook | — |
| `BREVO_API_KEY` | Optional Brevo HTTPS API key | — |
| `RESEND_API_KEY` | Optional Resend HTTPS API key | — |
| `SMTP_HOST` / `SMTP_PORT` | Optional SMTP host and port | `smtp.gmail.com` / `587` |
| `SMTP_USER` / `SMTP_PASS` | Optional SMTP credentials | — |
| `SMTP_FROM` | Sender display name and email | — |

---

## Database Schema

### `User`
| Field | Type | Constraints |
|---|---|---|
| `_id` | ObjectId | Primary key (serialized as `id`) |
| `name` | String | Required, trimmed, 2–80 chars |
| `email` | String | Required, unique, lowercase, trimmed |
| `passwordHash` | String | Required, `select: false`, stripped from JSON |
| `createdAt` / `updatedAt` | Date | UTC timestamps |

### `Task`
| Field | Type | Constraints |
|---|---|---|
| `_id` | ObjectId | Primary key (serialized as `id`) |
| `userId` | ObjectId | Required, `ref: 'User'`, `immutable: true`, indexed |
| `title` | String | Required, trimmed, 1–160 chars |
| `description` | String | Trimmed, default `""`, max 2000 chars |
| `priority` | String | Enum: `low`, `medium`, `high` (default `medium`) |
| `dueDate` | Date \| null | UTC timestamp (nullable) |
| `isCompleted` | Boolean | Default `false` |
| `completedAt` | Date \| null | UTC timestamp set when completed |
| `createdAt` / `updatedAt` | Date | UTC timestamps |

Indexes: `{ userId: 1, createdAt: -1 }`, `{ userId: 1, isCompleted: 1, dueDate: 1 }`, `{ userId: 1, priority: 1 }`.

---

## API Documentation (`/api/v1`)

All protected routes require `Authorization: Bearer <token>`.

### Authentication
- `POST /api/v1/auth/register` — Validate email domain (MX check), create/update unverified account, and send 6-digit verification OTP.
- `POST /api/v1/auth/verify-email` — Verify `{ email, otp }`, activate account, and return `{ user, token }`.
- `POST /api/v1/auth/resend-verification` — Resend 6-digit verification OTP to an unverified account.
- `POST /api/v1/auth/forgot-password` — Send 6-digit password reset OTP to `{ email }`.
- `POST /api/v1/auth/reset-password` — Verify `{ email, otp, newPassword }` and update password.
- `POST /api/v1/auth/login` — Authenticate verified `{ email, password }`. Returns `200` with `{ user, token }` (or `403` if email is unverified).
- `POST /api/v1/auth/logout` — Protected. Returns `200` acknowledgement.
- `GET /api/v1/auth/me` — Protected. Returns authenticated `{ user }`.

### Tasks (All Protected & User-Isolated)
- `POST /api/v1/tasks` — Create task `{ title, description?, priority?, dueDate? }`.
- `GET /api/v1/tasks` — List user's tasks with `meta.pagination` and `meta.summary` (`total`, `pending`, `completed`, `overdue`, `upcoming`).
  - Query params: `page`, `limit`, `search`, `status` (`all|pending|completed|overdue|upcoming`), `priority` (`low|medium|high`), `date` (`YYYY-MM-DD`), `dateFrom`, `dateTo`, `sortBy` (`createdAt|dueDate|priority|completedAt`), `sortOrder` (`asc|desc`).
- `GET /api/v1/tasks/:id` — Get single owned task.
- `PATCH /api/v1/tasks/:id` — Update `title`, `description`, `priority`, or `dueDate`.
- `PATCH /api/v1/tasks/:id/complete` — Mark owned task completed and set `completedAt`.
- `PATCH /api/v1/tasks/:id/reopen` — Reopen owned task and clear `completedAt`.
- `DELETE /api/v1/tasks/:id` — Permanently delete owned task.

### Profile (Protected)
- `GET /api/v1/users/profile` — Get current user profile.
- `PATCH /api/v1/users/profile` — Update `name` and/or `email`.
- `PATCH /api/v1/users/change-password` — Verify `currentPassword` and set `newPassword`.
- `DELETE /api/v1/users/profile` — Verify `password` and permanently delete the authenticated user and all their tasks.

---

## Security Implementation

1. **Mandatory User Isolation**: Every task read, update, complete, reopen, and delete query scopes strictly by `{ _id: taskId, userId: req.user.id }`. Unauthorized or non-existent IDs uniformly return `404` without disclosing another user's task existence.
2. **Server-Assigned Ownership**: `userId` is always populated from the verified JWT subject (`req.user.id`), marked `immutable: true` on the Mongoose schema, and ignored/stripped from request bodies via Zod.
3. **Authentication & Credential Hygiene**: Passwords are hashed with `bcrypt` (12 salt rounds), `passwordHash` is excluded at schema and serializer levels, JWTs are stored in `FlutterSecureStorage` on mobile, and auth endpoints are protected by `express-rate-limit`.
4. **Input & Transport Hardening**: Strict Zod validation, MongoDB `ObjectId` validation, NoSQL operator stripping (`$` / `.` keys), `16kb` body limit, `helmet`, and restrictive `cors`.

---

## Testing

### Backend Automated Security & Isolation Tests
Runs against the isolated `MONGODB_TEST_URI` database (`notee_test`):
```bash
cd backend
npm test
```

Verified scenarios include:
- Cross-user isolation across User A & User B (read, edit, delete, complete, reopen all denied with `404`)
- Request-body `userId` spoofing resistance on create & update
- Unauthenticated access rejection (`401`) and expired JWT rejection
- Validation errors (invalid email, duplicate email, invalid ObjectId, missing title, invalid priority, invalid due date)
- Overdue/upcoming/completed/reopened classification, search, priority sorting, pagination, profile updates, and password change

### Flutter Static Analysis & Widget Tests
```bash
cd mobile
flutter analyze
flutter test
```

---

## Screenshots

| Onboarding (Light) | Dashboard (Light) | Dashboard (Dark) |
|---|---|---|
| ![Onboarding Light](screenshots/01_onboarding_light.png) | ![Dashboard Light](screenshots/02_dashboard_light.png) | ![Dashboard Dark](screenshots/03_dashboard_dark.png) |

| All Tasks (Dark) | Calendar (Light) | Settings (Dark) |
|---|---|---|
| ![All Tasks Dark](screenshots/04_all_tasks_dark.png) | ![Calendar Light](screenshots/05_calendar_light.png) | ![Settings Dark](screenshots/06_settings_dark.png) |
