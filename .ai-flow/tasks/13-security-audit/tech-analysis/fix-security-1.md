# Fix: 13-security-audit
Source: security SEC1, SEC2, SEC3, SEC4, SEC5

## Goal
Zamknąć SEC1-SEC5 z raportu bezpieczeństwa: limit danych i częstotliwości sync, budżet Open Food Facts per użytkownik, świeże logowanie przed usunięciem konta, przypięte akcje GitHub i skan zależności.

## Approach
- **[decision]** Wspólny Redis (Upstash, plan darmowy wystarcza) dla liczników: limit push na użytkownika i budżet OFF per użytkownik. Push przy awarii Redis odrzucany 503 (fail closed); OFF przy awarii pomijany z `off_unavailable = true`. Rejected: licznik w Postgres (mniej nowych usług, ale gorzej się skaluje), licznik w pamięci (wymaga `--max-instances 1` także dla limitów per użytkownik), Memorystore (stały koszt rzędu dziesiątek USD plus VPC connector). (Q10, Q11, Q12, Q13)
- **[decision]** Limit danych per użytkownik liczony w transakcji push, pod istniejącym advisory lock. Przekroczenie odrzuca cały push 409 `QUOTA_EXCEEDED`, żeby telefon nie kasował lokalnych wierszy. Limity: wpisy 10 000, własne produkty 2 000, ulubione 2 000, posiłki 100, liczone razem z tombstone'ami. (Q9, Q2)
- **[decision]** Limit push 20/min na użytkownika w Redis, przekroczenie 429 `RATE_LIMITED`. Pull i pobieranie wpisów bez limitu. (Q1, Q10)
- **[decision]** Świeże logowanie przed `DELETE /v1/account`: serwer czyta `auth_time` z tokena, a gdy go brak, najnowszy `amr[].timestamp`. Okno 10 min, poza nim 403 `REAUTH_REQUIRED`. Brak obu wartości to odmowa. Konto już oznaczone jako usunięte przechodzi bez tego warunku. (Q4, Q7)
- **[decision]** Budżet OFF per użytkownik: wyszukiwania 15/min, kody 30/min; globalny hamulec wyszukiwań podniesiony z 8 do 30/min, bo przy 8/min jeden użytkownik zajmuje cały budżet. (Q14, Q3)
- **[decision]** Aplikacja bez zmian logiki; zmienia się tylko kontrakt i kod generowany. (Q6)
- **[decision]** Zależności: `govulncheck` (Go) i `osv-scanner` (pubspec.lock) jako `make vuln`, job `vuln` w CI, `dependabot.yml` dla gomod, pub, github-actions i docker. Akcje przypięte do pełnego SHA. (Q5)
- **[fit]** Limiter to port `RateLimiter` w `platform/ratelimit` z adapterem Redis. `sync` i `products` deklarują własne małe interfejsy (AD3), a `cmd/api` składa adapter. Reguły limitów zostają w `domain`/`application`, adapter tylko liczy. Zgodne z `architecture.md`.
- **[docs to update]** `architecture.md` AD13 (limit OFF per użytkownik, globalny hamulec 30/min, Redis) i AD16 (limity push). `deploy.md`: sekret `REDIS_URL`, tabela sekretów, sekcja Open Food Facts, job `vuln`, wymóg `auth_time`/`amr` w "Changing the auth provider". `privacy-policy.md` "Who processes the data": Upstash przechowuje identyfikator użytkownika i liczniki, region UE. `prd.md` §15: limity OFF.

