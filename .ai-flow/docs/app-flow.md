# How the app works: services, flow and offline behavior

This document explains what runs where, what the user goes through step by step, when the app talks to the server,
and what happens without a network. It is written from the code (mobile `apps/mobile/lib`, API `apps/api`) and the
[architecture](architecture.md). Product rules (BR-, FR-) are in the [PRD](prd.md). How to run the app locally is in
[local-android-testing.md](local-android-testing.md).

The diagrams use Mermaid: they render on GitHub and in Markdown previews.

## 1. Services and who talks to whom

The app is **local first**: the phone keeps its own database and works without a network. The server is used for
sign-in, for product data (own and shared products, and Open Food Facts, which the API asks live) and to keep several
devices in step.

```mermaid
flowchart LR
  subgraph Phone["PHONE (Flutter app)"]
    direction TB
    UI["Screens<br/>Diary, Summary, Settings"]
    UC["Use cases<br/>(per module)"]
    Drift[("Drift / SQLite<br/>diary, meals, goals, own products,<br/>favorites, recents, reminders,<br/>sync state")]
    Secure[("Secure storage<br/>session tokens")]
    Sync["Sync engine"]
    Notif["Local notifications<br/>(reminders)"]
    UI --> UC --> Drift
    UC --> Sync
    Sync --> Drift
  end

  subgraph Backend["BACKEND"]
    direction TB
    GW["Auth gateway<br/>/auth/v1/...<br/>(today Supabase)"]
    Auth["Auth provider<br/>(Supabase Auth, GoTrue)"]
    API["Go API<br/>/v1/..."]
    PG[("Postgres<br/>users, diary, goals,<br/>own and shared products")]
    Mail["Email sender<br/>(Mailpit locally)"]
    GW --> Auth
    Auth --> PG
    Auth --> Mail
    API --> PG
    API -->|"sign in, sign up, reset, refresh (secret key)"| GW
    API -.->|"JWKS: verify tokens"| GW
    Redis[("Redis<br/>rate limits, started sign-ins")]
    API --> Redis
    OFF["Open Food Facts<br/>(asked live, not stored)"]
    API -->|"search, code (cache and brake)"| OFF
  end

  UC -->|"sign in, sign up, reset, refresh"| API
  UC -.->|"Google / Apple page in the browser"| GW
  UC <-->|"search, barcode"| API
  Sync <-->|"push / pull"| API
  UC -->|"delete account"| API
  API -->|"delete user (admin key)"| Auth
  UC --> Notif
  UC --> Secure
```

| Part | What it does | When it is used |
| --- | --- | --- |
| Drift (SQLite) on the phone | Source of truth for the user's data on the device | Every read and write of the app |
| Secure storage | Keeps the auth session and the device key that ties sign-in links to this phone | App start, sign-in, refresh, sign-out |
| Sync engine | Sends local changes, fetches server changes | Start, change, resume, "Sync now" |
| Auth provider (Supabase Auth, chosen by `AUTH_PROVIDER` of the API) | Accounts, passwords, confirmation and reset emails, JWTs; called by the API only (the phone opens just the Google or Apple page) | Sign-up, sign-in, reset, session refresh |
| Redis | Rate limits (sign-in attempts, sync, Open Food Facts) and started sign-ins for 10 minutes | Behind the API |
| Go API | Sign-in and sessions (`/v1/auth/*`), product search and barcode (own and shared products from Postgres, Open Food Facts live), sync push/pull, account deletion | Whenever the app is online and needs it |
| Open Food Facts | Product catalogue; asked live by the API only, never stored on the server | Search by name (3 characters or more) and barcode lookups, through the API's cache and brake |
| Postgres | Server copy of the data and the product catalogue; the API's own `users` table (deleted accounts stay as tombstones) | Behind Auth and the API |
| Local notifications | Up to three daily reminders, no server involved | At the set times, rescheduled on changes |
| Device cache of Open Food Facts products | The products the API returned for this user, at most 10 000, kept for offline search and scan | Written on every online search and scan; read offline and when Open Food Facts does not answer |

