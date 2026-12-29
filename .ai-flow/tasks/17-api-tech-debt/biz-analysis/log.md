| Date and time | Stage | Event or decision | Result |
| --- | --- | --- | --- |
| 2026-12-29 13:37 | biz-analysis | task folder created | .ai-flow/tasks/17-api-tech-debt/ |
| 2026-12-29 13:37 | biz-analysis | task description | Na co uważać - Tylko jedna instancja: cache i globalny limit OFF są w pamięci procesu. Skalowanie wymaga przeniesienia ich np. do Redis. - Zapis przy każdym requeście: userregistry robi upsert nawet przy GET. Kosztu nie mierzyłem. - Zduplikowany klucz blokady: account i sync mają tę samą stałą SQL w dwóch miejscach. Zmiana tylko jednej otwiera wyścig między pushem a usuwaniem konta. - Nieaktualna dokumentacja: architecture.md wymienia moduł auth w API. Nie istnieje, weryfikacja tokenów jest w platform/jwtauth. popatrz na te problemy mozemy to jakos naprawic ? |
| 2026-12-29 13:37 | biz-analysis | depth: deep | |
| 2026-12-29 13:38 | biz-analysis | app scan done, summary confirmed | |
| 2026-12-29 13:38 | biz-analysis | task description (uzupełnienie) | sprawdź też, czemu API nie ma POST user; czy to nie powinno przechodzić przez API, tak jak delete? |
| 2026-12-29 13:39 | biz-analysis | Q1: Co jest głównym powodem, żeby zająć się teraz tymi problemami serwera? | Porządek na przyszłość |
| 2026-12-29 13:42 | biz-analysis | Q2: Co robimy z ograniczeniem do jednej instancji serwera? | Przenieść tylko limit (globalny limit zapytań do Open Food Facts wspólny, pamięć odpowiedzi osobna w każdej instancji). Clarification: jakie są koszty Upstash i czy jest ryzyko przekroczenia darmowego planu |
| 2026-12-29 13:42 | biz-analysis | task description (uzupełnienie) | wolałbym, żeby wszystko przechodziło przez API, żeby API było odpowiedzialne za integrację z Supabase |
| 2026-12-29 13:42 | biz-analysis | Q3: Gdzie ma trafić zmiana „całe logowanie przechodzi przez API, telefon nie rozmawia z Supabase”? | W tym zadaniu |
| 2026-12-29 13:42 | biz-analysis | Q4: Które części logowania mają przejść przez API? | Wszystko: rejestracja, logowanie hasłem, Google i Apple, reset i zmiana hasła, odświeżanie sesji, wylogowanie, potwierdzenie przed usunięciem konta |
| 2026-12-29 13:44 | biz-analysis | Q5: Co robimy z zapisem użytkownika przy każdym zapytaniu? | Zapis tylko raz: serwer zapisuje użytkownika, gdy go jeszcze nie zna, potem tylko sprawdza konto; usunięte konto nadal odrzucane od razu |
| 2026-12-29 13:44 | biz-analysis | Q6: Kto dziś faktycznie używa aplikacji z prawdziwym kontem? | Tylko ja / testowo: można wymagać nowej wersji i ponownego logowania |
| 2026-12-29 13:44 | biz-analysis | Q7: Czy coś ma się zmienić dla użytkownika na ekranach logowania, rejestracji i resetu hasła? | Nic się nie zmienia: te same ekrany, komunikaty, maile i sposoby logowania |
| 2026-12-29 13:45 | biz-analysis | Q8: Co ma się stać zalogowanej osobie, gdy sesja wymaga odświeżenia, a API albo dostawca logowania chwilowo nie odpowiada? | Zostaje zalogowana, dziennik działa jak offline, telefon ponawia próby; wylogowanie tylko przy jednoznacznej odmowie |
| 2026-12-29 13:46 | biz-analysis | Q9: Jak chronić logowanie przed zgadywaniem haseł i masowym zakładaniem kont? | Limit w API na adres i konto oraz przekazywanie prawdziwego adresu użytkownika dostawcy (jego limity też działają) |
| 2026-12-29 13:46 | biz-analysis | Q10: Co z logowaniem, gdy usługa licząca próby (Upstash) nie odpowiada? | Logowanie działa dalej, zostaje ochrona po stronie dostawcy |
| 2026-12-29 13:47 | biz-analysis | Q11: Co ma obejmować wspólny limit zapytań do Open Food Facts? | Limit i 5-minutowa przerwa, te same liczby (30 wyszukiwań i 80 kodów na minutę); zgoda Open Food Facts to osobna sprawa przed publicznym startem |
| 2026-12-29 13:48 | biz-analysis | Q12: Czy po przeniesieniu limitu serwer ma od razu działać na więcej niż jednej instancji? | Zostać przy jednej; zwiększenie później jako świadoma zmiana ustawienia |
| 2026-12-29 13:48 | biz-analysis | Q13: Jak wydać to zadanie? | Wszystko naraz: jedno wydanie |
| 2026-12-29 13:49 | biz-analysis | Q14: Jakiego efektu oczekujesz przy zduplikowanej blokadzie między synchronizacją a usuwaniem konta? | Jedno miejsce + automatyczny test, że usuwanie konta czeka na trwającą synchronizację |
| 2026-12-29 13:50 | biz-analysis | Q15: Jak szeroko poprawiamy dokumentację? | Wszystko, czego dotyka zmiana: architektura, opis działania, wymagania, wdrożenie, polityka prywatności, wyjaśnienie, kiedy powstaje użytkownik |
| 2026-12-29 13:53 | biz-analysis | Q16: Kiedy serwer ma zapisać nowego użytkownika u siebie? | Przy pierwszym wejściu po zalogowaniu, tak samo dla hasła, Google i Apple. Clarification: czy niepotwierdzone konto nie zostawi żadnego śladu (zostaje w Supabase, nie na naszej liście) |
| 2026-12-29 13:54 | biz-analysis | Q17: Jak podchodzimy do głównego ryzyka: hasła przechodzą przez nasz serwer, a gdy API nie działa, nikt nowy się nie zaloguje? | Akceptuję, z zasadami: haseł i sesji nie zapisujemy ani nie logujemy; przed wydaniem sprawdzenie na telefonie każdego sposobu logowania; zalogowani działają offline |
| 2026-12-29 13:54 | biz-analysis | second model run: skipped | |
| 2026-12-29 13:54 | biz-analysis | analysis saved | .ai-flow/tasks/17-api-tech-debt/biz-analysis/analysis.md |
