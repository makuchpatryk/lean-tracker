# M8 - lokalizacja, dostępność, dystrybucja

## Goal
Dostarczyć w repo wszystko, co nie wymaga kont: skan sekretów w CI, ręczne workflowy wdrożenia API i buildów mobilnych, przegląd i poprawki a11y/l10n z testami, filtr importu OFF, skrypty pomiaru NFR, politykę prywatności i instrukcję dla właściciela. Kroki wymagające kont czekają na właściciela.

## Approach
- **[decision]** Skan sekretów: `gitleaks` w przypiętym obrazie Docker, `make secret-scan`, osobny job w `ci.yml` z `fetch-depth: 0` (cała historia), wyjątki jawnie w `.gitleaks.toml`. - lokalnie i w CI to samo narzędzie, jak reszta toolchainu. Rejected: gitleaks-action, trufflehog. (Q1)
- **[decision]** Migracje hostowane: skrypt psql z tabelą `schema_migrations`, pomija zastosowane pliki z `apps/api/db/migrations`, `ON_ERROR_STOP`, uruchamiany z workflow i z `make`. Rejected: Supabase CLI `db push`, zmiana nazw na timestamp. (Q2)
- **[deviation]** PRD §18.2 mówi o Supabase CLI do migracji - zastosowany runner psql, bo pliki `NNNN_*.sql` nie pasują do formatu CLI i nie da się ich powtórzyć. PRD do poprawienia. (Q2)
- **[decision]** Uwierzytelnienie do GCP: klucz JSON konta serwisowego w GitHub Secrets, role tylko Cloud Run + push obrazu, zgodnie z PRD. Rejected: Workload Identity Federation. (Q3)
- **[decision]** Buildy mobilne bez Fastlane: Android `flutter build appbundle` + akcja uploadu do Google Play internal (klucz konta serwisowego Play), iOS na runnerze macOS `flutter build ipa` z certyfikatem `.p12` i profilem z Secrets i uploadem kluczem API App Store Connect; build-number = `github.run_number`. Rejected: Fastlane. (Q4)
- **[decision]** Polityka prywatności: `docs/privacy-policy.md`, sekcje PL i EN, opis zbieranych danych; właściciel publikuje (np. GitHub Pages) i podaje URL w sklepach. Rejected: strona HTML, tylko EN. (Q5)
- **[decision]** A11y/l10n: wspólny harness widget testów (tag `widget`) przechodzi po wszystkich ekranach w PL i EN, motyw jasny i ciemny, `TextScaler.linear(2.0)`; asercje: brak overflow, `meetsGuideline` (labeledTapTarget, textContrast, androidTapTarget). Poprawki w ekranach tam, gdzie test pada. Rejected: golden tests. (Q6)
- **[decision]** NFR: zapis lokalny ≤ 300 ms jako test Flutter z asercją czasu; skan ≤ 4 s p95 i zimny start API ≤ 3 s jako skrypty `make` w Dockerze na hostowanym API; wyniki wpisuje właściciel w `deploy.md`. Rejected: tylko ręcznie. (Q7)
- **[decision]** Import OFF: `offsync` dostaje opcjonalną flagę `--country` (np. `pl`) z testem; właściciel mierzy rozmiar pełnego i PL importu na lokalnym Postgresie (`pg_total_relation_size` z indeksami) i decyduje wobec limitu 500 MB. Rejected: filtr dopiero po przekroczeniu, brak filtra. (Q8)
- **[fit]** Moduły API/mobile zachowują granice (AD3/AD13): zmiana w `offsync` tylko w module `products` i jego `cmd/offsync`; CI/deploy poza kodem aplikacji, w `.github/workflows`, `Makefile` i `scripts/`; a11y poprawki w warstwie `presentation`/`ui`. (Q6, Q8)
- **[trade-off]** Deploy i migracje w jednym workflow `needs`: testy -> migracje -> build -> push -> deploy; migracje przed API i wstecznie kompatybilne, bez automatycznego cofania bazy. (analysis.md: Q7)
- **[docs to update]** `.ai-flow/docs/deploy.md` (nowy: środowisko `test`, kroki wydania, nazwy sekretów, rollback, instrukcja kont dla właściciela), `architecture.md` (sekcja CI/deploy, narzędzia: gitleaks, runner migracji), `prd.md` §18.2 (runner psql zamiast Supabase CLI), `CLAUDE.md`/README jeśli wspominają o CI. (Q2)