On the hosted environment the backend is Supabase (database, Auth) and Cloud Run (API). Locally it is Docker
(`make up`, `make run-api`). Neither side depends on Supabase in code: the schema runs on any Postgres and the auth
provider is an adapter of the API picked by `AUTH_PROVIDER` (architecture AD19, AD22).

## 2. App start and where the user lands

```mermaid
flowchart TD
  A(["Open the app"]) --> B{"Build config present?<br/>API_BASE_URL"}
  B -->|"no"| E["Config error screen<br/>(developer only)"]
  B -->|"yes"| C["The auth gateway restores<br/>the session from secure storage"]
  C --> D["Router guard decides the screen"]

  D --> S1{"Auth status"}
  S1 -->|"loading"| Start["Start screen (spinner)"]
  S1 -->|"signed out"| Login["Login (Google / Apple icons) → Sign up (repeat password) / Forgot password"]
  S1 -->|"awaiting confirmation"| Check["Check your email"]
  S1 -->|"recovering password"| NewPw["Set new password"]
  S1 -->|"signed in"| G{"Goals"}

  G -->|"unknown or unavailable"| Start
  G -->|"missing"| Goals["Set the four daily goals<br/>(Diary is locked until saved)"]
  G -->|"saved"| Diary["Diary: today"]
```

- The guard runs again whenever the auth status or the goals status changes, so the right screen follows the state
  by itself (sign-in, sign-out, email link, goals saved).
- Links in confirmation and reset emails open the app through the deep link `io.github.makuchpatryk.leantracker://auth-callback`.
  The auth gateway exchanges the code through the API (`POST /v1/auth/exchange`) and the guard picks the screen. A link
  works once, for 10 minutes and only on the phone that asked for it; otherwise a short message says it failed and
  nothing else changes. A confirmation link opened later still confirms the account: the user signs in with the password.
- The access token is refreshed through the API when it ends within 30 seconds, one refresh at a time. Only a clear
  refusal signs the user out; when the API or the provider does not answer, the user stays signed in.
- If the goals cannot be loaded (for example a fresh install with no network), the Start screen shows
  "no connection" and a Retry button. Retry runs a sync, because the first pull brings the goals.

## 3. The user's path through the app

```mermaid
flowchart TD
  Open(["Open the app"]) --> Session{"Session?"}
  Session -->|"none"| SignUp["Sign up<br/>or sign in"]
  SignUp -->|"new account"| Mail["Confirmation email<br/>(click the link)"]
  Mail --> In
  SignUp -->|"existing account"| In["Signed in"]
  Session -->|"valid"| In

  In --> Goals{"Goals saved?"}
  Goals -->|"no"| Set["Set daily goals<br/>kcal, protein, fat, carbs"]
  Set --> Diary
  Goals -->|"yes"| Diary["Diary (bottom tabs:<br/>Diary, Summary, Settings)"]

  Diary --> Add["Add to a meal<br/>(the user's list, five by default)"]
  Diary --> Meal["Open a meal<br/>edit, delete, copy"]
  Diary --> Day["Change the day<br/>(older days may need a fetch)"]
  Add --> Entry["Entry saved on the device"]
  Entry --> Diary

  Diary --> Summary["Summary: last 7 days<br/>against the goals"]
  Diary --> Settings["Settings"]
  Settings --> EditGoals["Edit goals"]
  Settings --> Meals["Meals<br/>add, rename, reorder, delete"]
  Settings --> Rem["Reminders<br/>(up to 3 per day)"]
  Settings --> SyncNow["Sync now / sync status"]
  Settings --> SignOut["Sign out"]
  Settings --> Del["Delete account"]
```

## 4. Adding a product to the diary

Search and barcode ask the API and the device at the same time. The device answers first from favorites, recents and
own products (and, for a name search, the cache of Open Food Facts products): the list shows at once, with a progress
bar while the API has not answered, and the complete result replaces it. The API adds own, shared and live Open Food
Facts products; a result has at most 30 products. A user's own product always shows the values of the device, so an
edit that was not sent yet is not replaced by the older version from the server. Every Open Food Facts product the API returns
goes into the device cache, which serves the offline case and stands in when Open Food Facts does not answer.
Everything the user logs is copied into the entry as a snapshot of the product (name, values per 100, unit), so an
entry does not change when the product changes later.

