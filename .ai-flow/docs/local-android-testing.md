# Local Android testing (emulator and USB phone)

The backend (database, Auth, API, Mailpit) runs in Docker on the laptop. The Flutter app runs on an emulator or a phone
and reaches the backend through `adb reverse`, so both use the same `apps/mobile/env/local.json` (`127.0.0.1` addresses).

The diagrams use Mermaid: they render on GitHub and in Markdown previews. In JetBrains IDEs the preview may need Mermaid
support enabled under *Languages & Frameworks → Markdown*. For how the app itself works (flow, sync, offline), see
[app-flow.md](app-flow.md).

## Environment overview

```mermaid
flowchart LR
  subgraph Laptop["LAPTOP"]
    direction TB
    subgraph Docker["Docker: make up + make run-api"]
      direction TB
      GW["Gateway<br/>127.0.0.1:54321"]
      Auth["Auth (GoTrue)<br/>:9999"]
      API["API (Go)<br/>:8080"]
      DB[("Postgres<br/>:54322")]
      Redis[("Redis<br/>127.0.0.1:6379")]
      Mail["Mailpit<br/>127.0.0.1:8025"]
    end
    ADB["adb server<br/>:5037"]
    Emu["Emulator<br/>QEMU + KVM"]
  end
  Phone["Phone<br/>USB cable"]

  GW -->|"/auth/v1/... and /verify"| Auth
  Auth --> DB
  API --> DB
  API -->|"rate limits, started sign-ins"| Redis
  API -->|"sign-in calls, JWKS"| GW
  Auth -->|"SMTP :1025"| Mail

  ADB --- Emu
  ADB --- Phone
  Emu -.->|"adb reverse 8080"| API
  Phone -.->|"adb reverse 8080"| API
```

Note: `adb reverse` is per device and disappears when the device restarts or the cable is reconnected. Set it again every
time the device starts fresh.

## Startup flow

```mermaid
flowchart TD
  A(["Start"]) --> B["make up<br/>make run-api"]
  B --> C{"Which target?"}

  C -->|"Emulator"| E1["emulator -avd Medium_Phone_API_37.0"]
  E1 --> E2["adb wait-for-device<br/>sys.boot_completed = 1"]
  E2 --> R

  C -->|"Phone over USB"| P1["USB debugging on<br/>data-capable cable"]
  P1 --> P2["adb devices -l<br/>status: device"]
  P2 -->|"unauthorized"| P3["Accept the prompt on the phone"]
  P3 --> P2
  P2 -->|"device"| R

  R["adb -s SERIAL reverse<br/>tcp:8080"] --> F["cd apps/mobile<br/>flutter run -d SERIAL<br/>--dart-define-from-file=env/local.json"]
  F --> G(["App running<br/>r = hot reload, R = hot restart, q = quit"])
```

## What happens when you use the app

The app is offline-first: diary entries are first saved to the local database on the device (Drift/SQLite), and sync
sends them to the server later. The API asks Open Food Facts live for name search and barcodes (it stores nothing from it; the phone keeps a cache).
Without network access to Open Food Facts the search shows own and shared products and a notice.

### 1. Sign-up and sign-in

```mermaid
sequenceDiagram
  autonumber
  actor U as User
  participant App as App
  participant API as API :8080
  participant GW as Gateway :54321
  participant Auth as Auth (GoTrue)
  participant DB as Postgres
  participant MP as Mailpit

  U->>App: sign up (email, password)
  App->>API: POST /v1/auth/sign-up
  API->>GW: POST /auth/v1/signup
  GW->>Auth: signup
  Auth->>DB: save user (unconfirmed)
  Auth->>MP: confirmation email with link
  U->>MP: open Mailpit on the laptop (127.0.0.1:8025)
  U->>GW: click link /verify?token=...
  GW->>Auth: /verify
  Auth->>DB: account confirmed
  U->>App: sign in (email, password)
  App->>API: POST /v1/auth/sign-in
  API->>GW: POST /auth/v1/token
  GW->>Auth: check password
  Auth-->>API: JWT (access + refresh token)
  API-->>App: session
  Note over App: token kept in flutter_secure_storage
```

A test account created through the admin API skips the email steps: it is confirmed straight away.

### 2. API request (product search, barcode scan)

