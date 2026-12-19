| Id | Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- | --- |
| E20 | 2026-12-18 15:00 | tech-analysis | depth: deep | |
| E21 | 2026-12-18 15:08 | tech-analysis | repo scan done, summary confirmed | |
| E22 | 2026-12-18 15:10 | tech-analysis | Q1: Kto woła API Open Food Facts (telefon bezpośrednio vs proxy przez nasze API)? | Proxy przez nasze API |
| E23 | 2026-12-18 15:12 | tech-analysis | Q2: Endpoint OFF do wyszukiwania po nazwie | Search-a-licious (Recommended) |
| E24 | 2026-12-18 15:15 | tech-analysis | Q3: Jak API sygnalizuje telefonowi, że OFF nie odpowiedział? | Pole `off_unavailable` (Recommended) |
| E25 | 2026-12-18 15:17 | tech-analysis | stopped: conflict with analysis ([scope] cache tylko wybranych produktów OFF, Q2/Q3 - user chce cache całej listy wyników) | Back to biz-analysis |
| E34 | 2026-12-18 15:45 | tech-analysis | resumed | |
| E35 | 2026-12-18 15:48 | tech-analysis | repo scan done, summary confirmed | |
| E36 | 2026-12-18 15:50 | tech-analysis | Q4: Gdzie telefon zapisuje produkty OFF z odpowiedzi API do cache? | W use case przez nowy port (Recommended) |
| E37 | 2026-12-18 15:53 | tech-analysis | Q5: Skan kodu obecnego lokalnie - jak odświeżać produkt OFF? | Najpierw API, lokalnie jako fallback (Recommended) |
| E38 | 2026-12-18 15:56 | tech-analysis | Q6: Snapshot OFF w ulubionych/ostatnich vs świeże dane z API przy tym samym kluczu | Świeży OFF wygrywa, pozycja z ulubionych (Recommended) |
| E39 | 2026-12-18 15:58 | tech-analysis | Q7: Limit produktów OFF w cache na telefonie | 10000 |
| E40 | 2026-12-18 16:00 | tech-analysis | Q8: Szukanie offline w cache 10000 wierszy z polskimi literami | Kolumna `search_name` (Recommended) |
| E41 | 2026-12-18 16:03 | tech-analysis | Q9: Cache OFF per użytkownik czy wspólny dla urządzenia? | Per user + czyszczony przy wipe (Recommended) |
| E42 | 2026-12-18 16:08 | tech-analysis | Q10: Czy ograniczamy ruch do OFF (cache telefonu nie zmniejsza zapytań)? | Cache w pamięci API + rzadsze szukanie (Recommended). Clarification: czy cache ogranicza requesty do OFF API |
| E43 | 2026-12-18 16:11 | tech-analysis | Q11: Wartości ograniczania ruchu do OFF | 3 znaki, 300 ms, TTL 1 h / 24 h |
| E44 | 2026-12-18 16:15 | tech-analysis | Q12: Co dokładamy do ograniczania ruchu do OFF? | Hamulec w API (Recommended). Clarification: jak możemy ograniczyć ruch do OFF |
| E45 | 2026-12-18 16:17 | tech-analysis | Q13: User-Agent wymagany przez OFF | Tak, stały User-Agent (Recommended) |
| E46 | 2026-12-18 16:19 | tech-analysis | Q14: Timeout wywołania OFF w API | 3 s dla obu (Recommended) |
| E47 | 2026-12-18 16:22 | tech-analysis | Q15: Zakres migracji 0009 na serwerze | DELETE + drop indeksu OFF |
| E48 | 2026-12-18 16:25 | tech-analysis | Q16: Ochrona produktów z wpisów dziennika przed wypadnięciem z cache | Flaga `logged` przy zapisie wpisu (Recommended) |
| E49 | 2026-12-18 16:28 | tech-analysis | Q17: Rozmiar cache w pamięci API i progi hamulca | 2000 wpisów, 8/min szukanie, 80/min kod, 5 min po 429 (Recommended) |
| E50 | 2026-12-18 16:31 | tech-analysis | Q18: Zawężanie wyszukiwania OFF po kraju | Polska wyżej w kolejności |
| E51 | 2026-12-18 16:35 | tech-analysis | Q19: Jak czyścić cache OFF przy wylogowaniu i usunięciu konta | Jedna funkcja w app/ (Recommended) |
| E52 | 2026-12-18 16:38 | tech-analysis | Q20: Wiele instancji Cloud Run a hamulec i cache per instancja | `--max-instances 1` w deploy-api (Recommended) |
| E53 | 2026-12-18 16:40 | tech-analysis | Q21: Zakres testów pisanych razem z kodem | Unit Go + Dart, bez integration (Recommended) |
| E54 | 2026-12-18 16:42 | tech-analysis | close gate | Write the plan |
| E55 | 2026-12-18 16:42 | tech-analysis | second model run: skipped | |
| E56 | 2026-12-18 16:55 | tech-analysis | plan saved | .ai-flow/tasks/09-off-live-lookup/tech-analysis/plan.md |