```mermaid
flowchart TD
  A["Diary: add to a meal"] --> B{"How?"}
  B -->|"Search by name"| S["Search<br/>(at least 2 characters)"]
  B -->|"Scan a barcode"| Sc["Camera reads the code"]
  B -->|"Add product"| F["Form<br/>(save as a product, or only for this entry)"]

  S --> L1["On the device first:<br/>favorites, recents, own products"]
  L1 --> R1{"API reachable?"}
  R1 -->|"yes"| R2["Add own, shared and Open Food Facts<br/>results that are not already local;<br/>every Open Food Facts result is cached"]
  R1 -->|"no"| R3["Add the cached Open Food Facts products<br/>notice: online results are missing"]
  R2 --> R4{"Open Food Facts answered?"}
  R4 -->|"no (API flag)"| R5["Add the cached products<br/>notice: Open Food Facts results unavailable"]
  R4 -->|"yes"| Found
  R5 --> Found
  R3 --> Found

  Sc --> L2{"Barcode on the device?"}
  L2 -->|"yes"| Found
  L2 -->|"no"| A2{"API answer"}
  A2 -->|"found"| Found["Pick a product<br/>(own, shared, Open Food Facts)"]
  A2 -->|"not found, Open Food Facts answered"| NF["Own-product form<br/>with the barcode filled in"]
  A2 -->|"Open Food Facts did not answer"| R5b["Own and shared candidates + cache<br/>notice: Open Food Facts unavailable"]
  R5b --> Found
  A2 -->|"offline or failed"| OFF["Cached product of the barcode, if any<br/>else: lookup unavailable offline<br/>search local products or add your own"]

  Found --> Q["Quantity and unit"]
  Q --> Save
  NF --> Save
  F --> Save
  Save["Save the entry in Drift<br/>new id, snapshot, timestamp, pending = true"] --> Rec["Add to recents<br/>(unless typed by hand)"]
  Save --> Eng["Sync engine notices a pending change<br/>and pushes about 1 s later"]
```

Order of results (PRD FR-005): own, shared, Open Food Facts. When several products share a barcode, the user picks.

## 5. Synchronization

### What gets synced