```mermaid
sequenceDiagram
  autonumber
  participant App as App
  participant API as API :8080
  participant GW as Gateway :54321
  participant DB as Postgres

  App->>API: GET /v1/products/search?q=...<br/>Authorization: Bearer JWT
  opt keys not cached yet
    API->>GW: GET /auth/v1/.well-known/jwks.json
    GW-->>API: public keys
  end
  API->>API: verify token signature
  API->>DB: SELECT from products (pg_trgm index)
  DB-->>API: rows
  API-->>App: product list (JSON)
  Note over App,API: barcode scan: camera reads the code,<br/>app calls GET /v1/products/barcode/CODE
```

Without products in the `products` table, search and scan find nothing.

### 3. Diary and sync (offline-first)

```mermaid
flowchart LR
  U(["User"]) --> Ui["Diary screen"]
  Ui -->|"saved offline"| Drift[("Drift / SQLite<br/>on the device")]
  Drift -->|"network up and signed in"| Sync{{"Sync"}}
  Sync -->|"POST /v1/sync/push<br/>changes from the device"| API["API"]
  API --> PG[("Postgres")]
  PG --> API
  API -->|"GET /v1/sync/pull<br/>changes from the server"| Sync
  Sync --> Drift
```

A second phone signed in to the same account gets the entries through `pull`.

### 4. Account deletion

```mermaid
sequenceDiagram
  autonumber
  participant App as App
  participant API as API :8080
  participant DB as Postgres
  participant Auth as Auth (admin API)

  App->>API: DELETE /v1/account (JWT)
  API->>DB: delete user data
  API->>Auth: delete user<br/>(service-role key)
  Auth-->>API: OK
  API-->>App: account deleted
```

Locally the service-role key lives in `.cache/auth/service-role.jwt`, which is git-ignored.

### 5. Where the app gets its addresses

```mermaid
flowchart LR
  L["env/local.json"] -->|"flutter run<br/>--dart-define-from-file"| App["App<br/>API_BASE_URL"]
  App -->|"127.0.0.1:8080"| Dev["Port on the device"]
  Dev ==>|"adb reverse"| Lap["Same port on the laptop"]
```

On the hosted environment (Supabase, Cloud Run) the flow is the same. Only the addresses change, and Supabase sends the
emails instead of Mailpit.

## One-time setup (bootstrap)

### 1. Virtualization (emulator only)

1. BIOS/UEFI: enable **Intel Virtualization Technology** (VT-x). VT-d is not needed.
2. Packages and group:
   ```sh
   sudo apt install -y qemu-system-x86
   sudo usermod -aG kvm $USER
   ```
   Log out and back in.
3. Check:
   ```sh
   ls -l /dev/kvm                                   # must exist, group kvm
   ~/Android/Sdk/emulator/emulator -accel-check     # "KVM ... is installed and usable"
   ```

### 2. Tools on PATH

Add to `~/.bashrc` (Flutter is already there):
```sh
export ANDROID_HOME="$HOME/Android/Sdk"
export PATH="$HOME/development/flutter/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
```
Then `source ~/.bashrc`. Check with `flutter doctor`, `adb version`, `emulator -version`.

Note: `flutter doctor` may show `Android license status unknown`. This is a mismatch between Flutter and the new
cmdline-tools. It does not block the build.

### 3. Emulator (AVD)

List them with `emulator -list-avds`. The project uses `Medium_Phone_API_37.0`.
New one: Android Studio → *Virtual Device Manager* → *Create Device* → x86_64 system image.

### 4. App configuration

`make mobile-env` (repo root) writes `apps/mobile/env/local.json` (git-ignored, no secrets) from the root `.env`: `PORT` and
`MOBILE_HOST` (default `127.0.0.1`, right for `adb reverse`). With the defaults it is:
```json
{
  "API_BASE_URL": "http://127.0.0.1:8080"
}
```
The app signs in through the API, so it needs no address or key of Auth. The `AUTH_*` keys of an older `local.json` are ignored.

### 5. Test account

The local database has no accounts at first. Create a confirmed account without email:
```sh
cd ~/projects/lean-tracker
curl -s -X POST http://127.0.0.1:54321/auth/v1/admin/users \
  -H "Authorization: Bearer $(cat .cache/auth/service-role.jwt)" \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"<password, at least 8 characters>","email_confirm":true}'
```
Or sign up in the app and open the link from Mailpit (`http://127.0.0.1:8025`).

