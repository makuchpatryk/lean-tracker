| Id | Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- | --- |
| E1 | 2026-12-10 10:00 | biz-analysis | task folder created | .ai-flow/tasks/03-synchronization/ |
| E2 | 2026-12-10 10:00 | biz-analysis | task description | M6 Synchronization (FR-013, BR-014) from .ai-flow/docs/prd.md section 19 |
| E3 | 2026-12-10 10:05 | biz-analysis | app scan done, summary confirmed | |
| E4 | 2026-12-10 10:33 | biz-analysis | Q1: Jaki jest główny ból, który M6 ma rozwiązać? | Utrata danych + wiele urządzeń (dane przetrwają zmianę telefonu/reinstalację i ten sam dziennik na 2 urządzeniach) |
| E5 | 2026-12-10 10:34 | biz-analysis | Q2: Które dane mają być synchronizowane w M6? | Wszystkie: wpisy dziennika, własne produkty, ulubione i ostatnie, cele dzienne (z edycją offline) |
| E6 | 2026-12-10 10:35 | biz-analysis | Q3: Nowe urządzenie / reinstalacja — ile historii pobrać po zalogowaniu? | Ostatnie N dni + reszta na żądanie |
| E7 | 2026-12-10 10:36 | biz-analysis | Q4: Ile dni historii pobrać od razu po zalogowaniu na nowym urządzeniu (N)? | 7 dni |
| E8 | 2026-12-10 10:37 | biz-analysis | Q5: Użytkownik otwiera w dzienniku dzień starszy niż 7 dni (nie ma go na telefonie). Co się dzieje? | Online: dociągnij dzień i zapisz lokalnie; offline: komunikat „Brak połączenia — ten dzień nie jest jeszcze na urządzeniu” |
| E9 | 2026-12-10 11:22 | biz-analysis | Q6: Podsumowanie tygodnia dla starszego tygodnia (dni nie ma na telefonie) — jak ma się zachować? | Jak dziennik: online dociągnij brakujące dni i zapisz lokalnie; offline komunikat jak w Q5, bez częściowych sum |
| E10 | 2026-12-10 11:23 | biz-analysis | Q7: Czy użytkownik ma widzieć stan synchronizacji w aplikacji? | Dyskretny wskaźnik (niewysłane zmiany / błąd) + w Ustawieniach „Ostatnia synchronizacja: …” i przycisk „Synchronizuj teraz” |
| E11 | 2026-12-10 11:32 | biz-analysis | Q8: Wylogowanie, gdy na telefonie są jeszcze niewysłane zmiany — co robić? | Ostrzeż i daj wybór: najpierw próba sync; gdy się nie uda, dialog „Masz N niewysłanych zmian. Wylogowanie bez sync je usunie” — Anuluj / Wyloguj mimo to |
| E12 | 2026-12-10 11:33 | biz-analysis | Q9: Po wylogowaniu (wszystko wysłane albo „Wyloguj mimo to”) — czy dane tego użytkownika znikają z telefonu? | Tak, usuń lokalne dane użytkownika; po ponownym logowaniu pobiera się 7 dni jak na nowym urządzeniu |
| E13 | 2026-12-10 11:35 | biz-analysis | Q10: Kiedy zmiany z drugiego urządzenia mają się pojawiać? | Wysyłka zaraz po zmianie; pobieranie przy starcie, wejściu na pierwszy plan, powrocie sieci i „Synchronizuj teraz” |
| E14 | 2026-12-10 11:36 | biz-analysis | Q11: Pierwsza synchronizacja po aktualizacji do M6 — co z historią sprzed M6 (też starszą niż 7 dni)? | Wyślij całą lokalną historię (wpisy, własne produkty, ulubione, ostatnie) |
| E15 | 2026-12-10 11:37 | biz-analysis | Q12: Co jest poza zakresem M6? | Wszystko wykluczone: odświeżanie na żywo / push, ręczne rozwiązywanie konfliktów, historia zmian / przywracanie usuniętych, lista urządzeń / wylogowanie zdalne |
| E16 | 2026-12-10 11:38 | biz-analysis | Q13: Konflikt edycja vs usunięcie (usunięty na A, później edytowany offline na B) — co wygrywa? | Ścisłe „późniejsza zmiana wygrywa” (późniejsza edycja przywraca wpis) |
| E17 | 2026-12-10 11:39 | biz-analysis | Q14: Zły zegar telefonu — „późniejsza zmiana” liczona według czego? | Czas zmiany z telefonu, ale czas późniejszy niż czas serwera przycinany do „teraz” |
| E18 | 2026-12-10 11:40 | biz-analysis | Q15: Ten sam produkt w ulubionych z dwóch urządzeń / dodany na A, usunięty na B — jak łączyć? | Jedna pozycja na produkt, późniejsza zmiana wygrywa |
| E19 | 2026-12-10 11:41 | biz-analysis | Q16: Ostatnie (max 20) używane na A i B — jak łączyć listę? | Wspólna lista: na produkt wygrywa najnowsze użycie (z jego ilością i jednostką), potem 20 najnowszych |
| E20 | 2026-12-10 11:42 | biz-analysis | Q17: Własny produkt usunięty na A; na B (offline) użyty w ulubionych/ostatnich/nowych wpisach — co po sync? | Wpisy zostają (snapshot BR-007), produkt znika z wyszukiwania, ulubionych i ostatnich na obu urządzeniach |
| E21 | 2026-12-10 11:43 | biz-analysis | Q18: Serwer odrzuca pojedynczą zmianę — co z nią i co widzi użytkownik? | Odrzuć tę jedną, reszta idzie dalej; wersja z serwera zastępuje lokalną (lub zmiana znika, gdy rekordu nie ma na serwerze); wskaźnik pokazuje „Nie udało się zsynchronizować 1 zmiany” |
| E22 | 2026-12-10 11:44 | biz-analysis | Q19: Sesja wygasła sama, a na telefonie są niewysłane zmiany — co robić? | Zachowaj zmiany, poproś o ponowne logowanie; to nie jest ręczne wylogowanie, nic się nie usuwa; po zalogowaniu tym samym kontem zmiany się wysyłają |
| E23 | 2026-12-10 11:45 | biz-analysis | Q20: Ten sam wpis zmieniony na A (ilość) i na B (posiłek) — cały rekord czy łączenie pól? | Cały rekord — późniejsza wersja wygrywa; wcześniejsza zmiana przepada |
| E24 | 2026-12-10 11:46 | biz-analysis | Q21: Które ryzyka/założenia akceptujemy? | Cicha utrata przegranej zmiany przy konfliktach; „Wyloguj mimo to” kasuje zmiany; mała skala (garstka użytkowników). Niezaznaczone: „stara historia wymaga sieci” |
| E25 | 2026-12-10 11:47 | biz-analysis | Q22: (challenge) Dni starsze niż 7 niedostępne offline na nowym telefonie, ryzyko nieakceptowane — jak rozwiązać? | Dociągaj resztę historii w tle: najpierw 7 dni, potem starsza historia w tle gdy jest sieć; Q5/Q6 działają do czasu zakończenia |
| E26 | 2026-12-10 11:50 | biz-analysis | write the analysis? | Pisz analizę |
| E27 | 2026-12-10 11:50 | biz-analysis | second model run | skip (user choice, no second-model draft, no comparison) |
| E28 | 2026-12-10 11:52 | biz-analysis | analysis saved | .ai-flow/tasks/03-synchronization/biz-analysis/analysis.md |
