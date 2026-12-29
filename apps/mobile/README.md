# lean_tracker

Lean Tracker mobile app (Android and iOS).

## Run

```sh
make -C .. mobile-env                 # writes env/local.json (git-ignored) from the root .env; or copy env/example.json and fill it by hand
flutter run --dart-define-from-file=env/local.json
```

The only key is `API_BASE_URL`; without it the app shows a developer-only configuration screen. On the Android emulator use `10.0.2.2` instead of `127.0.0.1`. The app signs in through the API (`make up` and `make run-api` in the repo root) and holds no key of the auth provider. The local stack catches the emails in Mailpit on `:8025`.

Tools run in Docker through the root `Makefile`: `make lint`, `make test`, `make gen-dart`.
