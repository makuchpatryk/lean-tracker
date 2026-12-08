issue: #9 https://github.com/makuchpatryk/lean-tracker/issues/9

| Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- |
| 2026-12-08 13:30 | tech-analysis | docs missing: deploy.md | kontynuuj bez niego |
| 2026-12-08 13:34 | tech-analysis | repo scan done, summary confirmed | |
| 2026-12-08 13:35 | tech-analysis | stopped: conflict with analysis (Decisions: "Do bazy trafiają wszystkie produkty z OFF, które mają kcal" (Q8, Q15) + produkty bez kcal w raporcie (Q12) vs PRD §4/§9/D-4 Supabase Free 500 MB i budżet D-3) | pełny import OFF (~3-4 mln produktów, szacunkowo ≥1 GB razem z indeksem wyszukiwania po nazwie) nie mieści się w Supabase Free; Pro 25 USD/mies. przekracza budżet 50 PLN/mies. |
| 2026-12-08 13:40 | tech-analysis | resumed | |
| 2026-12-08 13:41 | tech-analysis | conflict with analysis kept as is: plan with full OFF import, cost and limit as risk and user action | |
| 2026-12-08 13:45 | tech-analysis | Q1: Jak wykonywany jest ręczny sync OFF do naszej bazy Postgres? | Komenda Go w apps/api/cmd/offsync (Recommended) |
| 2026-12-08 13:47 | tech-analysis | Q2: Gdzie w schemacie leżą produkty z OFF? | Jedna tabela products (Recommended) |
| 2026-12-08 13:50 | tech-analysis | Q3: Jak indeksować wyszukiwanie po nazwie? | pg_trgm GIN na name (Recommended) |
| 2026-12-08 13:53 | tech-analysis | Q4: Które produkty są przechowywane lokalnie w Drift na urządzeniu? | Ulubione, ostatnie i własne (Recommended) |
| 2026-12-08 13:54 | tech-analysis | report: issue created, planning conflict option | https://github.com/makuchpatryk/ai-flow/issues/28 |
| 2026-12-08 13:56 | tech-analysis | Q5: Produkt znika z Open Food Facts przy kolejnym syncu. Co robi sync z jego wierszem? | Soft delete przez deleted_at (Recommended) |
| 2026-12-08 14:00 | tech-analysis | Q6: Autor poprawi jedno pole produktu z OFF. Przy ponownym syncu OFF zmieni inne pole. Jak ochrona poprawek ma działać? | Per pole (Recommended) |
| 2026-12-08 14:03 | tech-analysis | Q7: Sync OFF pada w połowie. Co z tym robi? | Idempotentny upsert, ponowne uruchomienie od zera (Recommended) |
| 2026-12-08 14:10 | tech-analysis | Q8: Jak testować sync OFF i repozytorium produktów? | Unit z fake'ami + repository test na lokalnym Postgresie (Recommended) |
| 2026-12-08 14:12 | tech-analysis | Q9: Jak API skleja wyniki wyszukiwania po nazwie w jednej liście (max 30)? | Jedno zapytanie SQL z CASE po źródle i LIMIT 30 (Recommended) |
| 2026-12-08 14:14 | tech-analysis | Q10: Jak zmienić schemat products pod OFF? | Nowa migracja 0006 ALTER na products (Recommended) |
| 2026-12-08 14:16 | tech-analysis | Q11: Kolejność zmian między API i mobile w M4? | Kontrakt, API, potem mobile (Recommended) |
| 2026-12-08 14:18 | tech-analysis | Q12: Sync OFF biegnie, a autor w tym czasie poprawia produkt. Czy sync ma blokadę na czas biegu? | Advisory lock Postgres na czas biegu (Recommended) |
| 2026-12-08 14:20 | tech-analysis | Q13: Gdzie jest raport braków produktów z OFF? | Tryb --report w cmd/offsync (Recommended) |
| 2026-12-08 14:22 | tech-analysis | Q14: Mini aplikacja do uzupełniania braków. Jak ma działać technicznie? | Skrypt CLI zamiast ekranu |
| 2026-12-08 14:24 | tech-analysis | Q15: Czy CLI ma być mini aplikacją z analizy? | Tak, CLI to mini aplikacja (Recommended) |
| 2026-12-08 14:26 | tech-analysis | Q16: Ile zapytań idzie do API na skan kodu kreskowego? | Jedno GET /v1/products/barcode/{code} (Recommended) |
| 2026-12-08 14:28 | tech-analysis | Q17: Czy skan wymaga indeksu na barcode dla produktów OFF? | Partial unique index dla OFF (Recommended) |
| 2026-12-08 14:30 | tech-analysis | Q18: Jak normalizować kod kreskowy (EAN/UPC)? | Przechowywać jak jest, bez normalizacji (Recommended) |
| 2026-12-08 14:32 | tech-analysis | Q19: Jak testujemy migrację 0006 i zapytania pg_trgm? | Repository test stosuje migracje w teście (Recommended) |
| 2026-12-08 14:34 | tech-analysis | Q20: Ryzyko limitu 500 MB Supabase Free dla pełnego importu: co w planie? | Ryzyko w planie + user action (Recommended) |
| 2026-12-08 14:36 | tech-analysis | Q21: Czy obszar zabezpieczeń wymaga czegoś ponad BR-001? | DATABASE_URL z env, bez nowych sekretów (Recommended) |
| 2026-12-08 14:38 | tech-analysis | Q22: Który pakiet skanera w mobile? | mobile_scanner (Recommended) |
| 2026-12-08 14:40 | tech-analysis | close gate: Write the plan | Napisz plan (Recommended) |
| 2026-12-08 14:41 | tech-analysis | second model run | sonnet |
| 2026-12-08 14:50 | tech-analysis | Q23: Różnica 1/4 - jak test repozytorium stosuje migracje (Q19)? | Wersja drugiego modelu (Recommended): świeża baza w teście, stub auth + 0001-0006, skip bez TEST_DATABASE_URL, deviation od wzorca settings |
| 2026-12-08 14:52 | tech-analysis | Q24: Różnica 2/4 - ulubione i ostatnie w M4? | Zostaw jak w Q4 (Recommended) |
| 2026-12-08 14:54 | tech-analysis | Q25: Różnica 3/4 - jak sync zapisuje batch do Postgresa? | Moja wersja (Recommended): batch INSERT ... ON CONFLICT przez pgx |
| 2026-12-08 14:56 | tech-analysis | Q26: Różnica 4/4 - wyszukiwanie 2-znakowe bez indeksu trigram | Wersja drugiego modelu: statement_timeout dla wyszukiwania |
| 2026-12-08 15:00 | tech-analysis | plan saved | .ai-flow/tasks/01-products-scan-search/tech-analysis/plan.md |
| 2026-12-08 19:32 | tech-analysis | new session | |
| 2026-12-08 19:32 | tech-analysis | fix plan started: fix-review-1.md, sources: review R1 R2 R3 R4 R5 R6 | |
| 2026-12-08 19:32 | tech-analysis | docs missing: deploy.md | continue without it |
| 2026-12-08 19:34 | tech-analysis | repo scan done, summary confirmed | |
| 2026-12-08 19:34 | tech-analysis | Q27: (R1) How should the Go test stubs (testAPI in router_test.go, settings and products handler_test.go) satisfy openapi.StrictServerInterface? | Embed the interface (Recommended) |
| 2026-12-08 19:34 | tech-analysis | Q28: (R2) Where should the closing period on products validation messages be added? | Transport helper (Recommended) |
| 2026-12-08 19:34 | tech-analysis | Q29: (R4) How should app/database.dart get the products index objects for the v1->v2 onUpgrade? | Export via show (Recommended) |
| 2026-12-08 19:35 | tech-analysis | Q30: (R3) How should the two Dart tests get the generated companions and resolve the isNull clash? | Import generated files (Recommended) |
| 2026-12-08 19:35 | tech-analysis | Q31: (R5) How should CreateOwn/EditOwn/DeleteOwn stop waiting for the API after the device write? | Fire and forget (Recommended) |
| 2026-12-08 19:36 | tech-analysis | Q32: (R6) How should name search in AddProductScreen be debounced? | Timer 300 ms in screen (Recommended) |
| 2026-12-08 19:36 | tech-analysis | Q33: (R5 edge case) Out-of-order fire-and-forget requests can leave the server copy stale. How to handle? | Accept as risk (Recommended) |
| 2026-12-08 19:38 | tech-analysis | Q34: (risk R1/R3) New lint findings or failures of never-run Dart tests after the fix - what does implementation do? | Fix lint, stop on behaviour (Recommended) |
| 2026-12-08 19:38 | tech-analysis | changes area: no contract, migration, dependency, config or docs change - n/a | |
| 2026-12-08 19:39 | tech-analysis | close gate: Write the plan | Write the plan (Recommended) |
| 2026-12-08 19:39 | tech-analysis | second model run: skipped | |
| 2026-12-08 19:39 | tech-analysis | plan saved | .ai-flow/tasks/01-products-scan-search/tech-analysis/fix-review-1.md |
| 2026-12-08 19:39 | tech-analysis | report ticked: review R1 R2 R3 R4 R5 R6 | |
