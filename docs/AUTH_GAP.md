# Q1 Authentication Gap Tracker

Canonical sources: [01_Authentication.md](./01_Authentication.md), [UNIFIED_SPECIFICATION.md](./UNIFIED_SPECIFICATION.md).

Last updated: 2026-05-30

## Status legend

| Status | Meaning |
|--------|---------|
| **done** | Implemented and wired |
| **deferred** | Planned later (explicit skip noted where applicable) |
| **skipped** | Intentionally not doing per team decision |

---

## Done

| ID | Gap | Notes |
|----|-----|--------|
| GAP-01 | `/api/v1` auth API paths | Flutter + backend |
| GAP-02 | COPPA 13+ attestation | Register + OTP + verify API |
| GAP-03 | PostgreSQL runtime | When `DATABASE_URL` set; `npm run migrate` |
| GAP-04 | Redis OTP + rate limits | When `REDIS_URL` set; else PG/memory |
| GAP-06 | Phone-only Phase 1 | Email/password routes removed |
| GAP-07 | Community guidelines acceptance | Register + OTP + backend enforcement |
| GAP-09 | CI skeleton | `.github/workflows/ci.yml` + `npm test` |
| GAP-10 | OpenAPI phone `/api/v1` | `api/openapi/v1-auth-phone.yaml` |
| GAP-11 | Max 5 devices | Oldest session revoked when cap exceeded |
| GAP-13 | Rate limits + TLS/security | `helmet`, `express-rate-limit`, `FORCE_HTTPS`, optional direct TLS |
| GAP-14 | Integration tests | `backend/tests/auth.integration.test.ts` |
| GAP-15 | E.164 hardening | `validateAndNormalizePhoneE164`, `invalid_phone` errors |
| GAP-12 | Audit log query API | `GET /api/v1/admin/audit/events` (X-Admin-Key), user `GET /api/v1/account/security-events` |
| GAP-16 | 2FA (TOTP) | Backend + Flutter account UI; OTP screen supports login 2FA |
| GAP-17 | Export / delete | Backend + Flutter account UI |
| — | Offline local DB (Q1-E3-S5) | `sqflite` profile/preferences cache + bootstrap fallback |
| — | User blocking (baseline) | `POST/GET/DELETE /api/v1/account/blocks` + Flutter UI |
| — | Church directory / parental | Placeholder screens (future release) |

## Skipped (by decision)

| ID | Gap | Notes |
|----|-----|--------|
| GAP-05 | Twilio / SMS | Deferred — dev console OTP for now |
| GAP-08 | Docker Compose | Not used — local Postgres/Redis install instead |

---

## Deferred (implement later)

| ID | Gap | Priority |
|----|-----|----------|
| — | Church directory (full data + search) | Phase 2+ |
| — | Parental controls (13–17 workflows) | P2 |
| — | Biometric unlock (device-local) | Phase 2 |
| — | Email/Google/Apple linking | Phase 2+ |
| — | Password reset flows | Phase 2+ |

---

## Local setup (no Docker)

1. Install **PostgreSQL** and create database `koino`.
2. Copy `backend/.env.example` → `backend/.env` and set `DATABASE_URL`.
3. Run migrations: `cd backend && npm run migrate`
4. Optional: install **Redis**, set `REDIS_URL=redis://localhost:6379`
5. `npm run dev` — logs show `Auth store: postgres | OTP cache: redis` (or fallbacks).
6. Run tests: `npm test` (uses in-memory store; no DB required).

Without `DATABASE_URL`, auth uses **in-memory** (dev only, data lost on restart).

---

## API mapping

| Canonical (`/api/v1/auth`) | Handler |
|----------------------------|---------|
| `POST /register-phone` | `phoneStart` |
| `POST /verify-phone` | `phoneVerify` (+ optional `totpCode` if 2FA on) |
| `POST /resend-otp` | `registerResend` |
| `POST /refresh-token` | `refresh` |
| `POST /logout` | `logout` |
| `POST /logout-all` | `logoutAll` |
| `POST /2fa/setup` | TOTP secret + otpauth URL |
| `POST /2fa/verify` | Enable 2FA |
| `POST /2fa/disable` | Disable 2FA |
| `GET /2fa/status` | 2FA status |

| Account (`/api/v1/account`) | Handler |
|-----------------------------|---------|
| `GET /export` | GDPR JSON export |
| `POST /delete` | Soft-delete account (`confirm: true`) |

Legacy aliases under `/auth/*` remain for compatibility.

OpenAPI: `api/openapi/v1-auth-phone.yaml` (also served at `/api/openapi/v1-auth-phone.yaml`).