## Steps
1. [x] Dodać klienta Redis do `apps/api/go.mod`. W `internal/platform/ratelimit` napisać adapter `Limiter` z `Allow(ctx, key, limit, window) (bool, error)`: okno stałe, `INCR` i `EXPIRE` przy pierwszym wejściu. Błąd sieci zwracany jako błąd, nie jako odmowa. (SEC1, SEC2)
2. [x] `platform/config`: `REDIS_URL` wymagany, schemat `rediss://` lub `redis://`; błąd nazywa zmienną, nie wartość. `.env.example` z pustym wpisem. `deploy-api.yml`: sekret `REDIS_URL` w env kroku deploy i na liście `jq`. (SEC1, SEC2)
3. [x] `compose.yaml`: usługa Redis, port tylko na `127.0.0.1`, zmienna w `.env.example`. Testy Go z bazą (`test-go-db`) korzystają z tej usługi. (SEC1, SEC2)
4. [x] `apps/api/openapi.yaml`: w `Error.code` dodać `QUOTA_EXCEEDED`, `RATE_LIMITED`, `REAUTH_REQUIRED`, `SERVICE_UNAVAILABLE`. Push: odpowiedzi 409, 429, 503. `DELETE /v1/account`: 403. Potem `make gen` i `make sync-contract` (kopia w `apps/mobile/openapi.yaml`), `make check-contract`. (SEC1, SEC2, SEC3)
5. [x] `kernel/limits` (API i mobile `lib/kernel/limits`): `SyncEntriesMax = 10000`, `SyncOwnProductsMax = 2000`, `SyncFavoritesMax = 2000`, `SyncMealsMax = 100`, `SyncPushPerMinute = 20`. Test AD6 porównuje wartości z kontraktem. (SEC1)
6. [x] Interfejs `sync.Store` dostaje `Count(ctx, q, userID) (int, error)`: `count(*)` wszystkich wierszy użytkownika, tombstone'y wliczone. Implementacje: diary (entries, meals), products (own, favorites). Recents pomijane, bo są przycinane do 20. (SEC1)
7. [x] `sync/internal/application/push.go`: w transakcji, po locku, dla każdej kolekcji liczy nowe klucze (nieznane w `Stored`) i sprawdza `count + nowe > limit`. Przekroczenie zwraca `ErrQuotaExceeded`; transport mapuje na 409 `QUOTA_EXCEEDED`, transakcja wycofana w całości. (SEC1)
8. [x] Transport `SyncPush`: przed use case `Limiter.Allow("push:"+userID, 20, time.Minute)`. `false` daje 429 `RATE_LIMITED`, błąd Redis daje 503 `SERVICE_UNAVAILABLE` (Q11). Pull i entries bez limitu. (SEC1)
9. [x] `platform/jwtauth`: `Verify` zwraca `Claims{UserID, AuthTime}`. `AuthTime` z `auth_time`, a gdy brak, z najnowszego `amr[].timestamp`. `TokenVerifier` i `httpapi`/`userregistry` dostosowane do nowego wyniku. Unit testy: `auth_time`, sam `amr`, brak obu. (SEC3)
10. [x] `account` transport i use case: przed `DeleteAll` sprawdzić `now - AuthTime <= 10 min`, inaczej 403 `REAUTH_REQUIRED`. Brak czasu to odmowa. Gdy konto już oznaczone jako usunięte, warunek pomijany (wywołanie dokańcza usuwanie). Unit testy okna i ścieżki dokończenia. (SEC3)
11. [x] Mobile: `make gen-dart` po zmianie kontraktu, bez zmian logiki (Q6). Lint i testy Dart zielone. (SEC1, SEC3)
12. [x] `products/infrastructure/off_guard.go`: budżet per użytkownik przez `Limiter`: `off-search:<user>` 15/min, `off-code:<user>` 30/min. Poza budżetem albo przy błędzie Redis OFF pomijany, odpowiedź 200 z `off_unavailable = true` i własnymi wynikami. Globalny hamulec wyszukiwań 8 -> 30/min. Port `OFFCatalog` dostaje `userID`. Unit testy: budżet jednego użytkownika nie blokuje drugiego, błąd Redis daje `off_unavailable`. (SEC2)
13. [x] Przypiąć każde `uses:` w `.github/workflows/*.yml` do pełnego SHA commita z komentarzem wersji. SHA wykonawca bierze z oficjalnego repo akcji, nie z pamięci. (SEC4)
14. [x] Dodać `.github/dependabot.yml`: ekosystemy `gomod` (apps/api), `pub` (apps/mobile), `github-actions`, `docker` (apps/api), harmonogram tygodniowy. (SEC5)
15. [x] `Makefile`, cel `vuln`: `govulncheck ./...` w przypiętym obrazie Go i `osv-scanner` na `apps/mobile/pubspec.lock` w przypiętym obrazie. Job `vuln` w `ci.yml` wywołuje `make vuln`. (SEC5)
16. [x] Dokumenty z sekcji "docs to update" w `Approach`, w tej samej zmianie co kod.

## Edge cases and risks
- Upstash niedostępny przy push -> 503, telefon trzyma wiersze pending i ponawia z backoffem. (Q11)
- Upstash niedostępny przy wyszukiwaniu -> wyniki własne i współdzielone, `off_unavailable = true`. (Q13)
- Limit wierszy przy zmianie wiersza, nie wstawieniu nowego: policzony tylko nowe klucze, więc edycja przy pełnym limicie przechodzi. -> step 7.
- **[risk]** Globalny hamulec OFF 30/min i budżet 15/min to więcej ruchu do Open Food Facts. Limity OFF nie są sprawdzone, trzeba je zobaczyć przed wdrożeniem. (Q14)
- **[risk]** Przy `--max-instances 1` globalny hamulec OFF i cache nadal są w pamięci. Skalowanie API ponad jedną instancję wymaga przeniesienia ich do Redis (osobne zadanie).
- **[risk]** Koszt Upstash przy ataku: 20 push/min na konto to ok. $5 miesięcznie w PAYG. Ustawić budżet miesięczny w panelu, aby koszt był z góry ograniczony.
- **[risk]** Zmiana `TokenVerifier` dotyka wszystkich tras. Najpierw testy jednostkowe jwtauth, potem reszta.
- **[risk]** Dependabot i akcje przypięte do SHA zwiększą liczbę PR-ów aktualizacyjnych. Zaakceptowane, bo to cel SEC4 i SEC5.

## Tests
- Unit `platform/ratelimit`: okno, reset okna, błąd Redis -> błąd (step 1).
- Unit `jwtauth`: `auth_time`, `amr`, brak obu, token bez czasu odrzucony w `DELETE` (steps 9-10).
- Unit `account`: okno 10 min, ścieżka dokończenia konta już usuniętego (step 10).
- Unit `products`: budżet per użytkownik, izolacja między użytkownikami, `off_unavailable` przy błędzie Redis (step 12).
- AD6: limity w `kernel/limits` zgodne z kontraktem API i aplikacją (step 5).
- Go DB (`test-go-db`, z Redis z compose): push na granicy limitu, push ponad limit odrzucony w całości, tombstone'y liczone (steps 6-7).
- Dla etapu `test`: `make vuln` i pełny `make test-go-db` jako ciężkie sprawdzenia; wykonuje użytkownik.

## Done when
- Wszystkie kroki 1-16 zaznaczone, a `make lint`, `make test-fast`, `make test-go-db` i `make check-contract` przechodzą.
- `make vuln` uruchomiony w CI i zielony.
- Każdy z SEC1-SEC5 ma co najmniej jeden zaznaczony krok.
- User action: założyć bazę Upstash w regionie UE i ustawić budżet miesięczny w panelu (PAYG).
- User action: dodać sekret `REDIS_URL` w GitHub Secrets przed następnym Deploy API.
- User action: sprawdzić limity Open Food Facts i uzgodnić z nimi wartości z kroku 12 przed wdrożeniem.