### 6. Open Food Facts products (optional)

No import is needed: the API asks Open Food Facts live (see `.ai-flow/docs/deploy.md`, section *Open Food Facts (live lookup)*).
To test the cache offline, search or scan once while online, then switch the network off.

## Daily start: emulator

```sh
# 1. Backend (containers are stopped after a laptop restart)
cd ~/projects/lean-tracker
make up
make run-api

# 2. Emulator
emulator -avd Medium_Phone_API_37.0 -no-audio &
adb wait-for-device
adb shell getprop sys.boot_completed      # wait until it returns 1

# 3. Port to the backend
adb reverse tcp:8080 tcp:8080

# 4. App
cd apps/mobile
flutter run -d emulator-5554 --dart-define-from-file=env/local.json
```
During `flutter run`: `r` hot reload, `R` hot restart, `q` quit.

## Daily start: phone over USB

1. Phone, once: *Settings → About phone → Software information* → tap *Build number* 7 times. Then *Developer options →
   USB debugging* on.
2. Connect a data-capable cable. Accept *Allow USB debugging?* on the phone (tick *Always allow from this computer*).
3. Check:
   ```sh
   adb devices -l       # status "device"; "unauthorized" = accept the prompt on the phone
   ```
4. Backend and port:
   ```sh
   cd ~/projects/lean-tracker && make up && make run-api
   adb -s <serial> reverse tcp:8080 tcp:8080
   ```
5. App:
   ```sh
   cd apps/mobile
   flutter run -d <serial> --dart-define-from-file=env/local.json
   ```
Steps 4 and 5 in one command, from the repo root (after steps 1 to 3):
```sh
make phone                    # make up, make run-api, adb reverse, flutter run on the phone
make phone SERIAL=<serial>    # pick a phone when several are connected
REVERSE_ONLY=1 sh scripts/phone.sh   # only the adb reverse rule (cable replugged, app still running)
```
`scripts/phone.sh` finds adb (`PATH`, then `$ANDROID_HOME` or `~/Android/Sdk`), takes the first connected phone (not an emulator) and reads the port from `.env`.

When the emulator and the phone are connected at the same time, always pass `-d` and `adb -s`.

## Emails and links

Locally, all emails (sign-up confirmation, password reset) go to Mailpit at `http://127.0.0.1:8025`, reachable only from
the laptop. Open links on the laptop. The browser will show an error when redirecting to
`io.github.makuchpatryk.leantracker://auth-callback`, but the account is already confirmed: sign in with the password. A reset link must open on the phone that asked for it
(the API checks it, and it works for 10 minutes): copy the address the browser was sent to, with its `code` and `state`, and
run `adb shell am start -a android.intent.action.VIEW -d '<address>'`.

## Common problems

| Symptom | Cause and fix |
| --- | --- |
| `/dev/kvm is not found` | VT-x disabled in BIOS, or no restart after changing it. See *Virtualization*. |
| `adb devices` empty, phone visible in `lsusb` as MTP | USB debugging off. Turn it on and reconnect the cable. |
| `unauthorized` | Accept the *Allow USB debugging?* prompt on the phone. |
| App cannot reach the API | `adb reverse` missing after a device restart. Set the port again. |
| Sign-in fails with "No connection" although the API runs | The API cannot reach Auth or Redis: `make up`, then `make run-api`. |
| `make up`: `failed to bind host port 0.0.0.0:54322` | Stale containers after a restart. `make down` (without `-v`, data is kept), then `make up`. |
| Auth fails: `password authentication failed for user "supabase_auth_admin"` | Old role password in the volume. `docker compose exec -T db psql -U supabase_admin -d postgres -c "ALTER ROLE supabase_auth_admin PASSWORD 'postgres';"` |
| Confirmation link returns 404 | Gateway has no `/verify` route. It is in `compose.yaml`; run `make up` again after the change. |
| `make db-reset` | Deletes the whole volume (accounts and products). Use only to start from scratch. |
| Gradle build fails on versions (AGP, `compileSdk`) | Required: AGP 9.1.0, Gradle 9.3.1, `compileSdk = 37`. |
