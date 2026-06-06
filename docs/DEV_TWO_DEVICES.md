# Run phone + emulator + backend (local dev)

## 1. Backend (one terminal — all logs here)

```powershell
cd D:\SChrist\backend
.\scripts\start-dev.ps1
```

**Log files** (same folder):

| File | Contents |
|------|----------|
| `dev-api.log` | Every request: method, path, status, timing |
| `dev-otp.log` | OTP codes (`OTP for +237…`) |

**Watch logs in a second terminal:**

```powershell
cd D:\SChrist\backend
.\scripts\watch-dev-logs.ps1
```

Do **not** run a second `npm run dev` if you see `EADDRINUSE` — use `start-dev.ps1` once.

Health check (bypass corporate proxy):

```powershell
cd D:\SChrist\flutter_app
.\scripts\check-backend.ps1
```

---

## 2. Both devices at the same time (recommended)

**You cannot run two `flutter run` commands in parallel** — Flutter shares one `.dart_tool/flutter_build` cache (`.filecache` errors).

**Do this instead:**

```powershell
# Stop ALL flutter run terminals first (press q)
cd D:\SChrist\flutter_app
# If "flutter not recognized", either open a terminal where flutter doctor works,
# or: $env:Path = "D:\SDK\flutter\bin;" + $env:Path
.\scripts\repair-flutter-android.ps1 -ForceKillFlutter
.\scripts\run-both-devices.ps1
```

Scripts auto-add `D:\SDK\flutter\bin` to PATH when needed.

`run-both-devices.ps1` builds phone APK → installs → builds emulator APK → installs. **Both apps run at the same time** after that.

**Emulator APK + phone hot reload (recommended day-to-day):**

```powershell
cd D:\SChrist\flutter_app
.\scripts\install-emulator-run-phone.ps1
```

Builds/installs on emulator, then `flutter run` on USB phone only.

This sequentially builds two APKs (different `API_BASE_URL`), installs on phone + emulator, then **both apps run together**.

| Device | API URL |
|--------|---------|
| USB phone | `http://127.0.0.1:4000` (needs `adb reverse`) |
| Emulator | `http://10.0.2.2:4000` |

Open KoinoApp on each device manually after install.

**Optional hot reload** (one device only):

```powershell
flutter attach -d 132773749A002529
# or
flutter attach -d emulator-5554
```

---

## 3. Single device with hot reload

**Phone:**

```powershell
adb -s 132773749A002529 reverse tcp:4000 tcp:4000
cd D:\SChrist\flutter_app
.\scripts\unlock-build.ps1
flutter run -d 132773749A002529 --dart-define=API_BASE_URL=http://127.0.0.1:4000
```

**Emulator:**

```powershell
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:4000 --dart-define=FLUTTER_IMPELLER=0
```

Switch devices: press `q`, `.\scripts\unlock-build.ps1`, then run the other device.

---

## 4. Two test accounts

Use **different phone numbers** on phone vs emulator. OTP appears in `dev-otp.log` and the `start-dev` terminal.

If the same number is requested within 60s: `resend_cooldown` — wait or use another number.
