# KoinoApp Backend (Sprint 1 - Auth + Profile)

TypeScript + Express backend implementing the Sprint 1 Auth & Profile contract.

## Requirements

- Node.js >= 20
- npm

## Quick Start (Local Development)

```bash
cd backend

# 1. Install dependencies
npm install

# 2. Copy environment file
cp .env.example .env

# 3. Run in development mode (with hot reload)
npm run dev
```

The server will start on **http://localhost:4000** by default.

### `EADDRINUSE` on port 4000

Another backend process is already running. **Do not start a second `npm run dev`.**

Check (bypass corporate proxy on Windows):

```powershell
$env:NO_PROXY="localhost,127.0.0.1,::1,10.0.2.2"
Invoke-WebRequest http://127.0.0.1:4000/health -Proxy $null | Select-Object -Expand Content
```

Or from `flutter_app`: `.\scripts\check-backend.ps1`

If you see FortiGate HTML `403 Forbidden: incorrect proxy service`, the proxy intercepted the request — your backend may still be fine.

To stop the old process (PowerShell):

```powershell
netstat -ano | findstr :4000
taskkill /PID <pid_from_last_column> /F
```

Then run `npm run dev` once.

- Health check: `GET http://localhost:4000/health`
- All auth endpoints are under `/auth`

## Important Notes for Flutter Developers

When running the Flutter app on **Android emulator**, use:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000
```

On **Windows desktop / web** use:

```bash
flutter run --dart-define=API_BASE_URL=http://localhost:4000
```

## Available Scripts

| Command          | Description                        |
|------------------|------------------------------------|
| `npm run dev`    | Development server with hot reload |
| `npm run build`  | Compile TypeScript to `dist/`      |
| `npm start`      | Run the compiled production build  |
| `npm run typecheck` | Type-check without emitting files |

## Current Endpoints (Sprint 2 - Feed added)

### Feed / Posts (Phase 2)
- GET /posts/posts (list, auth)
- POST /posts/posts (create)
- GET /posts/posts/:id
- POST /posts/posts/:id/like (toggle)
- GET/POST /posts/posts/:id/comments
- GET /posts/me/posts (my posts)

All protected with Bearer token like profile.

## Current Endpoints (Sprint 1 legacy)

See `api/openapi/sprint1-auth-profile.yaml` for the contract (phone flows added in implementation).

Phone-first passwordless (**canonical**, per `docs/UNIFIED_SPECIFICATION.md`):
- `POST /api/v1/auth/register-phone` — body `{ "phone", "ageAttested"?: true }` (required `true` for new accounts at verify)
- `POST /api/v1/auth/verify-phone`
- `POST /api/v1/auth/resend-otp`
- `POST /api/v1/auth/refresh-token`
- `POST /api/v1/auth/logout` (Bearer)
- `POST /api/v1/auth/logout-all` (Bearer)

Legacy aliases (same handlers): `/auth/phone/start`, `/auth/phone/verify`, `/auth/refresh`, etc.

Legacy email + session:
- `POST /auth/register/start`
- `POST /auth/register/verify`
- `POST /auth/login`
- `POST /auth/refresh`
- `POST /auth/logout` (auth required)
- `POST /auth/logout-all` (auth required)

Profile:
- `GET /me` (auth required)
- `PATCH /profile/preferences` (auth required)

## OTP Codes (Development)

During local development, OTP codes are printed directly to the backend console:

```
[local-dev] OTP for user@example.com: 482917
```

## Architecture Notes

- Business logic lives in `src/auth/auth-service.ts` (framework-agnostic).
- Routes are thin adapters in `src/routes/auth.routes.ts`.
- Errors thrown by the service are mapped to proper HTTP responses in `error-handler.ts`.
- In-memory store is used for Sprint 1 (see `src/common/memory-store.ts`).

## Next Steps (Planned)

- Real PostgreSQL + migrations
- Profile endpoints (`GET /me`, `PATCH /profile/preferences`)
- Proper structured logging and observability
