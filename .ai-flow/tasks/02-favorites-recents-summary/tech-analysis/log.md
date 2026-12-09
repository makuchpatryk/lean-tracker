| Id | Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- | --- |
| E22 | 2026-12-08 22:53 | tech-analysis | docs missing: deploy.md | continue without them |
| E23 | 2026-12-08 22:56 | tech-analysis | repo scan done, summary confirmed | |
| E24 | 2026-12-08 23:03 | tech-analysis | Q1: Gdzie logika ulubionych i ostatnich na mobile (products vs nowy moduł favorites_recents) | Rozszerz products |
| E25 | 2026-12-08 23:04 | tech-analysis | Q2: Jak zapis/edycja wpisu aktualizuje Ostatnie (port w diary / presentation / wyprowadzanie z wpisów) | Port w diary: AddEntry i EditEntry wołają port po udanym zapisie, pomijają manual; app/ adapter na use case products RecordRecent |
| E26 | 2026-12-08 23:04 | tech-analysis | Q3: Błąd zapisu do Ostatnich po udanym zapisie wpisu | Best effort: wpis zapisany, błąd recents połknięty (wartość, nie wyjątek), bez komunikatu |
| E27 | 2026-12-08 23:05 | tech-analysis | Q4: Jak trzymać limit 20 Ostatnich na urządzeniu | Przycinanie przy zapisie: upsert + usunięcie poza 20 najnowszymi w jednej transakcji Drift |
| E28 | 2026-12-09 21:01 | tech-analysis | Q5: Jak odznaczać i ponownie oznaczać ulubiony | Soft delete + nowy wiersz: odznaczenie = deleted_at/updated_at now; ponowne oznaczenie = nowy wiersz |
| E29 | 2026-12-09 21:01 | tech-analysis | Q6: Kopiowanie posiłku - gdzie logika i jak kopie powstają | CopyMeal w diary (nowy use case, nowe id, ten sam snapshot, ilość i jednostka) |
| E30 | 2026-12-09 21:02 | tech-analysis | Q7: Kopiowanie do tego samego posiłku i dnia - dodatkowe sprawdzenia przed zapisem | Bez dodatkowych sprawdzeń: CopyMeal zapisuje wszystkie wpisy źródłowe, potwierdzenie robi presentation |
| E31 | 2026-12-09 21:03 | tech-analysis | Q8: Wykres tygodnia - CustomPainter czy fl_chart | CustomPainter (bez nowej zależności) |
| E32 | 2026-12-09 21:04 | tech-analysis | Q9: Gdzie leży podsumowanie tygodnia (moduł) | Moduł summary (lib/summary/) z portem na dane dnia przez AD3 |
| E33 | 2026-12-09 21:11 | tech-analysis | Q10: Jak summary czyta 7 dni z dziennika | Jedno zapytanie po zakresie: nowa metoda watchRange(from, to) w EntryRepository |
| E34 | 2026-12-09 21:32 | tech-analysis | Q11: Zakres dni w podsumowaniu - od czego liczony tydzień | Od dzisiaj wstecz (zegar, nie wybrana data w Dzienniku) |
| E35 | 2026-12-09 21:33 | tech-analysis | Q12: Odświeżanie Dziennika i szczegółów po kopiowaniu posiłku | Live stream (watchDay) + powrót do ekranu źródłowego; bez ręcznego unieważniania providera |
| E36 | 2026-12-09 21:38 | tech-analysis | Q13: Zakres testów pisanych razem z kodem | Domain/application + widget dla nowych ekranów (tag widget) |
| E37 | 2026-12-09 21:39 | tech-analysis | second model run | skipped by user (typed "skip" in Other) |
| E38 | 2026-12-09 21:40 | tech-analysis | plan saved | .ai-flow/tasks/02-favorites-recents-summary/tech-analysis/plan.md |