Collections moved by sync: diary entries, meals (the user's list), own products, favorites, recents and goals. Each module that owns such rows
plugs a `SyncSource` into the generic `sync` module. Products from Open Food Facts are **not** synced: the server never
stores them, and the device cache of them (`off_products`) stays on each phone, is not shared between devices, and is
wiped with the other local data on sign-out and account deletion.

### When the engine runs

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Syncing: app start, resume, Sync now
  Idle --> Syncing: pending changes (about 1 s after the count changes)
  Syncing --> Idle: ok
  Syncing --> WaitingRetry: offline or failed
  WaitingRetry --> Syncing: backoff 2, 4, 8, 16, then 20 s
  WaitingRetry --> Idle: app goes to background
  Syncing --> Stopped: session over (401 to a request with a token) or account deleted
  Stopped --> [*]
```

- One cycle runs at a time. A request made meanwhile joins the running cycle.
- Retries run **only while the app is in the foreground**. Going to the background cancels the retry timer; coming back
  runs a full cycle.
- After a 401 to a request with a token the engine stops: nothing helps until the user signs in again. When the token has
  ended and cannot be refreshed now, the request goes without one and its 401 is retried like an offline call. After "account deleted" the local data is
  removed and nothing is retried.
- There is no background sync while the app is closed. Changes made offline go out the next time the app is open and
  online.

### One cycle: push, then pull

```mermaid
sequenceDiagram
  autonumber
  participant Eng as Sync engine
  participant DB as Drift (device)
  participant API as API
  participant PG as Postgres

  Eng->>DB: pending changes (up to 500 per batch)
  Eng->>API: POST /v1/sync/push (batch)
  API->>PG: one transaction per user (advisory lock)
  Note over API,PG: each record: validate, clamp timestamps to server time,<br/>last writer wins by updated_at, refused record rolls back alone
  API-->>Eng: rejected records and server versions
  Eng->>DB: accepted: mark synced<br/>refused: drop, or replace with the server version
  Note over Eng: a failed push stops the cycle, the pull would fail the same way
  Eng->>API: GET /v1/sync/pull (pages)
  API->>PG: changes since the last pull
  API-->>Eng: changed rows
  Eng->>DB: apply remote rows, save lastSyncAt
```

### Conflicts

Last writer wins on the **whole record**: the later `updated_at` wins, deletions included. A later edit brings back a
record deleted earlier. When the server keeps its own version (it lost the comparison, or it clamped a timestamp that
was in the future), it sends that version back and the phone replaces its row.

### First sync on a new device

```mermaid
flowchart TD
  A["Signed in on a device with no data"] --> B["First pull:<br/>last 7 days of entries + all other data"]
  B --> C["Goals arrive, Start screen leaves"]
  C --> D["Backfill while the app is open:<br/>30 days at a time, newest batch first"]
  D --> E{"Older entries on the server?"}
  E -->|"yes"| D
  E -->|"no"| F["History complete"]
```

- A device updated from the version before sync asks for everything with no date window, after its own history was pushed.
- The backfill continues from where it stopped the next time the app is open.
- Opening an old day that is not on the device fetches it on demand (see offline rules below).

## 6. Offline behavior

| Feature | Without a network |
| --- | --- |
| Add, edit, delete, copy entries | Works. Saved in Drift and marked pending. Sent on the next successful cycle. |
| Diary for recent days | Works from the device. |
| Diary for an old day not on the device | Shows a message instead of rows and sums. A partial total would be wrong. |
| Summary (last 7 days) | Works if all 7 days are on the device. Otherwise a message replaces the chart. |
| Search by name | Local results and the cached Open Food Facts products (favorites, recents, own products, cache) with a notice that online results are missing. |
| Barcode scan | Works if the product is on the device or in the Open Food Facts cache. Otherwise "lookup unavailable": search local products or add your own. |
| Own products, favorites, recents | Work. They are synced later. |
| Delete a meal | Needs the whole history on the phone, because all entries of the meal move to the meal the user picks. A phone that has it deletes at once; a new phone fetches the rest first and refuses (nothing changes) when that fails. |
| Open Food Facts cache | Written by online searches and scans; the oldest entries go first when it holds more than 10 000 (logged products and live favorites and recents stay). Wiped on sign-out and account deletion. |
| Goals | Read from the local cache. A fresh install with no goals and no network shows "no connection" and Retry. |
| Reminders | Work. They are local notifications. |
| Sign-in, sign-up, password reset | Need the network and the API. A stored session restores at start and stays when it cannot be refreshed. |
| Delete account | Needs the network. On any failure the local data stays, so the user can try again. |
| Sync status | Badge shows the pending count. After a failure the engine retries with backoff while the app is open. |

## 7. Sign-out and account deletion

```mermaid
flowchart TD
  subgraph SO["Manual sign-out"]
    direction TB
    S1["Tap Sign out"] --> S2["Try to sync now"]
    S2 --> S3{"Unsent changes left?"}
    S3 -->|"yes"| S4["Warning dialog<br/>about unsent changes"]
    S3 -->|"no"| S5
    S4 -->|"confirm"| S5["Wipe all local rows of the user<br/>and the sync state (one transaction)"]
    S5 --> S6["Signed out on the phone at once,<br/>the API ends the session in the background<br/>signing in again works like a new device"]
  end

  subgraph DA["Delete account"]
    direction TB
    D1["Tap Delete account"] --> D2["Re-authenticate<br/>(password or the provider used)"]
    D2 -->|"failed or cancelled"| D3["Stay signed in, nothing deleted"]
    D2 -->|"ok: new session through the API"| D4["DELETE /v1/account"]
    D4 -->|"offline or failed"| D3
    D4 -->|"deleted"| D5["Server deleted the data, marked the account deleted<br/>and deleted the user at the auth provider"]
    D5 --> D6["Only now: wipe local data and sign out"]
  end
```

## 8. What happens when

| Moment | What runs |
| --- | --- |
| App start | Config check, session restore, router guard, sync engine starts and runs a full cycle, reminders are rescheduled |
| Change on the device | Drift write, pending count changes, push about 1 s later |
| App returns to the foreground | Full sync cycle, reminders rescheduled (also picks up a permission or time zone change) |
| App goes to the background | Retry timer cancelled, no sync until it comes back |
| Failed cycle (offline, server error) | Retry after 2, 4, 8, 16, then 20 s, only in the foreground |
| 401 from the API to a request with a token | Engine stops, user must sign in again |
| Access token ends within 30 s | `POST /v1/auth/refresh`, one at a time. Refused: signed out. No answer: the session stays, sync retries with backoff |
| 401 `ACCOUNT_DELETED` from any API call | The account was deleted on another device: the API's user middleware refuses every route but `DELETE /v1/account`. The phone first calls `DELETE /v1/account` once, best effort: it finishes a deletion that stopped after the rows were gone but before the user was deleted at the auth provider (502 `ACCOUNT_DELETE_FAILED`), and answers as deleted for an account deleted in full. Then, whatever it answered, the phone wipes its local data, cancels the reminders and signs out, without a dialog; a deletion still not finished is tried again at the next sign-in (FR-016) |
| "Sync now" in Settings | Full cycle, joins a running one |
| Reminder time | Local notification from the system, no app or server code runs |
| Sign-up | `POST /v1/auth/sign-up`; the auth provider sends the confirmation email, the app waits on the check-email screen. The API's own `users` row appears with the first authenticated request, not here |
| Google or Apple | `POST /v1/auth/oauth/start` returns the page to open; the link that comes back is exchanged with `POST /v1/auth/exchange` |
| Too many password attempts | 10 per account or 50 per address in 15 minutes: 429, the app shows the general error |
| Search or barcode request | Device first, then `GET /v1/products/search` or `GET /v1/products/barcode/{code}` |

## 9. Where to look in the code

| Topic | Place |
| --- | --- |
| Start and config | `apps/mobile/lib/app/bootstrap.dart`, `config.dart` |
| Screen rules after auth and goals | `apps/mobile/lib/app/route_guard.dart`, `router.dart` |
| Sync engine, cycle, backoff | `apps/mobile/lib/sync/application/` (`sync_engine.dart`, `run_sync_cycle.dart`), `sync/domain/backoff.dart` |
| First pull and backfill | `apps/mobile/lib/sync/application/initial_pull.dart`, `backfill_history.dart`, `sync/domain/history.dart` |
| Barcode and search | `apps/mobile/lib/products/application/lookup_barcode.dart`, `search_products.dart` |
| Add an entry | `apps/mobile/lib/diary/application/add_entry.dart` |
| Reminders | `apps/mobile/lib/reminders/application/reschedule_reminders.dart` |
| Sign-out and account deletion | `apps/mobile/lib/sync/application/sign_out.dart`, `account/application/delete_account.dart` |
| Server sync rules | `apps/api/internal/sync/internal/application/push.go`, `domain/lww.go` |
| API wiring | `apps/api/cmd/api/main.go`, `apps/api/internal/platform/httpapi/router.go` |
| Users and deleted accounts (API) | `apps/api/internal/platform/userregistry/`, `apps/api/db/migrations/0000_users.sql` |
| Session and sign-in links (phone) | `apps/mobile/lib/auth/infrastructure/api_auth_gateway.dart`, `auth_callback.dart` |
| Sign-in (API) | `apps/api/internal/auth/` |
| Auth provider adapters (API) | `apps/api/internal/auth/internal/infrastructure/gotrue/`, `apps/api/internal/account/internal/infrastructure/auth_admin.go` |