## Steps
1. [x] Skan sekretów: dodać `GITLEAKS_IMAGE` i target `secret-scan` w `Makefile` (pełna historia, `--redact`), `.gitleaks.toml` z jawną listą wyjątków (klucz anon, placeholdery dev z `compose.yaml`), job `secrets` w `.github/workflows/ci.yml` z `fetch-depth: 0`. Uruchomić lokalnie; fałszywe alarmy → wyjątki, prawdziwy sekret → zapisać w `deploy.md` jako rotacja do wykonania przez właściciela.
2. [x] Runner migracji: `scripts/migrate-remote.sh` (psql, `schema_migrations(name, applied_at)`, kolejność rosnąca, pomija zastosowane, `ON_ERROR_STOP`, transakcja na plik, `DATABASE_URL` z env) + target `make db-migrate-remote`. Test na lokalnym Postgresie: pusta baza, powtórne uruchomienie, nowa migracja.
3. [x] Workflow `.github/workflows/deploy-api.yml` (`workflow_dispatch`, tylko `main`, input `image_tag` do rollbacku): job `test` (`make test`, `make db-migrate test-go-db`) → `migrate` (runner z kroku 2, `DATABASE_URL` poolera z Secrets) → `build-push` (obraz z `apps/api/Dockerfile` do Artifact Registry, tag = SHA) → `deploy` (Cloud Run: `--allow-unauthenticated`, min-instances 0, region z GitHub Variable, env z Secrets: `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL`, `DATABASE_URL`, `SUPABASE_JWKS_URL`; sekrety poza logami). Każdy job `needs` poprzedniego; z `image_tag` pomija migracje i build, wdraża podany obraz.
4. [x] `offsync --country`: opcjonalna flaga w `apps/api/cmd/offsync` i filtr w module `products` (import tylko produktów z danego kraju), test jednostkowy filtra, aktualizacja komentarza usage; bez flagi zachowanie bez zmian.
5. [x] Mobile Android: `build.gradle.kts` czyta podpis release z `key.properties`/zmiennych środowiskowych (usunąć podpis debug dla release), `.gitignore` już pokrywa keystore. Workflow `.github/workflows/build-mobile.yml` (`workflow_dispatch`): job `android` (appbundle z `--dart-define` `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `API_BASE_URL` z Secrets/Variables, `--build-number=${{ github.run_number }}`, upload do Google Play internal) i job `ios` (runner macOS, import certyfikatu i profilu do tymczasowego keychaina, `flutter build ipa` z `ExportOptions.plist`, upload kluczem API App Store Connect do TestFlight). Oba joby najpierw kończą się błędem, gdy `applicationId`/bundle id zawiera `example`.
6. [x] iOS: dodać `apps/mobile/ios/ExportOptions.plist` (method `app-store`, team i profil z env), sprawdzić `Info.plist` pod kątem tekstów uprawnień (kamera, powiadomienia) w PL i EN (`InfoPlist.strings`), jeśli brakuje.
7. [ ] Identyfikator aplikacji: po podaniu przez właściciela zamienić placeholder `io.github.example.leantracker` w `build.gradle.kts` (namespace i applicationId), `project.pbxproj` (6 miejsc), `compose.yaml` (`GOTRUE_SITE_URL`, allow list) i w deep-linku `AndroidManifest.xml`/`Info.plist`; do tego czasu krok blokuje build do kanałów (guard z kroku 5).
8. [x] Harness a11y/l10n w `apps/mobile/test/support/` (np. `a11y_harness.dart`): pompuje ekran w locale PL/EN, motyw jasny/ciemny, `TextScaler.linear(2.0)`; asercje: brak wyjątków overflow, `labeledTapTargetGuideline`, `androidTapTargetGuideline`, `textContrastGuideline`. Test na każdy ekran (logowanie, cele, dziennik, dodaj wpis, skaner, ilość, własny produkt, szczegóły posiłku, kopiuj posiłek, tydzień, ustawienia, usuwanie konta, przypomnienia, ulubione/ostatnie) w `apps/mobile/test/<moduł>/presentation/`, tag `widget`.
9. [x] Poprawki z kroku 8 w `apps/mobile/lib/**/presentation` i `lib/ui`: brakujące `Semantics`/tooltipy, układy odporne na 200% (przewijanie, `Flexible`/`Wrap`, bez stałych wysokości), kolory o kontraście ≥ 4.5:1 w obu motywach, brakujące klucze w `app_pl.arb`/`app_en.arb` (`flutter gen-l10n`), zakodowane na sztywno teksty przenieść do ARB. Dodać test: każdy klucz ARB istnieje w obu językach i locale inne niż PL/EN daje EN; test motywu ciemnego/jasnego wg systemu (FR-017).
10. [x] Test NFR-002: test Flutter zapisu wpisu do lokalnej bazy z asercją ≤ 300 ms (p95 po serii powtórzeń) w `apps/mobile/test/diary/`.
11. [x] Skrypty pomiarowe: `scripts/load-barcode.sh` + target `make load-barcode` (obraz Docker z `hey`/`k6`, `API_BASE_URL`, token testowy z env, wynik p95 dla `/v1/products/barcode/{code}`) i `scripts/cold-start.sh` + `make cold-start` (czas pierwszego żądania `/health` po scale-to-zero).
12. [x] Polityka prywatności: `docs/privacy-policy.md` (PL i EN): jakie dane (e-mail/konto, cele, wpisy dziennika, ustawienia, przypomnienia lokalnie), gdzie (Supabase, Cloud Run), usunięcie konta (FR-016), kontakt właściciela jako placeholder do uzupełnienia.
13. [x] Dokumentacja: napisać `.ai-flow/docs/deploy.md` (środowisko `test`, kroki wdrożenia i rollbacku, lista sekretów i zmiennych, kolejność kont: Supabase + Google/Apple login i redirect URL, Google Cloud/Artifact Registry/Cloud Run, Apple Developer/TestFlight i polityka, Google Play internal, jak mierzyć rozmiar OFF i uruchomić `offsync`, jak wpisać wyniki NFR, tabela do wyników), zaktualizować `architecture.md` (CI/deploy, gitleaks, runner migracji), `prd.md` §18.2 (odstępstwo Q2) i `.ai-flow/INDEX.md`, jeśli trzeba.

## Edge cases and risks
- Runner GitHub ma tylko IPv4, a bezpośrednie połączenie z Supabase Free to IPv6 -> `DATABASE_URL` w workflow i `deploy.md` to URL poolera (session mode). (Q9)
- Migracja przechodzi, a deploy pada -> baza nowsza niż API; następne kroki nie startują, poprzednie API działa na zgodnym schemacie, rollback przez workflow z `image_tag`. (Q9, analysis.md: Q7)
- Runner migracji uruchomiony dwukrotnie lub równolegle -> tabela `schema_migrations` pomija zastosowane pliki; workflow ma `concurrency` na grupie deploy. (Q2)
- Zastosowanego pliku migracji nie wolno edytować; runner zapisuje nazwę, nie sumę kontrolną. (Q2)
- Identyfikator aplikacji nadal placeholder -> oba joby buildu mobilnego kończą się błędem przed buildem. (Q9, analysis.md: Q5)
- Brak kont/sekretów w trakcie M8 -> workflowy są gotowe, ale nie uruchomione; zadanie zamyka się dopiero po działającym wdrożeniu i uploadach. (analysis.md: Q6)
- Skan sekretów znajduje coś w historii -> fałszywy alarm trafia do `.gitleaks.toml` z komentarzem, prawdziwy sekret rotuje właściciel przed zamknięciem. (analysis.md: Q10)
- Pomiar NFR nie spełnia progu -> poprawka albo wpis akceptacji właściciela w PRD. (analysis.md: Q9)
- Flaga `--country` odfiltrowuje produkty bez pola kraju -> opis w usage i w `deploy.md`; import bez flagi bez zmian. (Q8)
- **[risk]** Supabase Free usypia projekt po 7 dniach bez ruchu -> opis w `deploy.md`, wznowienie ręcznie. (Q9)
- **[risk]** Runner macOS jest wolny i droższy w minutach GitHub -> workflow ręczny, iOS osobnym jobem, cache pub. (Q9)
- **[risk]** Pusta hostowana baza produktów bez importu -> import i decyzja o rozmiarze to krok właściciela, pomiar przed importem. (analysis.md: Q8)
- **[risk]** Recenzja Apple dla testerów zewnętrznych i polityka mogą opóźnić iOS -> polityka gotowa w repo, zgłoszenie robi właściciel. (analysis.md: Q11)
- **[risk]** Odstępstwo od PRD (runner psql zamiast Supabase CLI) -> PRD §18.2 poprawiony w kroku 13. (Q2)

## Tests
- Test `make secret-scan` przechodzi na repo z wyjątkami - covers step 1.
- Test runnera migracji na lokalnym Postgresie (pusta baza, powtórka, nowa migracja) w `scripts/` lub `make` target sprawdzany w jobie `test-db` - covers step 2.
- Test jednostkowy filtra `--country` w `apps/api/internal/products/...` i `apps/api/cmd/offsync/main_test.go` - covers step 4.
- Widget testy a11y/l10n dla wszystkich ekranów w `apps/mobile/test/<moduł>/presentation/` (PL/EN, jasny/ciemny, 200%) - covers steps 8, 9.
- Testy kompletności ARB i locale fallback, test motywu z systemu w `apps/mobile/test/app/` - covers step 9.
- Test czasu zapisu lokalnego ≤ 300 ms w `apps/mobile/test/diary/` - covers step 10.
- For the `test` stage: uruchomienie obu workflowów na prawdziwych kontach, `make load-barcode` p95 ≤ 4 s, `make cold-start` ≤ 3 s, pomiar na fizycznym urządzeniu, sprawdzenie skanu sekretów na całej historii, build appbundle/ipa.

## Done when
- `make secret-scan` i job CI przechodzą na całej historii, a skan blokuje merge.
- `make check` i `make db-migrate test-go-db` przechodzą, w tym nowe testy a11y/l10n i `--country`.
- Workflowy `deploy-api.yml` i `build-mobile.yml` istnieją, mają kolejność kroków z PRD i guard identyfikatora.
- `docs/privacy-policy.md`, `.ai-flow/docs/deploy.md`, `architecture.md` i `prd.md` §18.2 zaktualizowane.
- User action: podać prawdziwy identyfikator aplikacji przed pierwszym buildem (krok 7).
- User action: założyć konta i zasoby wg `deploy.md` (Supabase z Google/Apple login, Google Cloud, Apple Developer, Google Play) i wpisać sekrety do GitHub Secrets.
- User action: uruchomić workflow wdrożenia API i buildów mobilnych, zmierzyć rozmiar OFF i zaimportować dane (pełne albo `--country`) po decyzji o limicie 500 MB.
- User action: opublikować politykę prywatności, zgłosić testerów zewnętrznych w TestFlight i zaprosić znajomych.
- User action: zmierzyć NFR (`make load-barcode`, `make cold-start`, zapis na urządzeniu), a niespełnione progi poprawić albo zaakceptować w PRD; zrotować prawdziwy sekret, jeśli skan go znajdzie.
