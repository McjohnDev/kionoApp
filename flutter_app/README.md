# KoinoApp Flutter App — Phase 1 Complete (Sprint 1 - Auth, Onboarding & Social Foundation)

**Phase 1 / Sprint 1 is complete.**

Internal Dart package name: `koino_flutter`

### Phase 1 Scope Delivered
- AUTH-001..005: phone-first registration, OTP (with real resend cooldown), login, full session lifecycle (bootstrap, refresh, logout)
- ONB-001..003: onboarding preferences + editable profile settings
- FLT-001..007: Riverpod + go_router + Dio + secure storage + tests + quality gates
- Major UI refresh (post-auth): social-media-inspired experience
  - Bottom NavigationBar (Home / Discover / Verse / Me)
  - Rich, elegant Home feed (inspo stories row, hero verse card, quick-action grid, community teaser)
  - Dedicated Verse tab with beautiful quote treatment + actions
  - Discover tab (search + community connect cards)
  - Professional Me/Profile tab (avatar, stats, clean menu)
  - Global sophisticated M3 theme (refined typography, elevated cards, consistent elegant styling)
  - Real logo asset everywhere
- Package rename, rebrand to KoinoApp, full test coverage (+7 passing), debug removal

## Current Implementation

- Modern social app shell with bottom navigation for the authenticated experience
- Route guards for unauthenticated / pending verification / onboarding flows
- Real backend integration (Real*Api) + hermetic mocks for tests
- Auth + Preferences controllers
- Comprehensive widget + pure logic tests

## Prerequisites

1. Start the backend first (in a separate terminal):

```bash
cd backend
npm install
cp .env.example .env
npm run dev
```

Backend prints real 6-digit OTP codes to the console during development.

2. Run Flutter against the real backend:

**Windows desktop / web:**
```bash
flutter run --dart-define=API_BASE_URL=http://localhost:4000
```

**Android emulator:**
```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000
```

Or from `flutter_app`:
```powershell
.\scripts\run-emulator.ps1
```

**Physical Android phone (USB debugging)** — device must appear in `flutter devices` (e.g. `132773749A002529`):

Option A — **USB + adb reverse** (no need to match Wi‑Fi IP; recommended at desk):

```powershell
cd flutter_app
.\scripts\run-phone-usb.ps1
```

This runs `adb reverse tcp:4000 tcp:4000` then `API_BASE_URL=http://127.0.0.1:4000`.

Option B — **same LAN as PC** (Wi‑Fi; use your PC IPv4 from `ipconfig`):

```bash
flutter run -d 132773749A002529 --dart-define=API_BASE_URL=http://172.16.10.102:4000
```

**Two devices (emulator + phone):** do **not** run `flutter run` on both at the same time (Gradle/filecache will lock). Build one device, then `q` + `.\scripts\unlock-build.ps1` + build the other. OTP: backend console or `backend/dev-otp.log`.

If `flutter pub get` fails with a socket error to `pub.dev`, your machine may need the corporate proxy (`HTTP_PROXY` / `HTTPS_PROXY`). Gradle proxy is already set in `android/gradle.properties`.

### "Network error" on login/register

Usually the **backend is not listening** on port 4000 (not a Flutter bug).

1. Check backend (bypass corporate proxy):
   ```powershell
   .\scripts\check-backend.ps1
   ```
   Or: `curl.exe http://127.0.0.1:4000/health` — must return JSON `"status":"ok"`.

   **Do not use** plain `curl` in PowerShell if you see a FortiGate HTML page (`403 Forbidden: incorrect proxy service`). That is the **company proxy**, not your API. Set `NO_PROXY=localhost,127.0.0.1,::1,10.0.2.2` or use `check-backend.ps1`.
2. If it fails, restart the backend:
   ```powershell
   cd backend
   npm install
   npm run dev
   ```
3. If the backend terminal shows `Cannot find module 'socket.io'`, run `npm install` in `backend`, then start `npm run dev` again.
4. **Emulator:** `API_BASE_URL=http://10.0.2.2:4000` — full restart after changing `--dart-define`.
5. **USB phone:** run `adb reverse tcp:4000 tcp:4000`, then `API_BASE_URL=http://127.0.0.1:4000` (see `scripts/run-phone-usb.ps1`).

## Common Commands

```bash
flutter pub get
flutter test
flutter analyze
```

## Notes

- Tokens are persisted using `flutter_secure_storage` after successful auth.
- Auth API uses canonical paths under `/api/v1/auth/*` (see `docs/AUTH_GAP.md`).
- Registration requires 13+ age attestation (COPPA) before OTP is sent.
- The app uses the real backend by default. Tests override providers with `MockAuthApi`.
- See `backend/README.md` for backend-specific instructions.
- Restart `npm run dev` after backend auth changes so `/api/v1` routes are active.

## Current Status — Phase 1 Complete
- All Sprint 1 foundations + major social-media UI transformation delivered.
- Bottom nav, rich feed-style Home (stories + hero verse + teasers), Discover, Verse tab, elegant Profile.
- Feed evolved to be more elegant, modern & innovative: top tabs (For You/Following/Prayers/Scripture), Community Pulse widget, premium stories & create prompt, modern multi-reaction pills (Amen/Pray/Insight/Reflect), scripture/prayer special post styling, elegant media, pull-to-refresh, polished profile with cover/stats/activity.
- Tests green, rebrand + package rename complete, real logo asset integrated.

**Phase 1 is done. Phase 2 (Feed & Community seed) in progress** — 
- Backend: real posts (create, list, like, comment, my posts) + memory persistence + routes (similar to auth)
- Flutter: real backend wiring for feed, post detail view + comments, My Posts in profile, live search in Discover, saved verses in Verse tab, reporting seed, interactions.
- Full feed composer works end to end with backend.
